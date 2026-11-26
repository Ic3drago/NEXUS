import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class OnlineMusicResult {
  const OnlineMusicResult({
    required this.id,
    required this.title,
    required this.author,
    required this.duration,
    required this.thumbnailUrl,
    this.directStreamUrl,
    this.videoId,
    this.badge = 'Completa',
  });

  final String id;
  final String title;
  final String author;
  final Duration duration;
  final String thumbnailUrl;
  final String? directStreamUrl;
  final String? videoId;
  final String badge; // 'Completa' | 'Preview'

  String get formattedDuration {
    if (duration == Duration.zero) return '--:--';
    final hours = duration.inHours;
    final mins = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mins:$secs' : '$mins:$secs';
  }
}

class ResolvedOnlineAudio {
  const ResolvedOnlineAudio({
    required this.streamInfo,
    required this.clientName,
    required this.userAgent,
  });

  final AudioOnlyStreamInfo streamInfo;
  final String clientName;
  final String userAgent;
}

/// Fast, reliable online music service:
/// - Primary: **Audius Public API** (full-length MP3 streams, free, no API key, no IP blocks)
///   + **iTunes Search API** (mainstream catalog HD M4A previews, zero rate limits)
/// - Secondary fallback: single-shot `youtube_explode_dart` without retry storms
/// - Offline downloads (Premium) for direct HTTP streams & video streams
/// - Automatic lyrics lookup via **LRCLIB**
class MusicOnlineService {
  MusicOnlineService._();
  static final MusicOnlineService instance = MusicOnlineService._();

  static const _androidVrUserAgent =
      'com.google.android.apps.youtube.vr.oculus/1.56.21 '
      '(Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip';

  static const _maxTempCacheFiles = 6;
  static const _audiusAppName = 'NEXUS_MUSIC';

  final YoutubeExplode _yt = YoutubeExplode();
  String? _audiusHost;

  Future<String> _getAudiusHost() async {
    if (_audiusHost != null) return _audiusHost!;
    try {
      final res = await http
          .get(Uri.parse('https://api.audius.co'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final hosts = (decoded['data'] as List?)?.cast<String>() ?? const [];
        if (hosts.isNotEmpty) {
          _audiusHost = hosts.first;
          debugPrint('[MusicOnlineService] Audius host: $_audiusHost');
          return _audiusHost!;
        }
      }
    } catch (e) {
      debugPrint('[MusicOnlineService] Audius discovery fallback: $e');
    }
    _audiusHost = 'https://discoveryprovider.audius.co';
    return _audiusHost!;
  }

  /// Searches Audius (full-length tracks) and iTunes (mainstream HD previews)
  /// in parallel so every result plays immediately without IP rate limits.
  Future<List<OnlineMusicResult>> searchOnline(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];

    final futures = await Future.wait<List<OnlineMusicResult>>([
      _searchAudius(clean),
      _searchItunes(clean),
    ]);

    final audiusTracks = futures[0];
    final itunesTracks = futures[1];

    // Interleave full tracks first, then mainstream HD results
    final combined = <OnlineMusicResult>[
      ...audiusTracks.take(10),
      ...itunesTracks.take(10),
    ];

    debugPrint(
      '[MusicOnlineService] Search "$clean" -> '
      '${audiusTracks.length} Audius + ${itunesTracks.length} iTunes',
    );
    return combined;
  }

  Future<List<OnlineMusicResult>> _searchAudius(String query) async {
    try {
      final host = await _getAudiusHost();
      final uri = Uri.parse('$host/v1/tracks/search').replace(
        queryParameters: {
          'query': query,
          'app_name': _audiusAppName,
        },
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (decoded['data'] as List?) ?? const [];
      final items = <OnlineMusicResult>[];

      for (final raw in list.take(12)) {
        if (raw is! Map) continue;
        final id = (raw['id'] as String?) ?? '';
        final title = (raw['title'] as String?)?.trim() ?? '';
        if (id.isEmpty || title.isEmpty) continue;

        final user = raw['user'] as Map?;
        final artist = (user?['name'] as String?)?.trim() ?? 'Artista independiente';
        final durationSec = (raw['duration'] as num?)?.toInt() ?? 0;
        final artwork = raw['artwork'] as Map?;
        final cover = (artwork?['480x480'] as String?) ??
            (artwork?['150x150'] as String?) ??
            '';
        final streamUrl = '$host/v1/tracks/$id/stream?app_name=$_audiusAppName';

        items.add(
          OnlineMusicResult(
            id: 'aud_$id',
            title: title,
            author: artist,
            duration: Duration(seconds: durationSec),
            thumbnailUrl: cover,
            directStreamUrl: streamUrl,
            badge: 'Completa',
          ),
        );
      }
      return items;
    } catch (e) {
      debugPrint('[MusicOnlineService] Audius search error: $e');
      return const [];
    }
  }

  Future<List<OnlineMusicResult>> _searchItunes(String query) async {
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': query,
        'media': 'music',
        'entity': 'song',
        'limit': '12',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (decoded['results'] as List?) ?? const [];
      final items = <OnlineMusicResult>[];

      for (final raw in list) {
        if (raw is! Map) continue;
        final trackId = raw['trackId']?.toString() ?? '';
        final title = (raw['trackName'] as String?)?.trim() ?? '';
        final previewUrl = (raw['previewUrl'] as String?)?.trim() ?? '';
        if (trackId.isEmpty || title.isEmpty || previewUrl.isEmpty) continue;

        final artist = (raw['artistName'] as String?)?.trim() ?? 'Artista';
        final durationMs = (raw['trackTimeMillis'] as num?)?.toInt() ?? 30000;
        final art100 = (raw['artworkUrl100'] as String?) ?? '';
        final cover = art100.replaceAll('100x100bb', '600x600bb');

        items.add(
          OnlineMusicResult(
            id: 'itu_$trackId',
            title: title,
            author: artist,
            duration: Duration(milliseconds: durationMs),
            thumbnailUrl: cover,
            directStreamUrl: previewUrl,
            badge: 'Preview HD',
          ),
        );
      }
      return items;
    } catch (e) {
      debugPrint('[MusicOnlineService] iTunes search error: $e');
      return const [];
    }
  }

  /// Single-shot resolution for legacy videoId tracks (no retry loops on HTTP 429).
  Future<ResolvedOnlineAudio> resolveBestAudioStream(String videoId) async {
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(
        videoId,
        ytClients: [YoutubeApiClient.androidVr, YoutubeApiClient.ios],
      );
      final audioStreams = manifest.audioOnly;
      if (audioStreams.isEmpty) {
        throw Exception('No se encontró flujo de audio disponible.');
      }
      final mp4Streams = audioStreams.where(
        (s) => s.container.name.toLowerCase() == 'mp4',
      );
      final best = mp4Streams.isNotEmpty
          ? mp4Streams.withHighestBitrate()
          : audioStreams.withHighestBitrate();

      debugPrint(
        '[MusicOnlineService] Resolved legacy video $videoId -> '
        'container=${best.container.name}, bitrate=${best.bitrate}',
      );
      return ResolvedOnlineAudio(
        streamInfo: best,
        clientName: 'androidVr/ios',
        userAgent: _androidVrUserAgent,
      );
    } on RequestLimitExceededException {
      debugPrint('[MusicOnlineService] Rate limit (429) for $videoId.');
      throw Exception(
        'Límite temporal de red alcanzado para esa pista. Busca la canción nuevamente en el buscador Online.',
      );
    }
  }

  AudioSource createDirectUriAudioSource(ResolvedOnlineAudio resolved) {
    return AudioSource.uri(
      resolved.streamInfo.url,
      headers: {'User-Agent': resolved.userAgent},
    );
  }

  Future<File> cacheAudioToTempFile({
    required String trackId,
    required AudioOnlyStreamInfo streamInfo,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir =
        Directory('${tempDir.path}${Platform.pathSeparator}nexus_audio_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final ext =
        streamInfo.container.name.toLowerCase() == 'webm' ? 'webm' : 'm4a';
    final safeId = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final targetFile =
        File('${cacheDir.path}${Platform.pathSeparator}$safeId.$ext');

    if (await targetFile.exists() && await targetFile.length() > 1024) {
      return targetFile;
    }

    final sink = targetFile.openWrite();
    try {
      final stream = _yt.videos.streamsClient.get(streamInfo);
      await for (final chunk in stream) {
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
      unawaited(_pruneOldTempCache(cacheDir, keepFilePath: targetFile.path));
      return targetFile;
    } catch (e) {
      await sink.close();
      if (await targetFile.exists()) {
        try {
          await targetFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> _pruneOldTempCache(
    Directory cacheDir, {
    required String keepFilePath,
  }) async {
    try {
      final files = cacheDir.listSync().whereType<File>().toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      if (files.length <= _maxTempCacheFiles) return;
      for (final old in files.skip(_maxTempCacheFiles)) {
        if (old.path == keepFilePath) continue;
        try {
          await old.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Downloads a direct HTTP audio URL (Audius MP3 / iTunes M4A / custom URL)
  /// into private app storage (`<appDocs>/nexus_downloads/<safeId>.<ext>`)
  /// with live progress [0.0..1.0].
  Future<String> downloadDirectUrlToPrivateStorage({
    required String url,
    required String safeId,
    required void Function(double progress) onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Las descargas offline solo están disponibles en dispositivos móviles o escritorio.',
      );
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final dlDir =
        Directory('${docsDir.path}${Platform.pathSeparator}nexus_downloads');
    if (!await dlDir.exists()) {
      await dlDir.create(recursive: true);
    }

    final ext = url.toLowerCase().contains('.m4a') ? 'm4a' : 'mp3';
    final cleanName = safeId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = '${dlDir.path}${Platform.pathSeparator}$cleanName.$ext';
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }

    final client = http.Client();
    final sink = file.openWrite();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(const Duration(seconds: 20));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('HTTP ${res.statusCode} al descargar audio.');
      }

      final totalBytes = res.contentLength ?? 0;
      var received = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress((received / totalBytes).clamp(0.0, 0.99));
        }
      }
      await sink.flush();
      await sink.close();
      onProgress(1.0);
      debugPrint('[MusicOnlineService] Downloaded offline track -> $filePath');
      return filePath;
    } catch (e) {
      await sink.close();
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Legacy download for tracks that only have a videoId.
  Future<String> downloadAudioToPrivateStorage({
    required String videoId,
    required String safeId,
    required void Function(double progress) onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Las descargas offline solo están disponibles en dispositivos móviles o escritorio.',
      );
    }

    final resolved = await resolveBestAudioStream(videoId);
    final best = resolved.streamInfo;
    final ext = best.container.name.toLowerCase() == 'webm' ? 'webm' : 'm4a';

    final docsDir = await getApplicationDocumentsDirectory();
    final dlDir =
        Directory('${docsDir.path}${Platform.pathSeparator}nexus_downloads');
    if (!await dlDir.exists()) {
      await dlDir.create(recursive: true);
    }

    final cleanName = safeId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = '${dlDir.path}${Platform.pathSeparator}$cleanName.$ext';
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }

    final totalBytes = best.size.totalBytes;
    var received = 0;
    final sink = file.openWrite();
    try {
      final stream = _yt.videos.streamsClient.get(best);
      await for (final chunk in stream) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress((received / totalBytes).clamp(0.0, 0.99));
        }
      }
      await sink.flush();
      await sink.close();
      onProgress(1.0);
      return filePath;
    } catch (e) {
      await sink.close();
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Fetches song lyrics automatically from the public LRCLIB API.
  Future<String?> fetchLyricsFromLrcLib({
    required String title,
    required String artist,
  }) async {
    final cleanedTitle = title
        .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
        .replaceAll(
          RegExp(r'official\s*(video|audio|mv|lyric)', caseSensitive: false),
          '',
        )
        .trim();
    final cleanedArtist = artist
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    final q = '$cleanedTitle $cleanedArtist'.trim();
    if (q.isEmpty) return null;

    final uri = Uri.https('lrclib.net', '/api/search', {'q': q});
    try {
      final res = await http.get(
        uri,
        headers: const {'User-Agent': 'NEXUS-Music/1.0'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final list = jsonDecode(res.body);
      if (list is! List || list.isEmpty) return null;

      for (final item in list) {
        if (item is! Map) continue;
        final plain = (item['plainLyrics'] as String?)?.trim();
        if (plain != null && plain.isNotEmpty) return plain;
        final synced = (item['syncedLyrics'] as String?)?.trim();
        if (synced != null && synced.isNotEmpty) {
          return synced
              .replaceAll(RegExp(r'\[\d{2}:\d{2}\.\d{2,3}\]\s?'), '')
              .trim();
        }
      }
    } catch (e) {
      debugPrint('[MusicOnlineService] LRCLIB lookup error: $e');
    }
    return null;
  }
}
