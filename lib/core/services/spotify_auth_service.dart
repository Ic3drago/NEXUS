import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'integrations_config_service.dart';

class SpotifyTrack {
  const SpotifyTrack({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.album,
    this.coverUrl,
    this.externalUrl,
    this.durationMs = 0,
  });

  final String id;
  final String uri;
  final String title;
  final String artist;
  final String album;
  final String? coverUrl;
  final String? externalUrl;
  final int durationMs;

  factory SpotifyTrack.fromJson(Map<String, dynamic> j) {
    final artists = ((j['artists'] as List?) ?? const [])
        .map((a) => (a as Map)['name']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
    final albumMap = (j['album'] as Map?) ?? const {};
    final images = (albumMap['images'] as List?) ?? const [];
    final cover = images.isNotEmpty ? (images.first as Map)['url'] as String? : null;
    final ext = (j['external_urls'] as Map?)?['spotify'] as String?;
    return SpotifyTrack(
      id: (j['id'] as String?) ?? '',
      uri: (j['uri'] as String?) ?? '',
      title: (j['name'] as String?) ?? 'Sin título',
      artist: artists.isNotEmpty ? artists : 'Artista',
      album: (albumMap['name'] as String?) ?? '',
      coverUrl: cover,
      externalUrl: ext,
      durationMs: (j['duration_ms'] as num?)?.toInt() ?? 0,
    );
  }
}

class SpotifyPlaylist {
  const SpotifyPlaylist({
    required this.id,
    required this.uri,
    required this.name,
    required this.trackCount,
    this.coverUrl,
    this.externalUrl,
  });

  final String id;
  final String uri;
  final String name;
  final int trackCount;
  final String? coverUrl;
  final String? externalUrl;

  factory SpotifyPlaylist.fromJson(Map<String, dynamic> j) {
    final images = (j['images'] as List?) ?? const [];
    final cover = images.isNotEmpty ? (images.first as Map)['url'] as String? : null;
    final tracks = (j['tracks'] as Map?) ?? const {};
    final ext = (j['external_urls'] as Map?)?['spotify'] as String?;
    return SpotifyPlaylist(
      id: (j['id'] as String?) ?? '',
      uri: (j['uri'] as String?) ?? '',
      name: (j['name'] as String?) ?? 'Playlist',
      trackCount: (tracks['total'] as num?)?.toInt() ?? 0,
      coverUrl: cover,
      externalUrl: ext,
    );
  }
}

class SpotifyPlaybackState {
  const SpotifyPlaybackState({
    required this.isPlaying,
    required this.progressMs,
    this.track,
    this.deviceName,
  });

  final bool isPlaying;
  final int progressMs;
  final SpotifyTrack? track;
  final String? deviceName;
}

/// Real Spotify OAuth 2.0 PKCE + Spotify Web API client.
/// Stores tokens encrypted via flutter_secure_storage.
class SpotifyAuthService {
  SpotifyAuthService._();
  static final SpotifyAuthService instance = SpotifyAuthService._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );
  static const _kAccessToken = 'nexus_sp_access_token';
  static const _kRefreshToken = 'nexus_sp_refresh_token';
  static const _kExpiresAt = 'nexus_sp_expires_at';
  static const _kVerifier = 'nexus_sp_pkce_verifier';

  static const _scopes =
      'user-read-private user-read-playback-state user-modify-playback-state user-read-currently-playing playlist-read-private playlist-read-collaborative';

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  Future<bool> hasClientIdConfigured() async {
    final id = await IntegrationsConfigService.instance.getSpotifyClientId();
    return id.isNotEmpty;
  }

  Future<bool> isConnected() async {
    final token = await getValidAccessToken();
    return token != null && token.isNotEmpty;
  }

  /// Starts Spotify OAuth 2.0 PKCE flow and waits for nexus://callback?code=...
  Future<void> authorize({required void Function(bool success, String message) onResult}) async {
    final clientId =
        await IntegrationsConfigService.instance.getSpotifyClientId();
    final redirectUri =
        await IntegrationsConfigService.instance.getSpotifyRedirectUri();

    if (clientId.isEmpty) {
      onResult(
        false,
        'Configura tu Spotify Client ID en Ajustes > Integraciones y API Keys.',
      );
      return;
    }

    final verifier = _generateCodeVerifier();
    final challenge = _generateCodeChallenge(verifier);
    await _storage.write(key: _kVerifier, value: verifier);

    // Listen for OAuth callback deep-link
    await _linkSub?.cancel();
    _linkSub = _appLinks.uriLinkStream.listen((uri) async {
      if (uri.scheme == 'nexus' && uri.host == 'callback') {
        final error = uri.queryParameters['error'];
        final code = uri.queryParameters['code'];
        if (error != null) {
          onResult(false, 'Autorización cancelada: $error');
          await _linkSub?.cancel();
          return;
        }
        if (code != null && code.isNotEmpty) {
          await _linkSub?.cancel();
          try {
            await _exchangeCodeForToken(code);
            onResult(true, 'Cuenta de Spotify conectada.');
          } catch (e) {
            onResult(false, 'Error al autenticar Spotify: $e');
          }
        }
      }
    });

    final authUrl = Uri.https('accounts.spotify.com', '/authorize', {
      'client_id': clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
      'code_challenge_method': 'S256',
      'code_challenge': challenge,
      'scope': _scopes,
    });

    final launched = await launchUrl(
      authUrl,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      await _linkSub?.cancel();
      onResult(false, 'No se pudo abrir el navegador para iniciar sesión en Spotify.');
    }
  }

  Future<void> _exchangeCodeForToken(String code) async {
    final clientId =
        await IntegrationsConfigService.instance.getSpotifyClientId();
    final redirectUri =
        await IntegrationsConfigService.instance.getSpotifyRedirectUri();
    final verifier = await _storage.read(key: _kVerifier) ?? '';

    final res = await http.post(
      Uri.parse('https://accounts.spotify.com/api/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': clientId,
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'code_verifier': verifier,
      },
    );

    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    await _saveTokenResponse(data);
  }

  Future<void> _saveTokenResponse(Map<String, dynamic> data) async {
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
    if (access != null && access.isNotEmpty) {
      await _storage.write(key: _kAccessToken, value: access);
      final exp = DateTime.now()
          .add(Duration(seconds: expiresIn - 60))
          .millisecondsSinceEpoch
          .toString();
      await _storage.write(key: _kExpiresAt, value: exp);
    }
    if (refresh != null && refresh.isNotEmpty) {
      await _storage.write(key: _kRefreshToken, value: refresh);
    }
  }

  Future<String?> getValidAccessToken() async {
    final access = await _storage.read(key: _kAccessToken);
    if (access == null || access.isEmpty) return null;
    final expMs = int.tryParse((await _storage.read(key: _kExpiresAt)) ?? '') ?? 0;
    if (DateTime.now().millisecondsSinceEpoch < expMs) {
      return access;
    }
    // Attempt refresh
    final refresh = await _storage.read(key: _kRefreshToken);
    final clientId =
        await IntegrationsConfigService.instance.getSpotifyClientId();
    if (refresh == null || refresh.isEmpty || clientId.isEmpty) return null;
    try {
      final res = await http.post(
        Uri.parse('https://accounts.spotify.com/api/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': clientId,
          'grant_type': 'refresh_token',
          'refresh_token': refresh,
        },
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveTokenResponse(data);
        return data['access_token'] as String?;
      }
    } catch (_) {}
    return null;
  }

  Future<void> disconnect() async {
    await _linkSub?.cancel();
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kExpiresAt);
    await _storage.delete(key: _kVerifier);
  }

  // ---------------------------------------------------------------------------
  // SPOTIFY WEB API CALLS
  // ---------------------------------------------------------------------------

  Future<Map<String, String>?> _authHeaders() async {
    final token = await getValidAccessToken();
    if (token == null) return null;
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<Map<String, dynamic>?> getMe() async {
    final headers = await _authHeaders();
    if (headers == null) return null;
    final res = await http.get(
      Uri.parse('https://api.spotify.com/v1/me'),
      headers: headers,
    );
    if (res.statusCode != 200) return null;
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<SpotifyPlaylist>> getMyPlaylists() async {
    final headers = await _authHeaders();
    if (headers == null) return [];
    final res = await http.get(
      Uri.parse('https://api.spotify.com/v1/me/playlists?limit=12'),
      headers: headers,
    );
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return ((data['items'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => SpotifyPlaylist.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<SpotifyPlaybackState?> getPlaybackState() async {
    final headers = await _authHeaders();
    if (headers == null) return null;
    final res = await http.get(
      Uri.parse('https://api.spotify.com/v1/me/player'),
      headers: headers,
    );
    if (res.statusCode != 200 || res.body.isEmpty) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final item = data['item'] as Map?;
    final device = data['device'] as Map?;
    return SpotifyPlaybackState(
      isPlaying: data['is_playing'] == true,
      progressMs: (data['progress_ms'] as num?)?.toInt() ?? 0,
      track: item != null
          ? SpotifyTrack.fromJson(Map<String, dynamic>.from(item))
          : null,
      deviceName: device?['name'] as String?,
    );
  }

  Future<List<SpotifyTrack>> searchTracks(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final headers = await _authHeaders();
    if (headers == null) return [];
    final uri = Uri.https('api.spotify.com', '/v1/search', {
      'q': q,
      'type': 'track',
      'limit': '10',
    });
    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final tracks = ((data['tracks'] as Map?)?['items'] as List?) ?? const [];
    return tracks
        .whereType<Map>()
        .map((e) => SpotifyTrack.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<String?> controlPlayback(
    String action, {
    String? trackUri,
    String? contextUri,
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return 'Sesión de Spotify expirada.';
    http.Response res;
    switch (action) {
      case 'play':
        res = await http.put(
          Uri.parse('https://api.spotify.com/v1/me/player/play'),
          headers: headers,
          body: trackUri != null
              ? jsonEncode({'uris': [trackUri]})
              : contextUri != null
                  ? jsonEncode({'context_uri': contextUri})
                  : null,
        );
        break;
      case 'pause':
        res = await http.put(
          Uri.parse('https://api.spotify.com/v1/me/player/pause'),
          headers: headers,
        );
        break;
      case 'next':
        res = await http.post(
          Uri.parse('https://api.spotify.com/v1/me/player/next'),
          headers: headers,
        );
        break;
      case 'previous':
        res = await http.post(
          Uri.parse('https://api.spotify.com/v1/me/player/previous'),
          headers: headers,
        );
        break;
      default:
        return null;
    }
    if (res.statusCode == 204 || res.statusCode == 200) return null;
    if (res.statusCode == 404) {
      return 'Abre Spotify en tu teléfono o PC para activar un dispositivo.';
    }
    if (res.statusCode == 403) {
      return 'El control remoto de reproducción requiere Spotify Premium.';
    }
    return 'Spotify respondió HTTP ${res.statusCode}.';
  }

  String _generateCodeVerifier() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rand = Random.secure();
    return List.generate(64, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  String _generateCodeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }
}
