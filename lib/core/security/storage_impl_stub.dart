class PlatformSessionStorage {
  static final Map<String, String> _mem = {};
  static Future<String?> read(String key) async => _mem[key];
  static Future<void> write(String key, String value) async => _mem[key] = value;
  static Future<void> delete(String key) async => _mem.remove(key);
  static Future<void> deleteAll() async => _mem.clear();
}

class PlatformLocalStorage {
  static final Map<String, String> _mem = {};
  static Future<String?> read(String key) async => _mem[key];
  static Future<void> write(String key, String value) async => _mem[key] = value;
  static Future<void> delete(String key) async => _mem.remove(key);
  static Future<void> deleteAll() async => _mem.clear();
}
