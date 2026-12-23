import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';
import '../models/account_model.dart';
import 'storage_impl_stub.dart'
    if (dart.library.html) 'storage_impl_web.dart'
    if (dart.library.io) 'storage_impl_io.dart';

class SecureKeystore {
  /// Retrieves or creates an encrypted 256-bit master passphrase for SQLCipher
  static Future<String> getOrCreateDatabasePassphrase() async {
    String? passphrase = await PlatformLocalStorage.read(AppConstants.keyDbPassphrase);
    if (passphrase == null) {
      final random = Random.secure();
      final bytes = List<int>.generate(32, (i) => random.nextInt(256));
      passphrase = base64Encode(bytes);
      await PlatformLocalStorage.write(AppConstants.keyDbPassphrase, passphrase);
    }
    return passphrase;
  }

  /// Lists all saved account profiles on this device / browser
  static Future<List<AccountProfile>> getSavedAccounts() async {
    final raw = await PlatformLocalStorage.read(AppConstants.keySavedAccounts);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      final list = <AccountProfile>[];
      for (final item in decoded) {
        try {
          if (item is Map) {
            final acc = AccountProfile.fromMap(Map<String, dynamic>.from(item));
            if (acc.userId.isNotEmpty && acc.username.isNotEmpty) {
              list.add(acc);
            }
          }
        } catch (e) {
          debugPrint('[SecureKeystore] Error parsing saved account item: $e');
        }
      }
      return list;
    } catch (e) {
      debugPrint('[SecureKeystore] Error parsing saved accounts JSON: $e');
      return [];
    }
  }

  /// Retrieves account by username or handle (case-insensitive, trims leading @)
  static Future<AccountProfile?> getAccountByUsername(String username) async {
    final clean = username.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
    final accounts = await getSavedAccounts();
    return accounts.where((a) {
      final u = a.username.toLowerCase().replaceFirst(RegExp(r'^@'), '');
      final n = a.nickname.toLowerCase().replaceFirst(RegExp(r'^@'), '');
      return u == clean || n == clean;
    }).firstOrNull;
  }

  /// Saves or updates an account profile in persistent local storage
  static Future<void> saveAccount(AccountProfile account) async {
    final accounts = await getSavedAccounts();
    accounts.removeWhere((a) => a.userId == account.userId);
    accounts.add(account);
    final encoded = jsonEncode(accounts.map((a) => a.toMap()).toList());
    await PlatformLocalStorage.write(AppConstants.keySavedAccounts, encoded);
  }

  /// Deletes an account profile and removes its keys
  static Future<void> deleteAccount(String userId) async {
    final accounts = await getSavedAccounts();
    accounts.removeWhere((a) => a.userId == userId);
    final encoded = jsonEncode(accounts.map((a) => a.toMap()).toList());
    await PlatformLocalStorage.write(AppConstants.keySavedAccounts, encoded);

    final activeId = await getUserId();
    if (activeId == userId) {
      await logout();
    }
  }

  /// Sets the active account profile for the current tab / session
  static Future<void> setActiveAccount(AccountProfile account) async {
    await PlatformSessionStorage.write(AppConstants.keyUserId, account.userId);
    await PlatformSessionStorage.write(AppConstants.keyUserIdentity, account.privateKey);
    await PlatformSessionStorage.write(AppConstants.keyUserPublicIdentity, account.publicIdentityKey);
    await PlatformSessionStorage.write(AppConstants.keyActiveNickname, account.nickname);

    // Update lastActiveAt in persistent list
    final updated = account.copyWith(lastActiveAt: DateTime.now());
    await saveAccount(updated);
  }

  /// Clears active account session for current tab
  static Future<void> logout() async {
    await PlatformSessionStorage.deleteAll();
  }

  static Future<String?> getUserId() async {
    return await PlatformSessionStorage.read(AppConstants.keyUserId);
  }

  static Future<String?> getActiveNickname() async {
    return await PlatformSessionStorage.read(AppConstants.keyActiveNickname);
  }

  static Future<String?> getPrivateKey() async {
    return await PlatformSessionStorage.read(AppConstants.keyUserIdentity);
  }

  static Future<String?> getPublicKey() async {
    return await PlatformSessionStorage.read(AppConstants.keyUserPublicIdentity);
  }

  static Future<AccountProfile?> getActiveAccount() async {
    final userId = await getUserId();
    if (userId == null) return null;
    final accounts = await getSavedAccounts();
    return accounts.where((a) => a.userId == userId).firstOrNull;
  }

  static Future<void> clearAll() async {
    await PlatformSessionStorage.deleteAll();
    await PlatformLocalStorage.deleteAll();
  }
}

