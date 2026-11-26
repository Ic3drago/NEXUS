import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/utils/external_actions.dart';
import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

class _CinemaStream {
  const _CinemaStream({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.videoUrl,
    required this.posterUrl,
  });

  final String id;
  final String title;
  final String subtitle;
  final String videoUrl;
  final String posterUrl;
}

const List<_CinemaStream> _kFreeCinemaCatalog = [
  _CinemaStream(
    id: 'sintel',
    title: 'Sintel — Corto Animado HD (Open Movie)',
    subtitle: 'Blender Foundation · Fantasía & Acción · Gratis',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
    posterUrl:
        'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=1100&q=80',
  ),
  _CinemaStream(
    id: 'tears',
    title: 'Tears of Steel — Sci-Fi Live Action',
    subtitle: 'Blender Foundation · Cyberpunk · Gratis',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    posterUrl:
        'https://images.unsplash.com/photo-1536440136628-849c177e76a1?auto=format&fit=crop&w=1100&q=80',
  ),
  _CinemaStream(
    id: 'bunny',
    title: 'Big Buck Bunny — Animación 3D',
    subtitle: 'Open Movie · Comedia · Gratis',
    videoUrl:
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    posterUrl:
        'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?auto=format&fit=crop&w=1100&q=80',
  ),
];

class _WatchComment {
  const _WatchComment(
    this.timestamp,
    this.author,
    this.role,
    this.roleColor,
    this.text,
  );
  final String timestamp;
  final String author;
  final String role;
  final Color roleColor;
  final String text;
}

/// Stitch Screen #8: Sala de Cine Comunitario — Real Video Player + Synced Watch Party Chat
class CommunityCinemaScreen extends StatefulWidget {
  const CommunityCinemaScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<CommunityCinemaScreen> createState() => _CommunityCinemaScreenState();
}

class _CommunityCinemaScreenState extends State<CommunityCinemaScreen> {
  final List<_CinemaStream> _playlist = List.of(_kFreeCinemaCatalog);
  int _activeIndex = 0;

  VideoPlayerController? _controller;
  bool _initializing = true;
  String? _videoError;
  bool _muted = false;

  int _popcorn = 84;
  int _fire = 210;
  int _clap = 62;

  final _commentCtrl = TextEditingController();
  List<LocalEvent> _cinemaEvents = [];
  final List<_WatchComment> _comments = [
    const _WatchComment(
      '00:42',
      'Mateo Morales',
      'VIP',
      StitchColors.indigo,
      'Se ve fluido en HD. Qué buena iluminación en esta escena.',
    ),
    const _WatchComment(
      '01:15',
      'Sofía Restrepo',
      'Host',
      StitchColors.amber,
      'Recuerden que pueden pegar cualquier enlace .mp4 directo desde el botón + arriba.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initPlayer(_playlist[_activeIndex]);
    _loadCinemaEvents();
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  void _onVideoTick() {
    if (mounted) setState(() {});
  }

  Future<void> _initPlayer(_CinemaStream stream) async {
    setState(() {
      _initializing = true;
      _videoError = null;
    });

    final prev = _controller;
    if (prev != null) {
      prev.removeListener(_onVideoTick);
      await prev.dispose();
    }

    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(stream.videoUrl));
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(_muted ? 0.0 : 1.0);
      ctrl.addListener(_onVideoTick);
      await ctrl.play();
      if (mounted) {
        setState(() => _initializing = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _videoError =
              'No se pudo reproducir este enlace directamente. Prueba otro video o ábrelo en el navegador.';
        });
      }
    }
  }

  Future<void> _loadCinemaEvents() async {
    try {
      final res = await widget.appState.api.get(
        '/api/v1/events',
        query: {'category': 'cine'},
      );
      if (!mounted) return;
      setState(() {
        _cinemaEvents = ((res['events'] as List?) ?? const [])
            .map((e) => LocalEvent.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });
    } catch (_) {}
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      ctrl.play();
    }
    setState(() {});
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _controller?.setVolume(_muted ? 0.0 : 1.0);
  }

  void _sendComment() {
    final txt = _commentCtrl.text.trim();
    if (txt.isEmpty) return;
    final pos = _controller?.value.position ?? Duration.zero;
    final me = widget.appState.currentUser?.globalName ?? 'Tú';
    setState(() {
      _comments.insert(
        0,
        _WatchComment(_fmt(pos), me, 'Tú', StitchColors.emerald, txt),
      );
      _commentCtrl.clear();
    });
  }

  Future<void> _addCustomStreamDialog() async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();

    final added = await showDialog<_CinemaStream>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar video a la Sala'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título de la proyección',
                  hintText: 'Ej: Episodio 1 · Corto Indie',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Enlace MP4 / M3U8 o YouTube',
                  hintText: 'https://.../video.mp4',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final url = urlCtrl.text.trim();
              if (url.isEmpty) return;
              Navigator.pop(
                ctx,
                _CinemaStream(
                  id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                  title: titleCtrl.text.trim().isNotEmpty
                      ? titleCtrl.text.trim()
                      : 'Proyección de la Sala',
                  subtitle: 'Agregado por ${widget.appState.currentUser?.globalName ?? 'Host'}',
                  videoUrl: url,
                  posterUrl: EditorialCoverImage.curatedUrlForCategory('cine'),
                ),
              );
            },
            child: const Text('Reproducir'),
          ),
        ],
      ),
    );
    if (added == null) return;
    final lower = added.videoUrl.toLowerCase();
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      if (mounted) await ExternalActions.openUrl(context, added.videoUrl);
      return;
    }
    setState(() {
      _playlist.insert(0, added);
      _activeIndex = 0;
    });
    await _initPlayer(added);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final stream = _playlist[_activeIndex];
    final ctrl = _controller;
    final initialized = ctrl != null && ctrl.value.isInitialized;
    final pos = initialized ? ctrl.value.position : Duration.zero;
    final dur = initialized ? ctrl.value.duration : const Duration(seconds: 1);
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final valMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sala de Cine',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Agregar película o enlace MP4',
            onPressed: _addCustomStreamDialog,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
          ),
        ],
      ),
      bottomNavigationBar: StitchStickyGlassBar(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: StitchColors.subtleBg(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _fmt(pos),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _commentCtrl,
                onSubmitted: (_) => _sendComment(),
                style: const TextStyle(fontSize: 13.5),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Comenta en este minuto...',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
            ),
            const SizedBox(width: 8),
            PressScale(
              onTap: _sendComment,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // 1. Live Status Strip
          Row(
            children: [
              const StitchBadge(label: 'EN VIVO', color: StitchColors.rose, showDot: true),
              const SizedBox(width: 8),
              Text('148 viendo', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              const Spacer(),
              StitchBadge(
                label: 'SINCRONIZADO',
                color: accent,
                icon: Icons.sync_rounded,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 2. REAL WORKING 16:9 VIDEO PLAYER
          StitchCard(
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    color: Colors.black,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (initialized)
                          FittedBox(
                            fit: BoxFit.cover,
                            clipBehavior: Clip.hardEdge,
                            child: SizedBox(
                              width: ctrl.value.size.width,
                              height: ctrl.value.size.height,
                              child: VideoPlayer(ctrl),
                            ),
                          )
                        else
                          EditorialCoverImage(
                            imageUrl: stream.posterUrl,
                            category: 'cine',
                            showScrim: true,
                          ),
                        if (_initializing)
                          const Center(
                            child: CircularProgressIndicator(color: Colors.white),
                          ),
                        if (_videoError != null)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline_rounded,
                                      color: Colors.white70, size: 30),
                                  const SizedBox(height: 8),
                                  Text(
                                    _videoError!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        // Tap video to toggle play/pause
                        if (initialized)
                          GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: _togglePlayPause,
                            child: AnimatedOpacity(
                              opacity: ctrl.value.isPlaying ? 0.0 : 1.0,
                              duration: const Duration(milliseconds: 180),
                              child: Center(
                                child: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: Colors.black.withValues(alpha: 0.65),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 34,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Real Interactive Scrubber & Audio Controls
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          activeTrackColor: accent,
                          thumbColor: accent,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: valMs,
                          max: maxMs,
                          onChanged: initialized
                              ? (v) => ctrl.seekTo(Duration(milliseconds: v.round()))
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _togglePlayPause,
                            style: IconButton.styleFrom(backgroundColor: accent),
                            icon: Icon(
                              (initialized && ctrl.value.isPlaying)
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_fmt(pos)} / ${_fmt(dur)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: _muted ? 'Activar sonido' : 'Silenciar',
                            onPressed: _toggleMute,
                            icon: Icon(
                              _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stream.title,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      Text(
                        stream.subtitle,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Switchable Free Movies in Room Queue
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _playlist.length; i++) ...[
                  StitchFilterPill(
                    label: _playlist[i].title.split('—').first.trim(),
                    icon: Icons.movie_outlined,
                    selected: _activeIndex == i,
                    onTap: () {
                      setState(() => _activeIndex = i);
                      _initPlayer(_playlist[i]);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Live Reactions Strip
          Row(
            children: [
              _ReactPill(
                icon: Icons.movie_filter_rounded,
                color: StitchColors.gold,
                count: _popcorn,
                onTap: () => setState(() => _popcorn++),
              ),
              const SizedBox(width: 8),
              _ReactPill(
                icon: Icons.local_fire_department_rounded,
                color: StitchColors.amber,
                count: _fire,
                onTap: () => setState(() => _fire++),
              ),
              const SizedBox(width: 8),
              _ReactPill(
                icon: Icons.celebration_rounded,
                color: StitchColors.emerald,
                count: _clap,
                onTap: () => setState(() => _clap++),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 5. Timestamped Watch Party Comments
          const Text('Chat sincronizado',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
          const SizedBox(height: 8),
          for (final c in _comments) ...[
            StitchCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CharacterAvatar(characterId: 'kitsune', radius: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              c.timestamp,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(c.author,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 13)),
                            ),
                            StitchBadge(label: c.role, color: c.roleColor),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(c.text, style: const TextStyle(fontSize: 13, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          if (_cinemaEvents.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Cartelera presencial',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            const SizedBox(height: 8),
            for (final ev in _cinemaEvents.take(3)) ...[
              StitchCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    EditorialCoverImage(
                      imageUrl: ev.coverImageUrl,
                      category: 'cine',
                      width: 58,
                      height: 58,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ev.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${ev.venue} · ${ev.timeLabel}',
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _ReactPill extends StatelessWidget {
  const _ReactPill({
    required this.icon,
    required this.color,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: StitchCard(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
