import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_online_service.dart';

class NexusTrack {
  const NexusTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.audioSource,
    this.isLocalFile = false,
    this.coverUrl,
    this.lyrics,
    this.isFavorite = false,
    this.durationMs = 0,
    this.onlineVideoId,
    this.localDownloadPath,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String audioSource; // HTTPS URL, local file path, or empty if resolved via onlineVideoId
  final bool isLocalFile;
  final String? coverUrl;
  final String? lyrics;
  final bool isFavorite;
  final int durationMs;
  final String? onlineVideoId;
  final String? localDownloadPath;

  bool get isDownloaded =>
      localDownloadPath != null && localDownloadPath!.isNotEmpty;

  NexusTrack copyWith({
    String? title,
    String? artist,
    String? album,
    String? audioSource,
    String? lyrics,
    bool? isFavorite,
    int? durationMs,
    String? onlineVideoId,
    String? localDownloadPath,
    bool clearLocalDownloadPath = false,
  }) {
    return NexusTrack(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      audioSource: audioSource ?? this.audioSource,
      isLocalFile: isLocalFile,
      coverUrl: coverUrl,
      lyrics: lyrics ?? this.lyrics,
      isFavorite: isFavorite ?? this.isFavorite,
      durationMs: durationMs ?? this.durationMs,
      onlineVideoId: onlineVideoId ?? this.onlineVideoId,
      localDownloadPath: clearLocalDownloadPath
          ? null
          : (localDownloadPath ?? this.localDownloadPath),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'audioSource': audioSource,
        'isLocalFile': isLocalFile,
        'coverUrl': coverUrl,
        'lyrics': lyrics,
        'isFavorite': isFavorite,
        'durationMs': durationMs,
        'onlineVideoId': onlineVideoId,
        'localDownloadPath': localDownloadPath,
      };

  factory NexusTrack.fromJson(Map<String, dynamic> j) => NexusTrack(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? 'Sin título',
        artist: (j['artist'] as String?) ?? 'Artista independiente',
        album: (j['album'] as String?) ?? 'Sencillo',
        audioSource: (j['audioSource'] as String?) ?? '',
        isLocalFile: j['isLocalFile'] == true,
        coverUrl: j['coverUrl'] as String?,
        lyrics: j['lyrics'] as String?,
        isFavorite: j['isFavorite'] == true,
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        onlineVideoId: j['onlineVideoId'] as String?,
        localDownloadPath: j['localDownloadPath'] as String?,
      );
}

class NexusPlaylist {
  const NexusPlaylist({
    required this.id,
    required this.name,
    required this.trackIds,
  });

  final String id;
  final String name;
  final List<String> trackIds;

  NexusPlaylist copyWith({String? name, List<String>? trackIds}) =>
      NexusPlaylist(
        id: id,
        name: name ?? this.name,
        trackIds: trackIds ?? this.trackIds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trackIds': trackIds,
      };

  factory NexusPlaylist.fromJson(Map<String, dynamic> j) => NexusPlaylist(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? 'Mi Playlist',
        trackIds: List<String>.from((j['trackIds'] as List?) ?? const []),
      );
}

/// Real audio engine powered by just_audio with:
/// - Online audio streaming via MusicOnlineService
/// - Premium offline downloads to private app storage with progress tracking
/// - Persistent listening history (recently played & most played)
/// - Automatic lyrics lookup via LRCLIB
/// - Dynamic cover palette extraction via ColorScheme.fromImageProvider
class NexusAudioEngine extends ChangeNotifier {
  NexusAudioEngine._() {
    _bindPlayerStreams();
  }

  static final NexusAudioEngine instance = NexusAudioEngine._();

  static const _tracksPrefsKey = 'nexus_music_tracks_v1';
  static const _playlistsPrefsKey = 'nexus_music_playlists_v1';
  static const _downloadsPrefsKey = 'nexus_music_downloads_v1';
  static const _historyPrefsKey = 'nexus_music_history_v1';

  final AudioPlayer _player = AudioPlayer();
  final Map<String, Color> _paletteCache = {};
  final Map<String, double> _downloadProgress = {};

  bool _initialized = false;
  List<NexusTrack> _library = [];
  List<NexusTrack> _queue = [];
  List<NexusPlaylist> _playlists = [];
  List<NexusTrack> _downloads = [];
  List<String> _recentTrackIds = [];
  Map<String, int> _playCounts = {};

  int _currentIndex = -1;
  int _playRequestId = 0;
  bool _isSwitchingTrack = false;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _shuffleEnabled = false;
  LoopMode _loopMode = LoopMode.off;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Color _dominantColor = const Color(0xFF5B5BD6);
  String? _lastError;

  List<NexusTrack> get library => List.unmodifiable(_library);
  List<NexusTrack> get queue => List.unmodifiable(_queue);
  List<NexusPlaylist> get playlists => List.unmodifiable(_playlists);
  List<NexusTrack> get downloads => List.unmodifiable(_downloads);
  Map<String, double> get downloadProgress => Map.unmodifiable(_downloadProgress);

  int get currentIndex => _currentIndex;
  NexusTrack? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get shuffleEnabled => _shuffleEnabled;
  LoopMode get loopMode => _loopMode;
  Duration get position => _position;
  Duration get duration => _duration;
  Color get dominantColor => _dominantColor;
  String? get lastError => _lastError;

  bool isDownloading(String trackId) => _downloadProgress.containsKey(trackId);
  double? progressFor(String trackId) => _downloadProgress[trackId];

  bool isTrackDownloaded(String trackIdOrVideoId) {
    return _downloads.any(
      (d) => d.id == trackIdOrVideoId || d.onlineVideoId == trackIdOrVideoId,
    );
  }

  int playCountFor(String trackId) => _playCounts[trackId] ?? 0;

  List<NexusTrack> get recentlyPlayed {
    final byId = <String, NexusTrack>{
      for (final d in _downloads) d.id: d,
      for (final t in _library) t.id: t,
    };
    final result = <NexusTrack>[];
    for (final id in _recentTrackIds) {
      final found = byId[id];
      if (found != null) result.add(found);
      if (result.length >= 12) break;
    }
    return result;
  }

  List<NexusTrack> get mostPlayed {
    final byId = <String, NexusTrack>{
      for (final d in _downloads) d.id: d,
      for (final t in _library) t.id: t,
    };
    final entries = _playCounts.entries
        .where((e) => e.value > 0 && byId.containsKey(e.key))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(12).map((e) => byId[e.key]!).toList();
  }

  void _bindPlayerStreams() {
    // Keep ExoPlayer's native loop mode OFF; loop logic is handled explicitly.
    unawaited(_player.setLoopMode(LoopMode.off));

    _player.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      _isBuffering = state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;
      if (state.processingState == ProcessingState.completed &&
          !_isSwitchingTrack) {
        _handleTrackCompleted();
      }
      notifyListeners();
    });

    _player.positionStream.listen((pos) {
      _position = pos;
      notifyListeners();
    });

    _player.durationStream.listen((dur) {
      if (dur != null) {
        _duration = dur;
        notifyListeners();
      }
    });
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();

    final rawTracks = prefs.getString(_tracksPrefsKey);
    if (rawTracks != null && rawTracks.isNotEmpty) {
      try {
        _library = (jsonDecode(rawTracks) as List)
            .map((e) => NexusTrack.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }

    final rawPlaylists = prefs.getString(_playlistsPrefsKey);
    if (rawPlaylists != null && rawPlaylists.isNotEmpty) {
      try {
        _playlists = (jsonDecode(rawPlaylists) as List)
            .map((e) =>
                NexusPlaylist.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }

    final rawDownloads = prefs.getString(_downloadsPrefsKey);
    if (rawDownloads != null && rawDownloads.isNotEmpty) {
      try {
        _downloads = (jsonDecode(rawDownloads) as List)
            .map((e) => NexusTrack.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }

    final rawHistory = prefs.getString(_historyPrefsKey);
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(rawHistory) as Map);
        _recentTrackIds =
            List<String>.from((decoded['recent'] as List?) ?? const []);
        final rawCounts = decoded['counts'] as Map?;
        if (rawCounts != null) {
          _playCounts = rawCounts.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          );
        }
      } catch (_) {}
    }

    if (_queue.isEmpty && _library.isNotEmpty) {
      _queue = List.of(_library);
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _tracksPrefsKey,
      jsonEncode(_library.map((t) => t.toJson()).toList()),
    );
    await prefs.setString(
      _playlistsPrefsKey,
      jsonEncode(_playlists.map((p) => p.toJson()).toList()),
    );
    await prefs.setString(
      _downloadsPrefsKey,
      jsonEncode(_downloads.map((d) => d.toJson()).toList()),
    );
    await prefs.setString(
      _historyPrefsKey,
      jsonEncode({
        'recent': _recentTrackIds,
        'counts': _playCounts,
      }),
    );
  }

  Future<void> _recordPlay(NexusTrack track) async {
    _recentTrackIds.remove(track.id);
    _recentTrackIds.insert(0, track.id);
    if (_recentTrackIds.length > 40) {
      _recentTrackIds = _recentTrackIds.sublist(0, 40);
    }
    _playCounts[track.id] = (_playCounts[track.id] ?? 0) + 1;
    await _persist();
  }

  Future<int> importScannedTracks(List<NexusTrack> scanned) async {
    final existingSources = _library.map((t) => t.audioSource).toSet();
    var added = 0;
    for (final track in scanned) {
      if (existingSources.contains(track.audioSource)) continue;
      _library.add(track);
      existingSources.add(track.audioSource);
      added++;
    }
    if (added > 0) {
      if (_queue.isEmpty) _queue = List.of(_library);
      await _persist();
      notifyListeners();
    }
    return added;
  }

  Future<void> addTrack(NexusTrack track, {bool playImmediately = false}) async {
    _library.removeWhere((t) => t.id == track.id);
    _library.insert(0, track);
    _queue.removeWhere((t) => t.id == track.id);
    _queue.insert(0, track);
    if (_currentIndex >= 0) _currentIndex += 1;
    await _persist();
    notifyListeners();
    if (playImmediately) {
      await playQueueIndex(0);
    }
  }

  NexusTrack trackFromOnlineResult(OnlineMusicResult item) {
    final id = item.id;
    final existingDownload = _downloads.cast<NexusTrack?>().firstWhere(
          (d) =>
              d?.id == id ||
              (item.videoId != null && d?.onlineVideoId == item.videoId),
          orElse: () => null,
        );
    final existingLib = _library.cast<NexusTrack?>().firstWhere(
          (t) => t?.id == id,
          orElse: () => null,
        );
    return NexusTrack(
      id: id,
      title: item.title,
      artist: item.author,
      album: 'Música Online · ${item.badge}',
      audioSource: item.directStreamUrl ?? '',
      isLocalFile: false,
      coverUrl: item.thumbnailUrl.isNotEmpty ? item.thumbnailUrl : null,
      lyrics: existingLib?.lyrics ?? existingDownload?.lyrics,
      isFavorite: existingLib?.isFavorite ?? false,
      durationMs: item.duration.inMilliseconds,
      onlineVideoId: item.videoId,
      localDownloadPath: existingDownload?.localDownloadPath,
    );
  }

  Future<void> playOnlineResult(OnlineMusicResult item) async {
    final track = trackFromOnlineResult(item);
    await addTrack(track, playImmediately: true);
  }

  Future<NexusTrack> downloadTrackOffline(NexusTrack track) async {
    final hasDirectUrl = track.audioSource.startsWith('http');
    final videoId = track.onlineVideoId;
    if (!hasDirectUrl && (videoId == null || videoId.isEmpty)) {
      throw Exception('Esta pista ya es local o no tiene un origen descargable.');
    }
    if (_downloadProgress.containsKey(track.id)) return track;

    _downloadProgress[track.id] = 0.02;
    notifyListeners();

    try {
      final savedPath = hasDirectUrl
          ? await MusicOnlineService.instance.downloadDirectUrlToPrivateStorage(
              url: track.audioSource,
              safeId: track.id,
              onProgress: (p) {
                _downloadProgress[track.id] = p;
                notifyListeners();
              },
            )
          : await MusicOnlineService.instance.downloadAudioToPrivateStorage(
              videoId: videoId!,
              safeId: track.id,
              onProgress: (p) {
                _downloadProgress[track.id] = p;
                notifyListeners();
              },
            );

      final updated = track.copyWith(localDownloadPath: savedPath);
      _downloads.removeWhere((d) => d.id == updated.id);
      _downloads.insert(0, updated);

      final libIdx = _library.indexWhere((t) => t.id == updated.id);
      if (libIdx >= 0) {
        _library[libIdx] = updated;
      } else {
        _library.insert(0, updated);
      }
      _queue = _queue.map((t) => t.id == updated.id ? updated : t).toList();

      _downloadProgress.remove(track.id);
      await _persist();
      notifyListeners();
      return updated;
    } catch (e) {
      _downloadProgress.remove(track.id);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteDownload(String trackId) async {
    final existing = _downloads.cast<NexusTrack?>().firstWhere(
          (d) => d?.id == trackId,
          orElse: () => null,
        );
    if (!kIsWeb && existing?.localDownloadPath != null) {
      try {
        final f = File(existing!.localDownloadPath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _downloads.removeWhere((d) => d.id == trackId);
    _library = _library
        .map((t) => t.id == trackId ? t.copyWith(clearLocalDownloadPath: true) : t)
        .toList();
    _queue = _queue
        .map((t) => t.id == trackId ? t.copyWith(clearLocalDownloadPath: true) : t)
        .toList();
    await _persist();
    notifyListeners();
  }

  Future<String?> fetchLyricsForTrack(NexusTrack track) async {
    final fetched = await MusicOnlineService.instance.fetchLyricsFromLrcLib(
      title: track.title,
      artist: track.artist,
    );
    if (fetched != null && fetched.isNotEmpty) {
      await updateLyrics(track.id, fetched);
    }
    return fetched;
  }

  Future<void> removeTrack(String trackId) async {
    final wasCurrent = currentTrack?.id == trackId;
    _library.removeWhere((t) => t.id == trackId);
    final qIdx = _queue.indexWhere((t) => t.id == trackId);
    if (qIdx >= 0) {
      _queue.removeAt(qIdx);
      if (qIdx < _currentIndex) {
        _currentIndex -= 1;
      } else if (wasCurrent) {
        await _player.stop();
        _currentIndex = _queue.isNotEmpty ? 0 : -1;
      }
    }
    _playlists = _playlists
        .map(
          (p) => p.copyWith(
            trackIds: p.trackIds.where((id) => id != trackId).toList(),
          ),
        )
        .toList();
    await _persist();
    notifyListeners();
  }

  Future<void> playFromList(List<NexusTrack> tracks, int index) async {
    if (tracks.isEmpty || index < 0 || index >= tracks.length) return;
    _queue = List.of(tracks);
    await playQueueIndex(index);
  }

  Future<void> playQueueIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;

    final requestId = ++_playRequestId;
    final track = _queue[index];

    _isSwitchingTrack = true;
    _currentIndex = index;
    _lastError = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isBuffering = true;
    notifyListeners();

    _updateDynamicColorFor(track);
    unawaited(_recordPlay(track));

    try {
      // Stop any previous playback cleanly before loading the new source
      await _player.stop();
      if (requestId != _playRequestId) return;

      // Ensure native loop mode stays off when switching tracks
      await _player.setLoopMode(LoopMode.off);
      if (requestId != _playRequestId) return;

      // 1. Prefer offline downloaded file if available
      if (!kIsWeb &&
          track.localDownloadPath != null &&
          track.localDownloadPath!.isNotEmpty &&
          await File(track.localDownloadPath!).exists()) {
        if (requestId != _playRequestId) return;
        debugPrint(
          '[NexusAudioEngine] [req#$requestId] Playing OFFLINE file for '
          '"${track.title}": ${track.localDownloadPath}',
        );
        await _player.setAudioSource(
          AudioSource.file(track.localDownloadPath!),
        );
      } else if (track.isLocalFile) {
        debugPrint(
          '[NexusAudioEngine] [req#$requestId] Playing LOCAL file for '
          '"${track.title}": ${track.audioSource}',
        );
        await _player.setAudioSource(AudioSource.file(track.audioSource));
      } else if (track.audioSource.startsWith('http')) {
        debugPrint(
          '[NexusAudioEngine] [req#$requestId] Playing DIRECT STREAM for '
          '"${track.title}" (id=${track.id}): ${track.audioSource}',
        );
        await _player.setAudioSource(
          AudioSource.uri(Uri.parse(track.audioSource)),
        );
      } else if (track.onlineVideoId != null &&
          track.onlineVideoId!.isNotEmpty) {
        final resolved = await MusicOnlineService.instance
            .resolveBestAudioStream(track.onlineVideoId!);
        if (requestId != _playRequestId) return;
        try {
          final uriSource = MusicOnlineService.instance
              .createDirectUriAudioSource(resolved);
          debugPrint(
            '[NexusAudioEngine] [req#$requestId] Attempting DIRECT URI via '
            '${resolved.clientName} for "${track.title}"...',
          );
          await _player
              .setAudioSource(uriSource)
              .timeout(const Duration(seconds: 10));
          if (requestId != _playRequestId) return;
          debugPrint(
            '[NexusAudioEngine] [req#$requestId] Playing via DIRECT URI '
            '(client=${resolved.clientName}): "${track.title}"',
          );
        } catch (uriErr) {
          if (requestId != _playRequestId) return;
          debugPrint(
            '[NexusAudioEngine] [req#$requestId] Direct URI failed ($uriErr). '
            'Falling back to LOCAL TEMP CACHE for "${track.title}"...',
          );
          if (kIsWeb) rethrow;
          final tempFile = await MusicOnlineService.instance
              .cacheAudioToTempFile(
            trackId: track.id,
            streamInfo: resolved.streamInfo,
          );
          if (requestId != _playRequestId) return;
          await _player.setAudioSource(AudioSource.file(tempFile.path));
          debugPrint(
            '[NexusAudioEngine] [req#$requestId] Playing via LOCAL TEMP CACHE '
            '(client=${resolved.clientName}): ${tempFile.path}',
          );
        }
      } else {
        await _player.setUrl(track.audioSource);
      }

      if (requestId != _playRequestId) return;
      // Release switching guard just before starting playback
      _isSwitchingTrack = false;
      await _player.play();
    } catch (e, st) {
      if (requestId != _playRequestId) return;
      debugPrint(
        '[NexusAudioEngine] [req#$requestId] Playback failed for '
        '"${track.title}" (id=${track.id}): $e\n$st',
      );
      _isBuffering = false;
      _lastError = 'No se pudo reproducir "${track.title}": $e';
      notifyListeners();
    } finally {
      if (requestId == _playRequestId) {
        _isSwitchingTrack = false;
      }
    }
  }

  Future<void> togglePlayPause() async {
    if (currentTrack == null) {
      if (_queue.isNotEmpty) await playQueueIndex(0);
      return;
    }
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration target) async {
    await _player.seek(target);
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;
    if (_shuffleEnabled && _queue.length > 1) {
      final rand = Random();
      int nextIdx = _currentIndex;
      while (nextIdx == _currentIndex) {
        nextIdx = rand.nextInt(_queue.length);
      }
      await playQueueIndex(nextIdx);
      return;
    }
    if (_currentIndex + 1 < _queue.length) {
      await playQueueIndex(_currentIndex + 1);
    } else if (_loopMode == LoopMode.all) {
      await playQueueIndex(0);
    }
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      await playQueueIndex(_currentIndex - 1);
    } else if (_loopMode == LoopMode.all) {
      await playQueueIndex(_queue.length - 1);
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_loopMode == LoopMode.one) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }
    if (_currentIndex + 1 < _queue.length ||
        _loopMode == LoopMode.all ||
        _shuffleEnabled) {
      await next();
    }
  }

  void toggleShuffle() {
    _shuffleEnabled = !_shuffleEnabled;
    notifyListeners();
  }

  void cycleRepeatMode() {
    _loopMode = switch (_loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    notifyListeners();
  }

  Future<void> toggleFavorite(String trackId) async {
    _library = _library
        .map((t) => t.id == trackId ? t.copyWith(isFavorite: !t.isFavorite) : t)
        .toList();
    _queue = _queue
        .map((t) => t.id == trackId ? t.copyWith(isFavorite: !t.isFavorite) : t)
        .toList();
    _downloads = _downloads
        .map((t) => t.id == trackId ? t.copyWith(isFavorite: !t.isFavorite) : t)
        .toList();
    await _persist();
    notifyListeners();
  }

  Future<void> updateLyrics(String trackId, String lyrics) async {
    _library = _library
        .map((t) => t.id == trackId ? t.copyWith(lyrics: lyrics) : t)
        .toList();
    _queue = _queue
        .map((t) => t.id == trackId ? t.copyWith(lyrics: lyrics) : t)
        .toList();
    _downloads = _downloads
        .map((t) => t.id == trackId ? t.copyWith(lyrics: lyrics) : t)
        .toList();
    await _persist();
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex < 0 || newIndex >= _queue.length) return;
    final moved = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, moved);
    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex += 1;
    }
    notifyListeners();
  }

  Future<void> createPlaylist(String name, {List<String> trackIds = const []}) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    _playlists.insert(
      0,
      NexusPlaylist(
        id: 'pl_${DateTime.now().millisecondsSinceEpoch}',
        name: clean,
        trackIds: List.of(trackIds),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> addTrackToPlaylist(String playlistId, String trackId) async {
    _playlists = _playlists.map((p) {
      if (p.id != playlistId) return p;
      if (p.trackIds.contains(trackId)) return p;
      return p.copyWith(trackIds: [...p.trackIds, trackId]);
    }).toList();
    await _persist();
    notifyListeners();
  }

  Future<void> _updateDynamicColorFor(NexusTrack track) async {
    final url = track.coverUrl;
    if (url == null || url.trim().isEmpty) {
      _dominantColor = _fallbackColorFor(track.id);
      notifyListeners();
      return;
    }
    if (_paletteCache.containsKey(url)) {
      _dominantColor = _paletteCache[url]!;
      notifyListeners();
      return;
    }
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: NetworkImage(url),
        brightness: Brightness.dark,
      );
      _paletteCache[url] = scheme.primary;
      if (currentTrack?.id == track.id) {
        _dominantColor = scheme.primary;
        notifyListeners();
      }
    } catch (_) {
      _dominantColor = _fallbackColorFor(track.id);
      notifyListeners();
    }
  }

  Color _fallbackColorFor(String seed) {
    const palette = [
      Color(0xFF6366F1),
      Color(0xFFEA580C),
      Color(0xFF0D9488),
      Color(0xFFDB2777),
      Color(0xFF7C3AED),
    ];
    return palette[seed.hashCode.abs() % palette.length];
  }
}
