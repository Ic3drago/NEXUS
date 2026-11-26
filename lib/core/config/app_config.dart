import 'package:flutter/foundation.dart';

class AppConfig {
  /// Optional backend URL injected at build time for production APKs:
  /// flutter build apk --release --dart-define=API_BASE_URL=https://tu-backend.onrender.com
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String defaultBaseUrl() {
    if (_envBaseUrl.trim().isNotEmpty) return _envBaseUrl.trim();
    if (kIsWeb) return 'http://localhost:8080';
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android emulators reach the host machine via 10.0.2.2.
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  static String toWsUrl(String httpBaseUrl, String accessToken) {
    final trimmed = httpBaseUrl.endsWith('/')
        ? httpBaseUrl.substring(0, httpBaseUrl.length - 1)
        : httpBaseUrl;
    final wsBase = trimmed.startsWith('https://')
        ? trimmed.replaceFirst('https://', 'wss://')
        : trimmed.replaceFirst('http://', 'ws://');
    return '$wsBase/ws?token=$accessToken';
  }
}
