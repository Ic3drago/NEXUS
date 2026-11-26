import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/services/cinema_sync_service.dart';
import '../../core/services/internet_archive_service.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';

/// 100% legal & free Watch Party Cinema Room:
/// - Public-domain movies from Internet Archive API (.mp4 via video_player)
/// - YouTube URLs played in-app via youtube_player_iframe
/// - Real-time sync (video_url, is_playing, current_position) via Supabase Realtime
///   with automatic drift correction when guest drift > 2.0 seconds
/// - Live room chat powered by Supabase Realtime (zero static/mock data)
class CommunityCinemaScreen extends StatefulWidget {
  const CommunityCinemaScreen({
    super.key,
    required this.appState,
    this.roomId = 'sala_principal',
  });

  final AppState appState;
  final String roomId;

  @override
  State<CommunityCinemaScreen> createState() => _CommunityCinemaScreenState();
}

class _CommunityCinemaScreenState extends State<CommunityCinemaScreen> {
  final _chatCtrl = TextEditingController();
  final _chatScrollCtrl = ScrollController();

  VideoPlayerController? _mp4Ctrl;
  YoutubePlayerController? _ytCtrl;
  RealtimeChannel? _roomChannel;
  Timer? _syncTimer;

  String _videoTitle = 'Sala de Cine Comunitaria';
  String _videoUrl = '';
  String _sourceType = 'archive_mp4'; // 'archive_mp4' | 'youtube'
  bool _isPlaying = false;
  double _currentPosSec = 0;
  double _durationSec = 1;
  bool _loadingMedia = false;
  String? _mediaError;

  List<CinemaChatMessage> _messages = [];
  bool _isSendingMsg = false;
  bool _applyingRemoteSync = false;

  @override
  void initState() {
    super.initState();
    _bootstrapRoom();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    CinemaSyncService.instance.unsubscribe(_roomChannel);
    _disposePlayers();
    _chatCtrl.dispose();
    _chatScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _disposePlayers() async {
    final oldMp4 = _mp4Ctrl;
    _mp4Ctrl = null;
    oldMp4?.removeListener(_onMp4Tick);
    await oldMp4?.dispose();

    final oldYt = _ytCtrl;
    _ytCtrl = null;
    await oldYt?.close();
  }

  Future<void> _bootstrapRoom() async {
    final sync = CinemaSyncService.instance;
    try {
      final results = await Future.wait([
        sync.fetchRoom(widget.roomId),
        sync.fetchMessages(widget.roomId),
      ]);
      final room = results[0] as CinemaRoomState?;
      final msgs = results[1] as List<CinemaChatMessage>;

      if (!mounted) return;
      setState(() => _messages = msgs);

      if (room != null && room.videoUrl.isNotEmpty) {
        await _applyRemoteState(room, forceReload: true);
      }

      _roomChannel = sync.subscribeRoom(
        roomId: widget.roomId,
        onRoomUpdate: (state) {
          if (mounted) _applyRemoteState(state);
        },
        onNewMessage: (msg) {
          if (!mounted) return;
          if (!_messages.any((m) => m.id == msg.id)) {
            setState(() => _messages.add(msg));
            _scrollChatToBottom();
          }
        },
      );
    } catch (_) {}

    // Periodic position ticker for YouTube & drift display
    _syncTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      if (_sourceType == 'youtube' && _ytCtrl != null) {
        try {
          final t = await _ytCtrl!.currentTime;
          final d = await _ytCtrl!.duration;
          if (mounted) {
            setState(() {
              _currentPosSec = t;
              if (d > 0) _durationSec = d;
            });
          }
        } catch (_) {}
      }
    });
  }

  Future<void> _applyRemoteState(
    CinemaRoomState remote, {
    bool forceReload = false,
  }) async {
    _applyingRemoteSync = true;
    try {
      final urlChanged = remote.videoUrl != _videoUrl ||
          remote.sourceType != _sourceType ||
          forceReload;
      final targetPos = remote.estimatedLivePosition();

      if (urlChanged && remote.videoUrl.isNotEmpty) {
        await _loadMedia(
          title: remote.title,
          url: remote.videoUrl,
          sourceType: remote.sourceType,
          initialPositionSec: targetPos,
          autoPlay: remote.isPlaying,
          broadcast: false,
        );
        return;
      }

      // Sync Play/Pause & auto-correct drift > 2.0 seconds
      if (_sourceType == 'archive_mp4' &&
          _mp4Ctrl != null &&
          _mp4Ctrl!.value.isInitialized) {
        final localSec = _mp4Ctrl!.value.position.inMilliseconds / 1000.0;
        if ((localSec - targetPos).abs() > 2.0) {
          await _mp4Ctrl!.seekTo(Duration(milliseconds: (targetPos * 1000).round()));
        }
        if (remote.isPlaying && !_mp4Ctrl!.value.isPlaying) {
          await _mp4Ctrl!.play();
        } else if (!remote.isPlaying && _mp4Ctrl!.value.isPlaying) {
          await _mp4Ctrl!.pause();
        }
        if (mounted) setState(() => _isPlaying = remote.isPlaying);
      } else if (_sourceType == 'youtube' && _ytCtrl != null) {
        final localSec = await _ytCtrl!.currentTime;
        if ((localSec - targetPos).abs() > 2.0) {
          await _ytCtrl!.seekTo(seconds: targetPos, allowSeekAhead: true);
        }
        if (remote.isPlaying) {
          await _ytCtrl!.playVideo();
        } else {
          await _ytCtrl!.pauseVideo();
        }
        if (mounted) setState(() => _isPlaying = remote.isPlaying);
      }
    } finally {
      _applyingRemoteSync = false;
    }
  }

  Future<void> _loadMedia({
    required String title,
    required String url,
    required String sourceType,
    double initialPositionSec = 0,
    bool autoPlay = true,
    bool broadcast = true,
  }) async {
    setState(() {
      _loadingMedia = true;
      _mediaError = null;
      _videoTitle = title;
      _videoUrl = url;
      _sourceType = sourceType;
      _currentPosSec = initialPositionSec;
      _durationSec = 1;
    });

    await _disposePlayers();

    try {
      if (sourceType == 'youtube') {
        final videoId = YoutubePlayerController.convertUrlToId(url) ?? url;
        if (videoId.isEmpty) {
          throw Exception('Enlace de YouTube no válido.');
        }
        final yt = YoutubePlayerController.fromVideoId(
          videoId: videoId,
          autoPlay: autoPlay,
          startSeconds: initialPositionSec,
          params: const YoutubePlayerParams(
            showControls: true,
            showFullscreenButton: true,
            mute: false,
          ),
        );
        if (!mounted) {
          await yt.close();
          return;
        }
        setState(() {
          _ytCtrl = yt;
          _isPlaying = autoPlay;
          _loadingMedia = false;
        });
      } else {
        final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
        await ctrl.initialize();
        if (!mounted) {
          await ctrl.dispose();
          return;
        }
        if (initialPositionSec > 1) {
          await ctrl.seekTo(
            Duration(milliseconds: (initialPositionSec * 1000).round()),
          );
        }
        ctrl.addListener(_onMp4Tick);
        if (autoPlay) await ctrl.play();
        setState(() {
          _mp4Ctrl = ctrl;
          _isPlaying = autoPlay;
          _durationSec =
              (ctrl.value.duration.inMilliseconds / 1000.0).clamp(1.0, 86400.0);
          _loadingMedia = false;
        });
      }

      if (broadcast) {
        await CinemaSyncService.instance.updateRoomState(
          roomId: widget.roomId,
          title: title,
          videoUrl: url,
          sourceType: sourceType,
          isPlaying: autoPlay,
          currentPosition: initialPositionSec,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _mediaError = e.toString().replaceFirst('Exception: ', '');
          _loadingMedia = false;
        });
      }
    }
  }

  void _onMp4Tick() {
    if (!mounted || _mp4Ctrl == null) return;
    final val = _mp4Ctrl!.value;
    if (!val.isInitialized) return;
    final pos = val.position.inMilliseconds / 1000.0;
    final dur = (val.duration.inMilliseconds / 1000.0).clamp(1.0, 86400.0);
    if ((pos - _currentPosSec).abs() >= 0.4 || val.isPlaying != _isPlaying) {
      setState(() {
        _currentPosSec = pos;
        _durationSec = dur;
        _isPlaying = val.isPlaying;
      });
    }
  }

  Future<void> _togglePlayPause() async {
    if (_applyingRemoteSync || _videoUrl.isEmpty) return;
    final nextPlaying = !_isPlaying;
    if (_sourceType == 'archive_mp4' && _mp4Ctrl != null) {
      if (nextPlaying) {
        await _mp4Ctrl!.play();
      } else {
        await _mp4Ctrl!.pause();
      }
    } else if (_sourceType == 'youtube' && _ytCtrl != null) {
      if (nextPlaying) {
        await _ytCtrl!.playVideo();
      } else {
        await _ytCtrl!.pauseVideo();
      }
    }
    setState(() => _isPlaying = nextPlaying);
    await CinemaSyncService.instance.updateRoomState(
      roomId: widget.roomId,
      isPlaying: nextPlaying,
      currentPosition: _currentPosSec,
    );
  }

  Future<void> _seekTo(double seconds) async {
    if (_videoUrl.isEmpty) return;
    if (_sourceType == 'archive_mp4' && _mp4Ctrl != null) {
      await _mp4Ctrl!.seekTo(Duration(milliseconds: (seconds * 1000).round()));
    } else if (_sourceType == 'youtube' && _ytCtrl != null) {
      await _ytCtrl!.seekTo(seconds: seconds, allowSeekAhead: true);
    }
    setState(() => _currentPosSec = seconds);
    await CinemaSyncService.instance.updateRoomState(
      roomId: widget.roomId,
      isPlaying: _isPlaying,
      currentPosition: seconds,
    );
  }

  Future<void> _sendChatMessage() async {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty || _isSendingMsg) return;

    // Clear input immediately & lock button to prevent duplicate submissions
    _chatCtrl.clear();
    setState(() => _isSendingMsg = true);

    final senderName = widget.appState.currentUser?.globalName ?? 'Invitado';
    final ts = _fmtSec(_currentPosSec);

    try {
      final saved = await CinemaSyncService.instance.sendMessage(
        roomId: widget.roomId,
        senderName: senderName,
        content: text,
        videoTimestamp: ts,
      );
      if (!mounted) return;
      final msg = saved ??
          CinemaChatMessage(
            id: 'local_${DateTime.now().millisecondsSinceEpoch}',
            roomId: widget.roomId,
            senderName: senderName,
            content: text,
            videoTimestamp: ts,
            createdAt: DateTime.now(),
          );
      if (!_messages.any((m) => m.id == msg.id)) {
        setState(() => _messages.add(msg));
        _scrollChatToBottom();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingMsg = false);
    }
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollCtrl.hasClients) {
        _chatScrollCtrl.animateTo(
          _chatScrollCtrl.position.maxScrollExtent + 60,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openMediaPickerSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (ctx) => _CinemaSourcePickerSheet(
        onPickArchiveMovie: (movie, mp4Url) async {
          Navigator.pop(ctx);
          await _loadMedia(
            title: movie.title,
            url: mp4Url,
            sourceType: 'archive_mp4',
            initialPositionSec: 0,
            autoPlay: true,
          );
        },
        onPickYoutubeUrl: (title, ytUrl) async {
          Navigator.pop(ctx);
          await _loadMedia(
            title: title,
            url: ytUrl,
            sourceType: 'youtube',
            initialPositionSec: 0,
            autoPlay: true,
          );
        },
      ),
    );
  }

  String _fmtSec(double s) {
    final total = s.round().clamp(0, 86400);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final sec = (total % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final clampedPos = _currentPosSec.clamp(0.0, _durationSec);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const StitchSparkMark(size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sala de Cine',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Cambiar video',
              icon: Icons.movie_filter_outlined,
              expand: false,
              height: 36,
              onPressed: _openMediaPickerSheet,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Top 16:9 Synchronized Video Player (Internet Archive .mp4 or YouTube)
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: _loadingMedia
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : _mediaError != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Colors.white70,
                                  size: 30,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _mediaError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  onPressed: _openMediaPickerSheet,
                                  child: const Text('Elegir otro video'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _videoUrl.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.theaters_rounded,
                                      size: 40,
                                      color: accent,
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'Elige una película de dominio público o pega un enlace de YouTube',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: _openMediaPickerSheet,
                                      icon: const Icon(Icons.play_arrow_rounded),
                                      label: const Text('Seleccionar video'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _sourceType == 'youtube' && _ytCtrl != null
                              ? YoutubePlayer(controller: _ytCtrl!)
                              : _mp4Ctrl != null && _mp4Ctrl!.value.isInitialized
                                  ? FittedBox(
                                      fit: BoxFit.contain,
                                      child: SizedBox(
                                        width: _mp4Ctrl!.value.size.width,
                                        height: _mp4Ctrl!.value.size.height,
                                        child: VideoPlayer(_mp4Ctrl!),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
            ),
          ),

          // 2. Compact Synchronized Controls Bar (Play/Pause + Progress Slider)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: StitchColors.cardBg(context),
              border: Border(
                bottom: BorderSide(color: StitchColors.border(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _videoTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StitchBadge(
                      label: _sourceType == 'youtube'
                          ? 'YOUTUBE SYNC'
                          : 'ARCHIVE SYNC',
                      color: accent,
                      showDot: _isPlaying,
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: _isPlaying ? 'Pausar sala' : 'Reproducir sala',
                      onPressed: _videoUrl.isEmpty ? null : _togglePlayPause,
                      icon: Icon(
                        _isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        color: accent,
                        size: 30,
                      ),
                    ),
                    Text(
                      _fmtSec(clampedPos),
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                    Expanded(
                      child: Slider(
                        value: clampedPos,
                        min: 0,
                        max: _durationSec,
                        activeColor: accent,
                        onChanged: _videoUrl.isEmpty
                            ? null
                            : (v) => setState(() => _currentPosSec = v),
                        onChangeEnd: _videoUrl.isEmpty ? null : _seekTo,
                      ),
                    ),
                    Text(
                      _fmtSec(_durationSec),
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 3. Live Watch Party Chat (Supabase Realtime)
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Chat en vivo de la sala. Envía un mensaje para comentar la película con los demás participantes.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _chatScrollCtrl,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                m.videoTimestamp,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: cs.onSurface,
                                    height: 1.35,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '${m.senderName}: ',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    TextSpan(text: m.content),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          // 4. Safe Keyboard-Aware Chat Composer with _isSendingMsg lock
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: StitchColors.cardBg(context),
                border: Border(
                  top: BorderSide(color: StitchColors.border(context)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _chatCtrl,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendChatMessage(),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Comenta en vivo...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: _isSendingMsg ? null : _sendChatMessage,
                      child: _isSendingMsg
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 19),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal sheet to pick a legal public-domain movie from Internet Archive
/// or paste a YouTube URL.
class _CinemaSourcePickerSheet extends StatefulWidget {
  const _CinemaSourcePickerSheet({
    required this.onPickArchiveMovie,
    required this.onPickYoutubeUrl,
  });

  final Future<void> Function(ArchiveMovie movie, String mp4Url)
      onPickArchiveMovie;
  final Future<void> Function(String title, String ytUrl) onPickYoutubeUrl;

  @override
  State<_CinemaSourcePickerSheet> createState() =>
      _CinemaSourcePickerSheetState();
}

class _CinemaSourcePickerSheetState extends State<_CinemaSourcePickerSheet> {
  final _searchCtrl = TextEditingController();
  final _ytUrlCtrl = TextEditingController();
  final _ytTitleCtrl = TextEditingController();

  String _tab = 'archive'; // 'archive' | 'youtube'
  List<ArchiveMovie> _movies = [];
  bool _loading = true;
  bool _resolving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadArchive();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _ytUrlCtrl.dispose();
    _ytTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadArchive({String query = ''}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await InternetArchiveService.instance
          .fetchPublicDomainMovies(query: query);
      if (!mounted) return;
      setState(() {
        _movies = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _selectArchiveMovie(ArchiveMovie movie) async {
    if (_resolving) return;
    setState(() => _resolving = true);
    try {
      final mp4 = await InternetArchiveService.instance
          .resolveMp4Url(movie.identifier);
      if (!mounted) return;
      await widget.onPickArchiveMovie(movie, mp4);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cambiar video de la Sala',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: 'archive',
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Dominio Público (Archive)'),
                    ),
                  ),
                  ButtonSegment(
                    value: 'youtube',
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Enlace YouTube'),
                    ),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
            const SizedBox(height: 12),
            if (_tab == 'youtube')
              SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _ytTitleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Título en sala (opcional)',
                        hintText: 'Ej: Corto animado indie',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _ytUrlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'URL de YouTube',
                        hintText: 'https://www.youtube.com/watch?v=...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    StitchGlowButton(
                      label: 'Reproducir YouTube en Sala',
                      icon: Icons.play_arrow_rounded,
                      onPressed: () {
                        final url = _ytUrlCtrl.text.trim();
                        if (url.isEmpty) return;
                        final title = _ytTitleCtrl.text.trim().isNotEmpty
                            ? _ytTitleCtrl.text.trim()
                            : 'Video de YouTube';
                        widget.onPickYoutubeUrl(title, url);
                      },
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (v) => _loadArchive(query: v),
                      decoration: InputDecoration(
                        hintText: 'Buscar película clásica en Internet Archive...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        suffixIcon: IconButton(
                          onPressed: () => _loadArchive(query: _searchCtrl.text),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_resolving)
                      const Padding(
                        padding: EdgeInsets.all(10),
                        child: LinearProgressIndicator(),
                      ),
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : _error != null
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(_error!, textAlign: TextAlign.center),
                                      const SizedBox(height: 10),
                                      FilledButton(
                                        onPressed: () => _loadArchive(
                                          query: _searchCtrl.text,
                                        ),
                                        child: const Text('Reintentar'),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: _movies.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (_, i) {
                                    final m = _movies[i];
                                    return PressScale(
                                      onTap: () => _selectArchiveMovie(m),
                                      child: StitchCard(
                                        padding: const EdgeInsets.all(10),
                                        child: Row(
                                          children: [
                                            EditorialCoverImage(
                                              imageUrl: m.posterUrl,
                                              category: 'cine',
                                              width: 56,
                                              height: 76,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    m.title,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    m.description,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color:
                                                          cs.onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              Icons.play_circle_outline_rounded,
                                              size: 24,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
