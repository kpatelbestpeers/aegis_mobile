import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'secure_keystore.dart';
import 'storage_impl_stub.dart'
    if (dart.library.html) 'storage_impl_web.dart'
    if (dart.library.io) 'storage_impl_io.dart';
import '../models/message_model.dart';
import '../models/contact_model.dart';

class SqlCipherService {
  static Database? _database;

  // In-memory web fallback stores backed by persistent local storage
  static final List<MessageModel> _webMessages = [];
  static final List<ContactModel> _webContacts = [];
  static bool _webLoaded = false;
  static String? _currentLoadedUserId;

  static Future<void> _ensureWebLoaded() async {
    if (!kIsWeb) return;
    final activeUserId = await SecureKeystore.getUserId() ?? 'default';
    if (_webLoaded && _currentLoadedUserId == activeUserId) return;
    try {
      _currentLoadedUserId = activeUserId;
      _webContacts.clear();
      _webMessages.clear();

      final contactsKey = 'aegis_web_contacts_$activeUserId';
      final messagesKey = 'aegis_web_messages_$activeUserId';

      final contactsRaw = await PlatformLocalStorage.read(contactsKey);
      if (contactsRaw != null && contactsRaw.isNotEmpty) {
        final List decoded = jsonDecode(contactsRaw);
        _webContacts.addAll(decoded.map((e) => ContactModel.fromMap(Map<String, dynamic>.from(e))));
      }

      final messagesRaw = await PlatformLocalStorage.read(messagesKey);
      if (messagesRaw != null && messagesRaw.isNotEmpty) {
        final List decoded = jsonDecode(messagesRaw);
        final rawList = decoded.map((e) => MessageModel.fromMap(Map<String, dynamic>.from(e))).toList();
        final seenIds = <String>{};
        final seenTokens = <String>{};
        for (final m in rawList) {
          if (seenIds.contains(m.id)) continue;
          if (m.ephemeralDeliveryToken != null && m.ephemeralDeliveryToken!.isNotEmpty) {
            if (seenTokens.contains(m.ephemeralDeliveryToken)) continue;
            seenTokens.add(m.ephemeralDeliveryToken!);
          }
          seenIds.add(m.id);
          _webMessages.add(m);
        }
      }
    } catch (e) {
      debugPrint('[SqlCipherService] Web local storage load error: $e');
    }
    _webLoaded = true;
  }

  static Future<void> _persistWebContacts() async {
    if (!kIsWeb) return;
    try {
      final activeUserId = _currentLoadedUserId ?? await SecureKeystore.getUserId() ?? 'default';
      final contactsKey = 'aegis_web_contacts_$activeUserId';
      final data = jsonEncode(_webContacts.map((c) => c.toMap()).toList());
      await PlatformLocalStorage.write(contactsKey, data);
    } catch (e) {
      debugPrint('[SqlCipherService] Web contacts persist error: $e');
    }
  }

  static Future<void> _persistWebMessages() async {
    if (!kIsWeb) return;
    try {
      final activeUserId = _currentLoadedUserId ?? await SecureKeystore.getUserId() ?? 'default';
      final messagesKey = 'aegis_web_messages_$activeUserId';
      final data = jsonEncode(_webMessages.map((m) => m.toMap()).toList());
      await PlatformLocalStorage.write(messagesKey, data);
    } catch (e) {
      debugPrint('[SqlCipherService] Web messages persist error: $e');
    }
  }

  static void resetWebSession() {
    _webLoaded = false;
    _currentLoadedUserId = null;
    _webMessages.clear();
    _webContacts.clear();
  }

  static Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = join(docsDir.path, 'aegis_encrypted_vault.db');
    final passphrase = await SecureKeystore.getOrCreateDatabasePassphrase();

    return await openDatabase(
      dbPath,
      password: passphrase,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE contacts (
            id TEXT PRIMARY KEY,
            publicIdentityKey TEXT NOT NULL,
            nickname TEXT NOT NULL,
            username TEXT,
            avatarUrl TEXT,
            isAirGapped INTEGER DEFAULT 0,
            isBlocked INTEGER DEFAULT 0,
            createdAt TEXT NOT NULL,
            lastMessagePreview TEXT,
            lastMessageTimestamp TEXT,
            unreadCount INTEGER DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE messages (
            id TEXT PRIMARY KEY,
            conversationId TEXT NOT NULL,
            senderId TEXT NOT NULL,
            senderNickname TEXT,
            recipientId TEXT NOT NULL,
            groupId TEXT,
            content TEXT NOT NULL,
            type TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            status TEXT NOT NULL,
            isFromMe INTEGER NOT NULL,
            isViewOnce INTEGER DEFAULT 0,
            isRevealed INTEGER DEFAULT 0,
            ephemeralDeliveryToken TEXT,
            cryptographicSignature TEXT,
            ratchetSequenceNumber INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE ratchet_sessions (
            contactId TEXT PRIMARY KEY,
            rootKey TEXT NOT NULL,
            sendChainKey TEXT NOT NULL,
            recvChainKey TEXT,
            sendRatchetPub TEXT NOT NULL,
            sendRatchetPriv TEXT NOT NULL,
            recvRatchetPub TEXT,
            sendCount INTEGER DEFAULT 0,
            recvCount INTEGER DEFAULT 0,
            prevSendCount INTEGER DEFAULT 0,
            updatedAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE skipped_message_keys (
            contactId TEXT NOT NULL,
            ratchetPub TEXT NOT NULL,
            sequenceNumber INTEGER NOT NULL,
            messageKey TEXT NOT NULL,
            createdAt TEXT NOT NULL,
            PRIMARY KEY (contactId, ratchetPub, sequenceNumber)
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE contacts ADD COLUMN username TEXT');
          await db.execute('ALTER TABLE contacts ADD COLUMN avatarUrl TEXT');
          await db.execute('ALTER TABLE messages ADD COLUMN senderNickname TEXT');
          await db.execute('ALTER TABLE messages ADD COLUMN groupId TEXT');
        }
      },
    );
  }

  // --- Message Persistence ---
  static Future<void> saveMessage(MessageModel message) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      _webMessages.removeWhere((m) =>
          m.id == message.id ||
          (message.ephemeralDeliveryToken != null &&
              message.ephemeralDeliveryToken!.isNotEmpty &&
              m.ephemeralDeliveryToken == message.ephemeralDeliveryToken));
      _webMessages.add(message);
      await _persistWebMessages();
      return;
    }
    final db = await database;
    if (message.ephemeralDeliveryToken != null && message.ephemeralDeliveryToken!.isNotEmpty) {
      await db?.delete(
        'messages',
        where: 'id = ? OR ephemeralDeliveryToken = ?',
        whereArgs: [message.id, message.ephemeralDeliveryToken],
      );
    }
    await db?.insert('messages', message.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> saveMessagesBatch(List<MessageModel> messages) async {
    if (messages.isEmpty) return;
    if (kIsWeb) {
      await _ensureWebLoaded();
      for (final message in messages) {
        _webMessages.removeWhere((m) =>
            m.id == message.id ||
            (message.ephemeralDeliveryToken != null &&
                message.ephemeralDeliveryToken!.isNotEmpty &&
                m.ephemeralDeliveryToken == message.ephemeralDeliveryToken));
        _webMessages.add(message);
      }
      _webMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      await _persistWebMessages();
      return;
    }
    final db = await database;
    if (db == null) return;
    await db.transaction((txn) async {
      for (final message in messages) {
        if (message.ephemeralDeliveryToken != null && message.ephemeralDeliveryToken!.isNotEmpty) {
          await txn.delete(
            'messages',
            where: 'id = ? OR ephemeralDeliveryToken = ?',
            whereArgs: [message.id, message.ephemeralDeliveryToken],
          );
        }
        await txn.insert('messages', message.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  static Future<List<MessageModel>> getMessages(
    String conversationId, {
    DateTime? since,
    DateTime? before,
    int? limit,
  }) async {
    List<MessageModel> raw;
    if (kIsWeb) {
      await _ensureWebLoaded();
      raw = _webMessages.where((m) => m.conversationId == conversationId).toList();
    } else {
      final db = await database;
      if (db == null) return [];
      final maps = await db.query(
        'messages',
        where: 'conversationId = ?',
        whereArgs: [conversationId],
        orderBy: 'timestamp ASC',
      );
      raw = maps.map((m) => MessageModel.fromMap(m)).toList();
    }

    final seenIds = <String>{};
    final seenTokens = <String>{};
    final deduped = <MessageModel>[];
    for (final m in raw) {
      if (seenIds.contains(m.id)) continue;
      if (m.ephemeralDeliveryToken != null && m.ephemeralDeliveryToken!.isNotEmpty) {
        if (seenTokens.contains(m.ephemeralDeliveryToken)) continue;
        seenTokens.add(m.ephemeralDeliveryToken!);
      }
      seenIds.add(m.id);
      deduped.add(m);
    }

    deduped.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    Iterable<MessageModel> filtered = deduped;
    if (since != null) {
      filtered = filtered.where((m) => !m.timestamp.isBefore(since));
    }
    if (before != null) {
      filtered = filtered.where((m) => m.timestamp.isBefore(before));
    }
    final list = filtered.toList();
    if (limit != null && list.length > limit) {
      return list.sublist(list.length - limit);
    }
    return list;
  }

  static int _statusRank(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.pending:
        return 0;
      case DeliveryStatus.sent:
        return 1;
      case DeliveryStatus.delivered:
        return 2;
      case DeliveryStatus.read:
        return 3;
    }
  }

  static Future<bool> updateMessagesStatusByTokens(
    List<String> tokens,
    DeliveryStatus newStatus,
  ) async {
    if (tokens.isEmpty) return false;
    final tokenSet = tokens.where((t) => t.isNotEmpty).toSet();
    if (tokenSet.isEmpty) return false;
    final targetRank = _statusRank(newStatus);
    bool changed = false;

    if (kIsWeb) {
      await _ensureWebLoaded();
      for (int i = 0; i < _webMessages.length; i++) {
        final msg = _webMessages[i];
        final match = tokenSet.contains(msg.id) ||
            (msg.ephemeralDeliveryToken != null && tokenSet.contains(msg.ephemeralDeliveryToken));
        if (match && _statusRank(msg.status) < targetRank) {
          _webMessages[i] = msg.copyWith(status: newStatus);
          changed = true;
        }
      }
      if (changed) {
        await _persistWebMessages();
      }
      return changed;
    }

    final db = await database;
    if (db == null) return false;
    final allowedOldStatuses = DeliveryStatus.values
        .where((s) => _statusRank(s) < targetRank)
        .map((s) => "'${s.name}'")
        .join(', ');
    if (allowedOldStatuses.isEmpty) return false;

    for (final token in tokenSet) {
      final count = await db.update(
        'messages',
        {'status': newStatus.name},
        where: '(id = ? OR ephemeralDeliveryToken = ?) AND status IN ($allowedOldStatuses)',
        whereArgs: [token, token],
      );
      if (count > 0) changed = true;
    }
    return changed;
  }

  static Future<List<String>> markConversationAsRead(String conversationId) async {
    final newlyReadTokens = <String>[];

    if (kIsWeb) {
      await _ensureWebLoaded();
      bool msgChanged = false;
      for (int i = 0; i < _webMessages.length; i++) {
        final msg = _webMessages[i];
        if (msg.conversationId == conversationId &&
            !msg.isFromMe &&
            msg.status != DeliveryStatus.read) {
          _webMessages[i] = msg.copyWith(status: DeliveryStatus.read);
          msgChanged = true;
          final token = msg.ephemeralDeliveryToken ?? msg.id;
          if (token.isNotEmpty) {
            newlyReadTokens.add(token);
          }
        }
      }
      if (msgChanged) {
        await _persistWebMessages();
      }

      final contactIdx = _webContacts.indexWhere((c) => c.id == conversationId);
      if (contactIdx != -1 && _webContacts[contactIdx].unreadCount > 0) {
        _webContacts[contactIdx] = _webContacts[contactIdx].copyWith(unreadCount: 0);
        await _persistWebContacts();
      }
      return newlyReadTokens;
    }

    final db = await database;
    if (db == null) return [];
    final unreadRows = await db.query(
      'messages',
      where: 'conversationId = ? AND isFromMe = 0 AND status != ?',
      whereArgs: [conversationId, DeliveryStatus.read.name],
    );

    for (final row in unreadRows) {
      final token = (row['ephemeralDeliveryToken'] as String?) ?? (row['id'] as String?);
      if (token != null && token.isNotEmpty) {
        newlyReadTokens.add(token);
      }
    }

    if (unreadRows.isNotEmpty) {
      await db.update(
        'messages',
        {'status': DeliveryStatus.read.name},
        where: 'conversationId = ? AND isFromMe = 0 AND status != ?',
        whereArgs: [conversationId, DeliveryStatus.read.name],
      );
    }
    await db.update(
      'contacts',
      {'unreadCount': 0},
      where: 'id = ?',
      whereArgs: [conversationId],
    );
    return newlyReadTokens;
  }

  static Future<void> deleteMessage(String messageId) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      _webMessages.removeWhere((m) => m.id == messageId);
      await _persistWebMessages();
      return;
    }
    final db = await database;
    await db?.delete('messages', where: 'id = ?', whereArgs: [messageId]);
  }

  // --- Contact Persistence ---
  static Future<void> saveContact(ContactModel contact) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      _webContacts.removeWhere((c) => c.id == contact.id);
      _webContacts.add(contact);
      await _persistWebContacts();
      return;
    }
    final db = await database;
    await db?.insert('contacts', contact.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<ContactModel>> getContacts({bool includeAirGapped = false}) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webContacts.where((c) => includeAirGapped || !c.isAirGapped).toList();
    }
    final db = await database;
    if (db == null) return [];
    final maps = await db.query(
      'contacts',
      where: includeAirGapped ? null : 'isAirGapped = 0',
      orderBy: 'lastMessageTimestamp DESC',
    );
    return maps.map((m) => ContactModel.fromMap(m)).toList();
  }

  static Future<List<ContactModel>> getAirGappedContacts() async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webContacts.where((c) => c.isAirGapped).toList();
    }
    final db = await database;
    if (db == null) return [];
    final maps = await db.query(
      'contacts',
      where: 'isAirGapped = 1',
      orderBy: 'createdAt DESC',
    );
    return maps.map((m) => ContactModel.fromMap(m)).toList();
  }

  static Future<void> acceptAirGappedContact(String contactId) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      final index = _webContacts.indexWhere((c) => c.id == contactId);
      if (index != -1) {
        _webContacts[index] = _webContacts[index].copyWith(isAirGapped: false);
        await _persistWebContacts();
      }
      return;
    }
    final db = await database;
    await db?.update('contacts', {'isAirGapped': 0}, where: 'id = ?', whereArgs: [contactId]);
  }
}
