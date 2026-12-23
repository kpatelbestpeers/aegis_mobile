// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:flutter/foundation.dart';

class PlatformSessionStorage {
  static final Map<String, String> _mem = {};

  static Future<String?> read(String key) async {
    try {
      final val = html.window.sessionStorage[key];
      if (val != null) return val;
    } catch (e) {
      debugPrint('[PlatformSessionStorage] read error: $e');
    }
    return _mem[key];
  }

  static Future<void> write(String key, String value) async {
    _mem[key] = value;
    try {
      html.window.sessionStorage[key] = value;
    } catch (e) {
      debugPrint('[PlatformSessionStorage] write error: $e');
    }
  }

  static Future<void> delete(String key) async {
    _mem.remove(key);
    try {
      html.window.sessionStorage.remove(key);
    } catch (e) {
      debugPrint('[PlatformSessionStorage] delete error: $e');
    }
  }

  static Future<void> deleteAll() async {
    _mem.clear();
    try {
      html.window.sessionStorage.clear();
    } catch (e) {
      debugPrint('[PlatformSessionStorage] deleteAll error: $e');
    }
  }
}

class PlatformLocalStorage {
  static final Map<String, String> _mem = {};

  static Future<String?> read(String key) async {
    try {
      final val = html.window.localStorage[key];
      if (val != null) {
        _mem[key] = val;
        return val;
      }
    } catch (e) {
      debugPrint('[PlatformLocalStorage] read error: $e');
    }
    return _mem[key];
  }

  static Future<void> write(String key, String value) async {
    _mem[key] = value;
    try {
      html.window.localStorage[key] = value;
    } catch (e) {
      debugPrint('[PlatformLocalStorage] write error: $e');
    }
  }

  static Future<void> delete(String key) async {
    _mem.remove(key);
    try {
      html.window.localStorage.remove(key);
    } catch (e) {
      debugPrint('[PlatformLocalStorage] delete error: $e');
    }
  }

  static Future<void> deleteAll() async {
    _mem.clear();
    try {
      html.window.localStorage.clear();
    } catch (e) {
      debugPrint('[PlatformLocalStorage] deleteAll error: $e');
    }
  }
}

