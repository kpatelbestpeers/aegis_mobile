import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/models/message_model.dart';
import '../../../core/models/contact_model.dart';
import '../../../core/models/group_model.dart';
import '../../../core/security/sqlcipher_service.dart';
import '../../../core/security/secure_keystore.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/action_cable_client.dart';
import '../../auth/providers/auth_provider.dart';

final actionCableProvider = Provider<ActionCableClient>((ref) {
  final client = ActionCableClient();
  ref.listen<String?>(
    authProvider.select((s) => s.isAuthenticated ? s.userId : null),
    (previous, next) {
      if (next != null && next.isNotEmpty) {
        client.connect(next);
      } else {
        client.disconnect();
      }
    },
    fireImmediately: true,
  );
  ref.onDispose(() => client.dispose());
  return client;
});

final contactsProvider = FutureProvider<List<ContactModel>>((ref) async {
  ref.watch(authProvider.select((s) => s.userId));
  return await SqlCipherService.getContacts(includeAirGapped: false);
});

final airGappedContactsProvider = FutureProvider<List<ContactModel>>((ref) async {
  ref.watch(authProvider.select((s) => s.userId));
  return await SqlCipherService.getAirGappedContacts();
});

class IncomingCallInvite {
  final String callerId;
  final String callerName;
  final String? callerAvatar;
  final String roomId;
  final bool isVideo;
  final String? groupId;
  final DateTime timestamp;

  IncomingCallInvite({
    required this.callerId,
    required this.callerName,
    this.callerAvatar,
    required this.roomId,
    required this.isVideo,
    this.groupId,
    required this.timestamp,
  });
}

class ChatState {
  final List<MessageModel> messages;
  final bool isSending;
  final bool isLoadingHistory;
  final bool isLoadingOlder;
  final bool hasMoreHistory;
  final DateTime? oldestMessageTimestamp;
  final String? activeConversationId;
  final bool activeConversationIsGroup;
  final Map<String, bool> onlineStatuses;
  final List<GroupModel> groups;
  final List<GroupInvitationModel> groupInvitations;
  final IncomingCallInvite? incomingCall;
  final String? activeCallRoomId;
  final String? callRejectedRoomId;

  ChatState({
    this.messages = const [],
    this.isSending = false,
    this.isLoadingHistory = false,
    this.isLoadingOlder = false,
    this.hasMoreHistory = false,
    this.oldestMessageTimestamp,
    this.activeConversationId,
    this.activeConversationIsGroup = false,
    this.onlineStatuses = const {},
    this.groups = const [],
    this.groupInvitations = const [],
    this.incomingCall,
    this.activeCallRoomId,
    this.callRejectedRoomId,
  });

  ChatState copyWith({
    List<MessageModel>? messages,
    bool? isSending,
    bool? isLoadingHistory,
    bool? isLoadingOlder,
    bool? hasMoreHistory,
    DateTime? oldestMessageTimestamp,
    bool clearOldestTimestamp = false,
    String? activeConversationId,
    bool clearActiveConversation = false,
    bool? activeConversationIsGroup,
    Map<String, bool>? onlineStatuses,
    List<GroupModel>? groups,
    List<GroupInvitationModel>? groupInvitations,
    IncomingCallInvite? incomingCall,
    bool clearIncomingCall = false,
    String? activeCallRoomId,
    bool clearActiveCallRoom = false,
    String? callRejectedRoomId,
    bool clearCallRejected = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      hasMoreHistory: hasMoreHistory ?? this.hasMoreHistory,
      oldestMessageTimestamp: clearOldestTimestamp
          ? null
          : (oldestMessageTimestamp ?? this.oldestMessageTimestamp),
      activeConversationId: clearActiveConversation
          ? null
          : (activeConversationId ?? this.activeConversationId),
      activeConversationIsGroup: clearActiveConversation
          ? false
          : (activeConversationIsGroup ?? this.activeConversationIsGroup),
      onlineStatuses: onlineStatuses ?? this.onlineStatuses,
      groups: groups ?? this.groups,
      groupInvitations: groupInvitations ?? this.groupInvitations,
      incomingCall: clearIncomingCall ? null : (incomingCall ?? this.incomingCall),
      activeCallRoomId: clearActiveCallRoom ? null : (activeCallRoomId ?? this.activeCallRoomId),
      callRejectedRoomId: clearCallRejected ? null : (callRejectedRoomId ?? this.callRejectedRoomId),
    );
  }
}

class ChatNotifier extends StateNotifier<ChatState> {
  final ApiClient _apiClient;
  final ActionCableClient _actionCable;
  final Ref _ref;
  final Set<String> _processedDeliveryTokens = {};
  StreamSubscription<Map<String, dynamic>>? _chatStreamSub;
  Timer? _syncTimer;

  ChatNotifier(this._apiClient, this._actionCable, this._ref) : super(ChatState()) {
    _listenToIncomingMessages();
    _startPeriodicSync();
    _initialServerSync();
  }

  Future<void> _initialServerSync() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.userId == null) return;
    await syncContactsFromServer();
    await syncGroupsFromServer();
    await refreshPresence();
  }

  void _startPeriodicSync() {
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      syncPendingMessages();
      refreshPresence();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _chatStreamSub?.cancel();
    super.dispose();
  }

  void _listenToIncomingMessages() {
    _chatStreamSub?.cancel();
    _chatStreamSub = _actionCable.chatStream.listen((data) async {
      final type = data['type'] as String?;
      if (type == 'incoming_message') {
        final deliveryToken = data['delivery_token'] as String;
        final rawPayload = data['payload'] as String;
        await _processIncomingPayload(
          deliveryToken,
          rawPayload,
          wsGroupId: data['group_id'] as String?,
          wsSenderNickname: data['sender_nickname'] as String?,
          wsTimestamp: data['timestamp'] as String?,
        );
      } else if (type == 'send_receipt') {
        final success = data['success'] as bool? ?? false;
        final deliveryToken = data['delivery_token'] as String?;
        if (success && deliveryToken != null && deliveryToken.isNotEmpty) {
          await _upgradeMessageStatuses([deliveryToken], DeliveryStatus.sent);
        }
      } else if (type == 'presence_update') {
        final userId = data['user_id'] as String?;
        final isOnline = data['online'] as bool? ?? false;
        if (userId != null && userId.isNotEmpty) {
          final updated = Map<String, bool>.from(state.onlineStatuses);
          updated[userId] = isOnline;
          state = state.copyWith(onlineStatuses: updated);
        }
      } else if (type == 'group_invitation' || type == 'group_updated') {
        await syncGroupsFromServer();
      } else if (type == 'call_signal') {
        final signalType = data['signal_type'] as String? ?? '';
        final roomId = data['room_id'] as String? ?? '';
        final callerId = data['caller_id'] as String? ?? '';
        final myUserId = _ref.read(authProvider).userId ?? '';

        if (callerId == myUserId || roomId.isEmpty) return;

        if (signalType == 'incoming_call') {
          if (state.activeCallRoomId == roomId) return;
          state = state.copyWith(
            incomingCall: IncomingCallInvite(
              callerId: callerId,
              callerName: data['caller_name'] as String? ?? 'User',
              callerAvatar: data['caller_avatar'] as String?,
              roomId: roomId,
              isVideo: data['is_video'] as bool? ?? true,
              groupId: data['group_id'] as String?,
              timestamp: DateTime.tryParse(data['timestamp'] as String? ?? '') ?? DateTime.now(),
            ),
            clearCallRejected: true,
          );
        } else if (signalType == 'call_declined') {
          state = state.copyWith(
            callRejectedRoomId: roomId,
            clearIncomingCall: state.incomingCall?.roomId == roomId,
          );
        } else if (signalType == 'call_ended' || signalType == 'call_accepted') {
          if (state.incomingCall?.roomId == roomId) {
            state = state.copyWith(clearIncomingCall: true);
          }
        }
      }
    });
  }

  void sendCallSignal({
    required String signalType,
    required String roomId,
    required bool isVideo,
    String? targetUserId,
    String? groupId,
  }) {
    _actionCable.sendCallSignal(
      signalType: signalType,
      roomId: roomId,
      isVideo: isVideo,
      targetUserId: targetUserId,
      groupId: groupId,
    );
  }

  void setActiveCallRoom(String? roomId) {
    if (roomId == null) {
      state = state.copyWith(clearActiveCallRoom: true);
    } else {
      state = state.copyWith(activeCallRoomId: roomId, clearIncomingCall: true, clearCallRejected: true);
    }
  }

  void clearIncomingCall() {
    state = state.copyWith(clearIncomingCall: true);
  }

  void clearCallRejected() {
    state = state.copyWith(clearCallRejected: true);
  }

  Future<void> syncContactsFromServer() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.userId == null) return;

    try {
      final serverContacts = await _apiClient.fetchContacts();
      final localContacts = await SqlCipherService.getContacts(includeAirGapped: true);
      final localMap = {for (final c in localContacts) c.id: c};
      final onlineUpdates = Map<String, bool>.from(state.onlineStatuses);

      for (final raw in serverContacts) {
        final id = raw['id'] as String;
        final existing = localMap[id];
        final merged = ContactModel.fromApiJson(
          raw,
          unreadCount: existing?.unreadCount ?? 0,
        );
        await SqlCipherService.saveContact(merged);
        if (raw['online'] is bool) {
          onlineUpdates[id] = raw['online'] as bool;
        }
      }

      // Push any locally saved contacts that aren't on the server yet
      final serverIds = serverContacts.map((e) => e['id'] as String).toSet();
      for (final local in localContacts) {
        if (!serverIds.contains(local.id) && local.id != 'unknown') {
          try {
            await _apiClient.upsertContact(
              identifier: local.id,
              nickname: local.nickname,
              isAirGapped: local.isAirGapped,
            );
          } catch (_) {}
        }
      }

      state = state.copyWith(onlineStatuses: onlineUpdates);
      _ref.invalidate(contactsProvider);
      _ref.invalidate(airGappedContactsProvider);
    } catch (e) {
      debugPrint('[ChatNotifier] Contact sync error: $e');
    }
  }

  Future<void> syncGroupsFromServer() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.userId == null) return;

    try {
      final res = await _apiClient.fetchGroupsAndInvitations();
      final rawGroups = res['groups'] as List<dynamic>? ?? [];
      final rawInvites = res['invitations'] as List<dynamic>? ?? [];

      final groups = rawGroups
          .map((e) => GroupModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final invites = rawInvites
          .map((e) => GroupInvitationModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      state = state.copyWith(groups: groups, groupInvitations: invites);
    } catch (e) {
      debugPrint('[ChatNotifier] Groups sync error: $e');
    }
  }

  Future<void> refreshPresence() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.userId == null) return;

    try {
      final contacts = await SqlCipherService.getContacts(includeAirGapped: true);
      final targetIds = <String>{
        for (final c in contacts) c.id,
        if (state.activeConversationId != null && !state.activeConversationIsGroup)
          state.activeConversationId!,
      };
      if (targetIds.isEmpty) return;

      final fetched = await _apiClient.fetchPresenceStatuses(targetIds.toList());
      if (fetched.isEmpty) return;

      final merged = Map<String, bool>.from(state.onlineStatuses)..addAll(fetched);
      if (!_mapsEqual(merged, state.onlineStatuses)) {
        state = state.copyWith(onlineStatuses: merged);
      }
    } catch (_) {}
  }

  bool _mapsEqual(Map<String, bool> a, Map<String, bool> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  int _statusRank(DeliveryStatus status) {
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

  Future<void> _upgradeMessageStatuses(List<String> tokens, DeliveryStatus newStatus) async {
    if (tokens.isEmpty) return;
    await SqlCipherService.updateMessagesStatusByTokens(tokens, newStatus);

    final tokenSet = tokens.toSet();
    final targetRank = _statusRank(newStatus);
    bool updatedAnyInMemory = false;

    final updatedMessages = state.messages.map((msg) {
      final match = tokenSet.contains(msg.id) ||
          (msg.ephemeralDeliveryToken != null && tokenSet.contains(msg.ephemeralDeliveryToken));
      if (match && _statusRank(msg.status) < targetRank) {
        updatedAnyInMemory = true;
        return msg.copyWith(status: newStatus);
      }
      return msg;
    }).toList();

    if (updatedAnyInMemory) {
      state = state.copyWith(messages: updatedMessages);
    }
  }

  Future<void> syncPendingMessages() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated) return;

    final authUserId = authState.userId ?? await SecureKeystore.getUserId();
    if (authUserId != null && authUserId.isNotEmpty && !_actionCable.isConnected) {
      _actionCable.connect(authUserId);
    }

    final pending = await _apiClient.syncPendingMessages();
    for (final item in pending) {
      final deliveryToken = item['delivery_token'] as String;
      final payload = item['payload'] as String;
      await _processIncomingPayload(
        deliveryToken,
        payload,
        wsTimestamp: item['timestamp'] as String?,
      );
    }
  }

  Future<void> _sendReceiptSignal({
    required String recipientId,
    required List<String> tokens,
    required String status,
  }) async {
    if (recipientId.isEmpty || recipientId == 'unknown' || tokens.isEmpty) return;
    final myUserId = _ref.read(authProvider).userId ?? await SecureKeystore.getUserId();
    if (myUserId == null || myUserId.isEmpty) return;

    final receiptEnvelope = jsonEncode({
      'envelopeType': 'receipt',
      'senderId': myUserId,
      'status': status,
      'deliveryTokens': tokens,
      'timestamp': DateTime.now().toIso8601String(),
    });

    final receiptPacketToken = 'rcpt_${const Uuid().v4()}';
    _processedDeliveryTokens.add(receiptPacketToken);

    _actionCable.sendPayload(
      recipientId: recipientId,
      encryptedPayload: receiptEnvelope,
      deliveryToken: receiptPacketToken,
    );

    try {
      await _apiClient.sendRestMessage(
        recipientId: recipientId,
        encryptedPayload: receiptEnvelope,
        deliveryToken: receiptPacketToken,
      );
    } catch (_) {}
  }

  MessageModel _parseServerHistoryItem(
    Map<String, dynamic> item,
    String myUserId,
    String conversationId,
    bool isGroup,
  ) {
    final deliveryToken = (item['delivery_token'] as String?) ?? (item['id'] as String);
    final rawPayload = item['payload'] as String? ?? '';
    final senderId = item['sender_id'] as String? ?? 'unknown';
    final senderNickname = item['sender_nickname'] as String?;
    final recipientId = item['recipient_id'] as String? ?? '';
    final groupId = item['group_id'] as String?;
    final statusStr = item['status'] as String? ?? 'sent';
    final ts = DateTime.tryParse(item['timestamp'] as String? ?? '') ?? DateTime.now();

    Map<String, dynamic>? parsed;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) parsed = decoded;
    } catch (_) {}

    final captionOrText = parsed?['content'] as String? ?? rawPayload;
    final media = parsed?['media'] as String?;
    final isViewOnce = parsed?['isViewOnce'] as bool? ?? false;
    final rawType = parsed?['type'] as String? ?? 'text';

    final msgType = _resolveMessageType(rawType, media, isViewOnce);
    final storedContent = ((msgType == MessageType.image || msgType == MessageType.video) &&
            media != null &&
            media.isNotEmpty)
        ? MessageModel.encodeMediaContent(media, caption: captionOrText)
        : (msgType == MessageType.sticker && parsed?['sticker'] is Map)
            ? jsonEncode(parsed!['sticker'])
            : captionOrText;

    final parsedStatus = DeliveryStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => DeliveryStatus.sent,
    );

    return MessageModel(
      id: deliveryToken,
      conversationId: isGroup ? (groupId ?? conversationId) : conversationId,
      senderId: senderId,
      senderNickname: senderNickname ?? (parsed?['senderNickname'] as String?),
      recipientId: recipientId,
      groupId: groupId,
      content: storedContent,
      type: msgType,
      timestamp: ts,
      status: parsedStatus,
      isFromMe: senderId == myUserId,
      isViewOnce: isViewOnce,
      ephemeralDeliveryToken: deliveryToken,
    );
  }

  MessageType _resolveMessageType(String rawType, String? media, bool isViewOnce) {
    if (rawType == MessageType.system.name) return MessageType.system;
    if (rawType == MessageType.sticker.name) return MessageType.sticker;
    if (rawType == MessageType.video.name || (media != null && media.startsWith('data:video/'))) {
      return MessageType.video;
    }
    if (rawType == MessageType.image.name || (media != null && media.isNotEmpty)) {
      return MessageType.image;
    }
    if (isViewOnce) return MessageType.viewOnce;
    return MessageType.values.firstWhere(
      (t) => t.name == rawType,
      orElse: () => MessageType.text,
    );
  }

  Future<void> _processIncomingPayload(
    String deliveryToken,
    String rawPayload, {
    String? wsGroupId,
    String? wsSenderNickname,
    String? wsTimestamp,
  }) async {
    if (_processedDeliveryTokens.contains(deliveryToken)) {
      _actionCable.acknowledgeReceipt(deliveryToken);
      await _apiClient.acknowledgeDelivery(deliveryToken);
      return;
    }
    _processedDeliveryTokens.add(deliveryToken);

    Map<String, dynamic>? parsed;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) {
        parsed = decoded;
      }
    } catch (_) {}

    // 1. Handle delivery & read receipt envelopes transparently
    if (parsed != null && parsed['envelopeType'] == 'receipt') {
      final statusStr = parsed['status'] as String? ?? 'delivered';
      final rawTokens = parsed['deliveryTokens'] as List<dynamic>? ?? [];
      final tokens = rawTokens.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      final singleToken = parsed['deliveryToken'] as String?;
      if (singleToken != null && singleToken.isNotEmpty && !tokens.contains(singleToken)) {
        tokens.add(singleToken);
      }

      final targetStatus = statusStr == 'read' ? DeliveryStatus.read : DeliveryStatus.delivered;
      await _upgradeMessageStatuses(tokens, targetStatus);

      _actionCable.acknowledgeReceipt(deliveryToken);
      await _apiClient.acknowledgeDelivery(deliveryToken);
      return;
    }

    // 2. Normal incoming DM or Group message
    final senderId = parsed?['senderId'] as String? ?? 'unknown';
    final groupId = wsGroupId ?? parsed?['groupId'] as String?;
    final senderNickname = wsSenderNickname ?? parsed?['senderNickname'] as String?;
    final captionOrText = parsed?['content'] as String? ?? rawPayload;
    final media = parsed?['media'] as String?;
    final isViewOnce = parsed?['isViewOnce'] as bool? ?? false;
    final rawType = parsed?['type'] as String? ?? 'text';
    final ts = DateTime.tryParse(wsTimestamp ?? parsed?['timestamp'] as String? ?? '') ?? DateTime.now();

    final msgType = _resolveMessageType(rawType, media, isViewOnce);
    final storedContent = ((msgType == MessageType.image || msgType == MessageType.video) &&
            media != null &&
            media.isNotEmpty)
        ? MessageModel.encodeMediaContent(media, caption: captionOrText)
        : (msgType == MessageType.sticker && parsed?['sticker'] is Map)
            ? jsonEncode(parsed!['sticker'])
            : captionOrText;

    final myUserId = _ref.read(authProvider).userId ?? await SecureKeystore.getUserId() ?? '';
    final conversationId = groupId ?? senderId;
    final isCurrentlyViewingChat = state.activeConversationId == conversationId;
    final incomingStatus = isCurrentlyViewingChat ? DeliveryStatus.read : DeliveryStatus.delivered;

    final incomingMsg = MessageModel(
      id: deliveryToken,
      conversationId: conversationId,
      senderId: senderId,
      senderNickname: senderNickname,
      recipientId: myUserId,
      groupId: groupId,
      content: storedContent,
      type: msgType,
      timestamp: ts,
      status: incomingStatus,
      isFromMe: senderId == myUserId,
      isViewOnce: isViewOnce,
      ephemeralDeliveryToken: deliveryToken,
    );

    final preview = _buildMessagePreview(
      type: msgType,
      text: captionOrText,
      isViewOnce: isViewOnce,
    );

    if (groupId == null) {
      // Direct message contact update & server sync
      final contacts = await SqlCipherService.getContacts(includeAirGapped: true);
      final existingContact = contacts.where((c) => c.id == senderId).firstOrNull;

      if (existingContact == null) {
        final newAirGappedContact = ContactModel(
          id: senderId,
          publicIdentityKey: senderId,
          nickname: senderNickname ?? 'User ${senderId.length > 8 ? senderId.substring(0, 8) : senderId}',
          isAirGapped: true,
          createdAt: DateTime.now(),
          lastMessagePreview: preview,
          lastMessageTimestamp: ts,
          unreadCount: isCurrentlyViewingChat ? 0 : 1,
        );
        await SqlCipherService.saveContact(newAirGappedContact);
        try {
          await _apiClient.upsertContact(
            identifier: senderId,
            nickname: newAirGappedContact.nickname,
            isAirGapped: true,
          );
        } catch (_) {}
      } else {
        final updatedContact = existingContact.copyWith(
          lastMessagePreview: preview,
          lastMessageTimestamp: ts,
          unreadCount: isCurrentlyViewingChat ? 0 : (existingContact.unreadCount + 1),
        );
        await SqlCipherService.saveContact(updatedContact);
        await _apiClient.updateServerContact(
          senderId,
          lastMessagePreview: preview,
          lastMessageTimestamp: ts,
        );
      }
    } else {
      await syncGroupsFromServer();
    }

    await SqlCipherService.saveMessage(incomingMsg);

    // If conversation is open, update UI state in real-time
    if (isCurrentlyViewingChat) {
      final alreadyExists = state.messages.any((m) => m.ephemeralDeliveryToken == deliveryToken);
      if (!alreadyExists) {
        final merged = [...state.messages, incomingMsg]
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        state = state.copyWith(messages: merged);
      }
    }

    // Acknowledge receipt to purge from undelivered queue
    _actionCable.acknowledgeReceipt(deliveryToken);
    await _apiClient.acknowledgeDelivery(deliveryToken);

    // Send WhatsApp-style delivery/read receipt back to sender for DMs
    if (groupId == null && senderId != myUserId) {
      await _sendReceiptSignal(
        recipientId: senderId,
        tokens: [deliveryToken],
        status: isCurrentlyViewingChat ? 'read' : 'delivered',
      );
    }

    _ref.invalidate(contactsProvider);
    _ref.invalidate(airGappedContactsProvider);
  }

  String _buildMessagePreview({
    required MessageType type,
    required String text,
    required bool isViewOnce,
  }) {
    if (type == MessageType.image) {
      if (isViewOnce) return '[View-Once Photo]';
      return text.trim().isNotEmpty ? '📷 Photo: ${text.trim()}' : '📷 Photo';
    }
    if (type == MessageType.video) {
      if (isViewOnce) return '[View-Once Video]';
      return text.trim().isNotEmpty ? '🎥 Video: ${text.trim()}' : '🎥 Video';
    }
    if (type == MessageType.sticker) {
      return '✨ Sticker';
    }
    if (isViewOnce) return '[View-Once Attachment]';
    return text;
  }

  /// Loads at least the last 2 days of chat history initially; older history loads via `loadOlderMessages()`
  Future<void> loadConversation(String conversationId, {bool isGroup = false}) async {
    final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2));
    final myUserId = _ref.read(authProvider).userId ?? await SecureKeystore.getUserId() ?? '';

    final localRecent = await SqlCipherService.getMessages(conversationId, since: twoDaysAgo);
    final localOlderExists = (await SqlCipherService.getMessages(conversationId, before: twoDaysAgo)).isNotEmpty;

    state = state.copyWith(
      messages: localRecent,
      activeConversationId: conversationId,
      activeConversationIsGroup: isGroup,
      isLoadingHistory: true,
      hasMoreHistory: localOlderExists,
      oldestMessageTimestamp: localRecent.isNotEmpty ? localRecent.first.timestamp : twoDaysAgo,
    );

    await syncPendingMessages();

    // Fetch last 2 days from backend history
    bool serverHasMore = localOlderExists;
    try {
      final historyRes = await _apiClient.fetchMessageHistory(
        peerId: isGroup ? null : conversationId,
        groupId: isGroup ? conversationId : null,
        since: twoDaysAgo,
      );
      final rawList = historyRes['messages'] as List<dynamic>? ?? [];
      serverHasMore = historyRes['has_more'] as bool? ?? serverHasMore;

      final fetchedMsgs = rawList
          .map((e) => _parseServerHistoryItem(
                Map<String, dynamic>.from(e as Map),
                myUserId,
                conversationId,
                isGroup,
              ))
          .toList();

      if (fetchedMsgs.isNotEmpty) {
        await SqlCipherService.saveMessagesBatch(fetchedMsgs);
      }
    } catch (e) {
      debugPrint('[ChatNotifier] History fetch error: $e');
    }

    if (!isGroup) {
      await markConversationAsRead(conversationId);
    }

    final freshMsgs = await SqlCipherService.getMessages(conversationId, since: twoDaysAgo);
    final oldestTs = freshMsgs.isNotEmpty ? freshMsgs.first.timestamp : twoDaysAgo;

    if (state.activeConversationId == conversationId) {
      state = state.copyWith(
        messages: freshMsgs,
        activeConversationId: conversationId,
        activeConversationIsGroup: isGroup,
        isLoadingHistory: false,
        hasMoreHistory: serverHasMore,
        oldestMessageTimestamp: oldestTs,
      );
    }
    await refreshPresence();
  }

  /// Loads older messages before the currently loaded window when user scrolls up
  Future<void> loadOlderMessages() async {
    final convId = state.activeConversationId;
    if (convId == null || state.isLoadingOlder || !state.hasMoreHistory) return;

    state = state.copyWith(isLoadingOlder: true);
    final myUserId = _ref.read(authProvider).userId ?? await SecureKeystore.getUserId() ?? '';
    final cursor = state.oldestMessageTimestamp ?? DateTime.now().subtract(const Duration(days: 2));
    final isGroup = state.activeConversationIsGroup;

    bool hasMore = false;
    final loadedBatch = <MessageModel>[];

    try {
      final res = await _apiClient.fetchMessageHistory(
        peerId: isGroup ? null : convId,
        groupId: isGroup ? convId : null,
        before: cursor,
        limit: 40,
      );
      hasMore = res['has_more'] as bool? ?? false;
      final rawList = res['messages'] as List<dynamic>? ?? [];
      for (final item in rawList) {
        loadedBatch.add(_parseServerHistoryItem(
          Map<String, dynamic>.from(item as Map),
          myUserId,
          convId,
          isGroup,
        ));
      }
      if (loadedBatch.isNotEmpty) {
        await SqlCipherService.saveMessagesBatch(loadedBatch);
      }
    } catch (e) {
      debugPrint('[ChatNotifier] Load older history error: $e');
    }

    // Also include any locally cached older messages before cursor
    final localOlder = await SqlCipherService.getMessages(convId, before: cursor, limit: 40);
    final combined = <MessageModel>[...loadedBatch, ...localOlder, ...state.messages];
    final seen = <String>{};
    final deduped = <MessageModel>[];
    for (final m in combined) {
      final key = (m.ephemeralDeliveryToken != null && m.ephemeralDeliveryToken!.isNotEmpty)
          ? m.ephemeralDeliveryToken!
          : m.id;
      if (seen.add(key)) {
        deduped.add(m);
      }
    }
    deduped.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final remainingLocalOlder = deduped.isNotEmpty
        ? (await SqlCipherService.getMessages(convId, before: deduped.first.timestamp)).isNotEmpty
        : false;

    state = state.copyWith(
      messages: deduped,
      isLoadingOlder: false,
      hasMoreHistory: hasMore || remainingLocalOlder,
      oldestMessageTimestamp: deduped.isNotEmpty ? deduped.first.timestamp : cursor,
    );
  }

  Future<void> markConversationAsRead(String conversationId) async {
    final newlyReadTokens = await SqlCipherService.markConversationAsRead(conversationId);
    _ref.invalidate(contactsProvider);
    if (newlyReadTokens.isNotEmpty) {
      await _sendReceiptSignal(
        recipientId: conversationId,
        tokens: newlyReadTokens,
        status: 'read',
      );
    }
  }

  void clearActiveConversation() {
    state = state.copyWith(clearActiveConversation: true, clearOldestTimestamp: true);
  }

  Future<void> sendMessage({
    required String recipientId,
    required String content,
    MessageType type = MessageType.text,
    String? mediaData,
    Map<String, dynamic>? stickerData,
    bool isViewOnce = false,
    bool isGroup = false,
  }) async {
    final authState = _ref.read(authProvider);
    final myUserId = authState.userId ?? await SecureKeystore.getUserId();
    final myNickname = authState.currentAccount?.nickname ?? authState.currentAccount?.username;
    if (myUserId == null || myUserId.isEmpty) {
      debugPrint('[ChatNotifier] Cannot send message: authenticated user ID not found!');
      return;
    }

    if (!_actionCable.isConnected) {
      _actionCable.connect(myUserId);
    }

    String? resolvedMedia = mediaData;
    if (resolvedMedia != null && resolvedMedia.startsWith('data:')) {
      try {
        resolvedMedia = await _apiClient.uploadMedia(dataUrl: resolvedMedia);
      } catch (e) {
        debugPrint('[ChatNotifier] Media upload fallback to inline payload: $e');
      }
    }

    final token = const Uuid().v4();
    _processedDeliveryTokens.add(token);

    final MessageType effectiveType;
    if (type == MessageType.sticker || stickerData != null) {
      effectiveType = MessageType.sticker;
    } else if (type == MessageType.video ||
        (resolvedMedia != null && resolvedMedia.startsWith('data:video/'))) {
      effectiveType = MessageType.video;
    } else if (resolvedMedia != null && resolvedMedia.isNotEmpty) {
      effectiveType = MessageType.image;
    } else if (isViewOnce) {
      effectiveType = MessageType.viewOnce;
    } else {
      effectiveType = type;
    }

    final String storedContent;
    if ((effectiveType == MessageType.image || effectiveType == MessageType.video) &&
        resolvedMedia != null) {
      storedContent = MessageModel.encodeMediaContent(resolvedMedia, caption: content);
    } else if (effectiveType == MessageType.sticker && stickerData != null) {
      storedContent = jsonEncode(stickerData);
    } else {
      storedContent = content;
    }

    final now = DateTime.now();
    final newMsg = MessageModel(
      id: token,
      conversationId: recipientId,
      senderId: myUserId,
      senderNickname: myNickname,
      recipientId: isGroup ? '' : recipientId,
      groupId: isGroup ? recipientId : null,
      content: storedContent,
      type: effectiveType,
      timestamp: now,
      status: DeliveryStatus.pending,
      isFromMe: true,
      isViewOnce: isViewOnce,
      ephemeralDeliveryToken: token,
    );

    await SqlCipherService.saveMessage(newMsg);
    if (state.activeConversationId == recipientId) {
      state = state.copyWith(messages: [...state.messages, newMsg]);
    }

    final preview = _buildMessagePreview(
      type: effectiveType,
      text: content,
      isViewOnce: isViewOnce,
    );

    if (!isGroup) {
      final contacts = await SqlCipherService.getContacts(includeAirGapped: true);
      final contact = contacts.where((c) => c.id == recipientId).firstOrNull;
      if (contact != null) {
        await SqlCipherService.saveContact(contact.copyWith(
          lastMessagePreview: preview,
          lastMessageTimestamp: now,
        ));
        _ref.invalidate(contactsProvider);
        await _apiClient.updateServerContact(
          recipientId,
          lastMessagePreview: preview,
          lastMessageTimestamp: now,
        );
      }
    }

    final envelope = jsonEncode({
      'senderId': myUserId,
      if (myNickname != null) 'senderNickname': myNickname,
      if (isGroup) 'groupId': recipientId,
      'type': effectiveType.name,
      'content': content,
      if (resolvedMedia != null && resolvedMedia.isNotEmpty) 'media': resolvedMedia,
      if (stickerData != null) 'sticker': stickerData,
      'isViewOnce': isViewOnce,
      'timestamp': now.toIso8601String(),
    });

    _actionCable.sendPayload(
      recipientId: isGroup ? null : recipientId,
      groupId: isGroup ? recipientId : null,
      encryptedPayload: envelope,
      deliveryToken: token,
    );

    try {
      await _apiClient.sendRestMessage(
        recipientId: isGroup ? null : recipientId,
        groupId: isGroup ? recipientId : null,
        encryptedPayload: envelope,
        deliveryToken: token,
      );
      await _upgradeMessageStatuses([token], DeliveryStatus.sent);
      if (isGroup) {
        await syncGroupsFromServer();
      }
    } catch (e) {
      debugPrint('[ChatNotifier] REST dispatch error: $e');
    }
  }

  Future<void> burnMessage(String messageId) async {
    await SqlCipherService.deleteMessage(messageId);
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
    );
  }

  Future<void> acceptContact(String contactId) async {
    await SqlCipherService.acceptAirGappedContact(contactId);
    await _apiClient.updateServerContact(contactId, isAirGapped: false);
    _ref.invalidate(contactsProvider);
    _ref.invalidate(airGappedContactsProvider);
    await refreshPresence();
  }

  Future<ContactModel> addContact({
    required String nickname,
    required String targetUserId,
    String? publicIdentityKey,
  }) async {
    final serverRes = await _apiClient.upsertContact(
      identifier: targetUserId,
      nickname: nickname,
      isAirGapped: false,
    );
    final contact = ContactModel.fromApiJson(serverRes);
    await SqlCipherService.saveContact(contact);
    _ref.invalidate(contactsProvider);
    await refreshPresence();
    return contact;
  }

  // --- Group Operations ---
  Future<GroupModel> createGroup({
    required String name,
    String? description,
    required List<String> memberIds,
  }) async {
    final res = await _apiClient.createGroup(
      name: name,
      description: description,
      memberIds: memberIds,
    );
    final group = GroupModel.fromJson(res);
    await syncGroupsFromServer();
    return group;
  }

  Future<void> acceptGroupInvitation(String groupId) async {
    await _apiClient.acceptGroupInvitation(groupId);
    await syncGroupsFromServer();
  }

  Future<void> rejectGroupInvitation(String groupId) async {
    await _apiClient.rejectGroupInvitation(groupId);
    await syncGroupsFromServer();
  }

  Future<void> inviteToGroup(String groupId, List<String> userIds) async {
    await _apiClient.inviteToGroup(groupId, userIds);
    await syncGroupsFromServer();
  }

  Future<void> updateGroupMemberRole(String groupId, String userId, String role) async {
    await _apiClient.updateGroupMemberRole(groupId, userId, role);
    await syncGroupsFromServer();
  }

  Future<void> removeGroupMember(String groupId, String userId) async {
    await _apiClient.removeGroupMember(groupId, userId);
    await syncGroupsFromServer();
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final actionCable = ref.watch(actionCableProvider);
  ref.watch(authProvider.select((s) => s.userId));
  return ChatNotifier(apiClient, actionCable, ref);
});
