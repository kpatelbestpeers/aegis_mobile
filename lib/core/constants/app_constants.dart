import 'package:flutter/foundation.dart';

class AppConstants {
  static const String appName = 'Aegis';

  static const String _envHost = String.fromEnvironment('AEGIS_HOST');
  static const String _envPort = String.fromEnvironment('AEGIS_PORT', defaultValue: '3000');
  static const String _envApiUrl = String.fromEnvironment('AEGIS_API_URL');
  static const String _envWsUrl = String.fromEnvironment('AEGIS_WS_URL');

  static String get resolvedHost {
    if (_envHost.isNotEmpty) return _envHost;
    if (kIsWeb && (Uri.base.scheme == 'http' || Uri.base.scheme == 'https')) {
      final host = Uri.base.host;
      if (host.isNotEmpty) return host;
    }
    return 'localhost';
  }

  static bool get _useSecureTransport {
    if (kIsWeb && Uri.base.scheme == 'https') return true;
    return false;
  }

  static String get serverOrigin {
    final scheme = _useSecureTransport ? 'https' : 'http';
    return '$scheme://$resolvedHost:$_envPort';
  }

  static String get apiBaseUrl {
    if (_envApiUrl.isNotEmpty) return _envApiUrl;
    return '$serverOrigin/api/v1';
  }

  static String get actionCableWsUrl {
    if (_envWsUrl.isNotEmpty) return _envWsUrl;
    final wsScheme = _useSecureTransport ? 'wss' : 'ws';
    return '$wsScheme://$resolvedHost:$_envPort/cable';
  }

  /// Resolves relative media paths (e.g. `/api/v1/media/<id>`) or legacy localhost media URLs
  /// to the currently active LAN/origin server host so media works on every device.
  static String resolveMediaUrl(String rawUrl) {
    if (rawUrl.isEmpty) return rawUrl;
    if (rawUrl.startsWith('data:')) return rawUrl;
    if (rawUrl.startsWith('/')) {
      return '$serverOrigin$rawUrl';
    }
    final mediaPathIdx = rawUrl.indexOf('/api/v1/media/');
    if (mediaPathIdx != -1) {
      return '$serverOrigin${rawUrl.substring(mediaPathIdx)}';
    }
    return rawUrl;
  }

  // Storage Keys
  static const String keyDbPassphrase = 'aegis_sqlcipher_master_passphrase';
  static const String keyUserIdentity = 'aegis_user_identity_private_key';
  static const String keyUserPublicIdentity = 'aegis_user_identity_public_key';
  static const String keyUserId = 'aegis_user_uuid';
  static const String keySavedAccounts = 'aegis_saved_accounts_index';
  static const String keyActiveNickname = 'aegis_active_nickname';

  // Proof-of-Work Challenge
  static const String defaultDifficulty = '0000';
  static const int powTargetBits = 16;

  // Spatial Audio
  static const double maxAudioDistance = 600.0;
  static const double whisperDistanceThreshold = 120.0;
}
