import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PlatformSessionStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );

  static Future<String?> read(String key) => _storage.read(key: 'session_$key');
  static Future<void> write(String key, String value) => _storage.write(key: 'session_$key', value: value);
  static Future<void> delete(String key) => _storage.delete(key: 'session_$key');
  static Future<void> deleteAll() async {
    final all = await _storage.readAll();
    for (final k in all.keys) {
      if (k.startsWith('session_')) {
        await _storage.delete(key: k);
      }
    }
  }
}

class PlatformLocalStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );

  static Future<String?> read(String key) async {
    final val = await _storage.read(key: 'local_$key');
    if (val != null) return val;
    // Fallback for pre-namespaced keys
    return await _storage.read(key: key);
  }

  static Future<void> write(String key, String value) => _storage.write(key: 'local_$key', value: value);
  static Future<void> delete(String key) async {
    await _storage.delete(key: 'local_$key');
    await _storage.delete(key: key);
  }

  static Future<void> deleteAll() async {
    final all = await _storage.readAll();
    for (final k in all.keys) {
      if (k.startsWith('local_')) {
        await _storage.delete(key: k);
      }
    }
  }
}
