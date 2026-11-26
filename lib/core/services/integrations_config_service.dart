import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Securely manages temporary / runtime integration credentials.
/// Priority order:
/// 1. Compile-time environment variables (--dart-define / .env)
/// 2. Encrypted device storage via flutter_secure_storage
class IntegrationsConfigService {
  IntegrationsConfigService._();
  static final IntegrationsConfigService instance =
      IntegrationsConfigService._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  // Compile-time env overrides (if provided via --dart-define)
  static const String _envSpotifyClientId =
      String.fromEnvironment('SPOTIFY_CLIENT_ID');
  static const String _envSpotifyRedirectUri =
      String.fromEnvironment('SPOTIFY_REDIRECT_URI');
  static const String _envGoogleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String _envCustomApiKey =
      String.fromEnvironment('NEXUS_CUSTOM_API_KEY');

  // Secure storage keys
  static const _kSpotifyClientId = 'nexus_spotify_client_id';
  static const _kSpotifyRedirectUri = 'nexus_spotify_redirect_uri';
  static const _kGoogleWebClientId = 'nexus_google_web_client_id';
  static const _kCustomApiKey = 'nexus_custom_api_key';

  static const String defaultSpotifyRedirectUri = 'nexus://callback';

  Future<String> getSpotifyClientId() async {
    if (_envSpotifyClientId.trim().isNotEmpty) {
      return _envSpotifyClientId.trim();
    }
    return (await _storage.read(key: _kSpotifyClientId))?.trim() ?? '';
  }

  Future<String> getSpotifyRedirectUri() async {
    if (_envSpotifyRedirectUri.trim().isNotEmpty) {
      return _envSpotifyRedirectUri.trim();
    }
    final stored = (await _storage.read(key: _kSpotifyRedirectUri))?.trim();
    return (stored != null && stored.isNotEmpty)
        ? stored
        : defaultSpotifyRedirectUri;
  }

  Future<String> getGoogleWebClientId() async {
    if (_envGoogleWebClientId.trim().isNotEmpty) {
      return _envGoogleWebClientId.trim();
    }
    return (await _storage.read(key: _kGoogleWebClientId))?.trim() ?? '';
  }

  Future<String> getCustomApiKey() async {
    if (_envCustomApiKey.trim().isNotEmpty) {
      return _envCustomApiKey.trim();
    }
    return (await _storage.read(key: _kCustomApiKey))?.trim() ?? '';
  }

  Future<void> saveAll({
    required String spotifyClientId,
    required String spotifyRedirectUri,
    required String googleWebClientId,
    required String customApiKey,
  }) async {
    await _writeOrDelete(_kSpotifyClientId, spotifyClientId);
    await _writeOrDelete(_kSpotifyRedirectUri, spotifyRedirectUri);
    await _writeOrDelete(_kGoogleWebClientId, googleWebClientId);
    await _writeOrDelete(_kCustomApiKey, customApiKey);
  }

  Future<void> clearAll() async {
    await _storage.delete(key: _kSpotifyClientId);
    await _storage.delete(key: _kSpotifyRedirectUri);
    await _storage.delete(key: _kGoogleWebClientId);
    await _storage.delete(key: _kCustomApiKey);
  }

  Future<void> _writeOrDelete(String key, String value) async {
    final clean = value.trim();
    if (clean.isEmpty) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: clean);
    }
  }
}
