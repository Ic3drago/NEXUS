import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/external_actions.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/music_equalizer.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';
import 'voice_room_screen.dart';

class MusicTrackItem {
  const MusicTrackItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    this.audioStreamUrl,
    this.spotifyUrl,
    this.addedBy = 'DJ Sala',
    this.votes = 1,
  });

  final String id;
  final String title;
  final String artist;
  final String coverUrl;
  final String? audioStreamUrl;
  final String? spotifyUrl;
  final String addedBy;
  final int votes;

  bool get isSpotify => spotifyUrl != null && spotifyUrl!.isNotEmpty;

  MusicTrackItem copyWith({int? votes}) => MusicTrackItem(
        id: id,
        title: title,
        artist: artist,
        coverUrl: coverUrl,
        audioStreamUrl: audioStreamUrl,
        spotifyUrl: spotifyUrl,
        addedBy: addedBy,
        votes: votes ?? this.votes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'coverUrl': coverUrl,
        'audioStreamUrl': audioStreamUrl,
        'spotifyUrl': spotifyUrl,
        'addedBy': addedBy,
        'votes': votes,
      };

  factory MusicTrackItem.fromJson(Map<String, dynamic> j) => MusicTrackItem(
        id: j['id'] as String,
        title: j['title'] as String,
        artist: (j['artist'] as String?) ?? 'Artista',
        coverUrl: (j['coverUrl'] as String?) ?? '',
        audioStreamUrl: j['audioStreamUrl'] as String?,
        spotifyUrl: j['spotifyUrl'] as String?,
        addedBy: (j['addedBy'] as String?) ?? 'Miembro',
        votes: (j['votes'] as num?)?.toInt() ?? 1,
      );
}

const Color _kSpotifyGreen = Color(0xFF1DB954);

const List<MusicTrackItem> _kStarterTracks = [
  MusicTrackItem(
    id: 'trk_lofi_night',
    title: 'Midnight Lo-Fi — Tokio Rain',
    artist: 'Re:Amino Live Radio · Stream Directo',
    coverUrl:
        'https://images.unsplash.com/photo-1511379938547-c1f69419868d?auto=format&fit=crop&w=900&q=80',
    audioStreamUrl:
        'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3',
    spotifyUrl: 'https://open.spotify.com/playlist/37i9dQZF1DWWQRwui0ExPn',
    votes: 14,
  ),
  MusicTrackItem(
    id: 'trk_anime_synth',
    title: 'Neon Synthwave — Cyber Salon',
    artist: 'Open Beats Collective · Stream Directo',
    coverUrl:
        'https://images.unsplash.com/photo-1470229722913-7c0e2dbbafd3?auto=format&fit=crop&w=900&q=80',
    audioStreamUrl:
        'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3',
    spotifyUrl: 'https://open.spotify.com/playlist/37i9dQZF1DXdLEN7aqioXM',
    votes: 11,
  ),
  MusicTrackItem(
    id: 'trk_focus_piano',
    title: 'Acoustic Focus — Coffee Session',
    artist: 'Sala Estudio · Stream Directo',
    coverUrl:
        'https://images.unsplash.com/photo-1511578314322-379afb476865?auto=format&fit=crop&w=900&q=80',
    audioStreamUrl:
        'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3',
    spotifyUrl: 'https://open.spotify.com/playlist/37i9dQZF1DX8NTLI2TtZa6',
    votes: 8,
  ),
];

/// Sala de Música Comunitaria con Reproductor Real (audioplayers) + Conexión Spotify (oEmbed + Deep Link)
class MusicRoomScreen extends StatefulWidget {
  const MusicRoomScreen({
    super.key,
    required this.appState,
    this.roomName = 'Sala de Música & Spotify',
  });

  final AppState appState;
  final String roomName;

  @override
  State<MusicRoomScreen> createState() => _MusicRoomScreenState();
}

class _MusicRoomScreenState extends State<MusicRoomScreen> {
  static const _queueKey = 'reamino_music_room_queue_v1';
  static const _spotifyProfileKey = 'reamino_spotify_profile_v1';

  final AudioPlayer _player = AudioPlayer();
  List<MusicTrackItem> _queue = List.of(_kStarterTracks);
  int _currentIndex = 0;

  bool _isPlaying = false;
  bool _loadingTrack = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 0.85;
  String? _linkedSpotifyHandle;

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _completeSub;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _isPlaying = s == PlayerState.playing);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _completeSub = _player.onPlayerComplete.listen((_) {
      _nextTrack();
    });
    _loadSaved();
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _completeSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final handle = prefs.getString(_spotifyProfileKey);
    final raw = prefs.getString(_queueKey);
    if (!mounted) return;
    setState(() {
      _linkedSpotifyHandle = handle;
      if (raw != null && raw.isNotEmpty) {
        try {
          final list = (jsonDecode(raw) as List)
              .map((e) => MusicTrackItem.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          if (list.isNotEmpty) _queue = list;
        } catch (_) {}
      }
    });
  }

  Future<void> _persistQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(_queue.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _playIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    final track = _queue[index];
    setState(() {
      _currentIndex = index;
      _loadingTrack = true;
      _position = Duration.zero;
    });

    final streamUrl = track.audioStreamUrl ??
        _kStarterTracks[index % _kStarterTracks.length].audioStreamUrl!;
    try {
      await _player.stop();
      await _player.setVolume(_volume);
      await _player.play(UrlSource(streamUrl));
      if (mounted) setState(() => _loadingTrack = false);
    } catch (_) {
      if (mounted) {
        setState(() => _loadingTrack = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cargar el audio directo. Puedes abrirlo en Spotify.'),
          ),
        );
      }
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _player.pause();
    } else if (_duration == Duration.zero) {
      await _playIndex(_currentIndex);
    } else {
      await _player.resume();
    }
  }

  void _nextTrack() => _playIndex((_currentIndex + 1) % _queue.length);
  void _prevTrack() =>
      _playIndex((_currentIndex - 1 + _queue.length) % _queue.length);

  /// Connects ANY Spotify Track/Album/Playlist via Spotify's official public oEmbed endpoint!
  Future<void> _openAddSpotifyOrAudioDialog() async {
    final urlCtrl = TextEditingController();
    final customTitleCtrl = TextEditingController();
    var fetching = false;

    final added = await showModalBottomSheet<MusicTrackItem>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.library_music_rounded, color: _kSpotifyGreen, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Agregar de Spotify o Audio',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pega cualquier enlace de canción, álbum o playlist de Spotify (open.spotify.com) o un enlace .mp3 directo para sumarlo a la sala.',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Enlace de Spotify o URL .mp3',
                    hintText: 'https://open.spotify.com/track/...',
                    prefixIcon: Icon(Icons.link_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: customTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título (Opcional — Spotify lo detecta automático)',
                  ),
                ),
                const SizedBox(height: 16),
                StitchGlowButton(
                  label: fetching ? 'Consultando Spotify...' : 'Agregar a la Sala',
                  icon: Icons.add_rounded,
                  color: _kSpotifyGreen,
                  busy: fetching,
                  onPressed: () async {
                    final rawUrl = urlCtrl.text.trim();
                    if (rawUrl.isEmpty) return;
                    setModal(() => fetching = true);

                    String title = customTitleCtrl.text.trim();
                    String artist = widget.appState.currentUser?.globalName ?? 'Spotify';
                    String cover =
                        EditorialCoverImage.curatedUrlForCategory('evento');
                    String? spotifyUrl;
                    String? audioUrl;

                    if (rawUrl.contains('spotify.com')) {
                      spotifyUrl = rawUrl;
                      // Real Spotify oEmbed metadata resolution (title + cover art)
                      try {
                        final oembed = await http
                            .get(Uri.parse(
                                'https://open.spotify.com/oembed?url=${Uri.encodeComponent(rawUrl)}'))
                            .timeout(const Duration(seconds: 6));
                        if (oembed.statusCode == 200) {
                          final data = jsonDecode(oembed.body) as Map<String, dynamic>;
                          if (title.isEmpty && data['title'] is String) {
                            title = data['title'] as String;
                          }
                          if (data['thumbnail_url'] is String) {
                            cover = data['thumbnail_url'] as String;
                          }
                          artist = 'Spotify · ${data['provider_name'] ?? 'Track'}';
                        }
                      } catch (_) {}
                      if (title.isEmpty) title = 'Pista enlazada de Spotify';
                    } else {
                      audioUrl = rawUrl;
                      if (title.isEmpty) title = 'Stream de Audio Directo';
                    }

                    final item = MusicTrackItem(
                      id: 'trk_${DateTime.now().millisecondsSinceEpoch}',
                      title: title,
                      artist: artist,
                      coverUrl: cover,
                      audioStreamUrl: audioUrl,
                      spotifyUrl: spotifyUrl,
                      addedBy: widget.appState.currentUser?.globalName ?? 'Tú',
                    );
                    if (ctx.mounted) Navigator.pop(ctx, item);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (added == null) return;
    setState(() => _queue.insert(0, added));
    await _persistQueue();
    await _playIndex(0);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${added.title}" agregada a la sala.')),
      );
    }
  }

  Future<void> _connectSpotifyProfile() async {
    final ctrl = TextEditingController(text: _linkedSpotifyHandle ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conectar Spotify'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vincula tu usuario o enlace de perfil de Spotify para abrir playlists directamente en tu app de Spotify.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Usuario o URL de perfil Spotify',
                hintText: 'Ej: @mi_spotify',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kSpotifyGreen),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Conectar'),
          ),
        ],
      ),
    );
    if (saved == null || saved.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_spotifyProfileKey, saved);
    if (mounted) {
      setState(() => _linkedSpotifyHandle = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Spotify conectado como $saved.')),
      );
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final current = _queue[_currentIndex];
    final maxMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final valMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const StitchSparkMark(size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.roomName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Soundboard',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => SoundboardSheet(
                onTriggerEffect: (fx) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('FX en sala: $fx')),
                ),
              ),
            ),
            icon: const Icon(Icons.graphic_eq_rounded, size: 21),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Agregar',
              icon: Icons.add_rounded,
              color: _kSpotifyGreen,
              expand: false,
              height: 36,
              onPressed: _openAddSpotifyOrAudioDialog,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
        children: [
          // 1. Spotify Connection Banner
          PressScale(
            onTap: _connectSpotifyProfile,
            child: StitchCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              borderColor: _kSpotifyGreen.withValues(alpha: 0.4),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _kSpotifyGreen.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.music_note_rounded,
                        color: _kSpotifyGreen, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _linkedSpotifyHandle != null
                              ? 'Spotify conectado · $_linkedSpotifyHandle'
                              : 'Conectar Spotify a la Sala',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        Text(
                          'Importa pistas y playlists de Spotify con 1 enlace',
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  StitchBadge(
                    label: _linkedSpotifyHandle != null ? 'Activo' : 'Vincular',
                    color: _kSpotifyGreen,
                    showDot: _linkedSpotifyHandle != null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Active Now-Playing Deck (Real AudioPlayer Controls!)
          StitchCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    EditorialCoverImage(
                      imageUrl: current.coverUrl,
                      category: 'evento',
                      width: 84,
                      height: 84,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AnimatedEqualizer(
                                color: _isPlaying ? _kSpotifyGreen : accent,
                                isPlaying: _isPlaying,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isPlaying ? 'REPRODUCIENDO EN SALA' : 'EN PAUSA',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: _isPlaying ? _kSpotifyGreen : cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            current.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            current.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Live Audio Seek Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: _kSpotifyGreen,
                    thumbColor: Colors.white,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Slider(
                    value: valMs,
                    max: maxMs,
                    onChanged: _duration.inMilliseconds > 0
                        ? (v) => _player.seek(Duration(milliseconds: v.round()))
                        : null,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmt(_position),
                        style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                    Text(_fmt(_duration),
                        style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 12),

                // Transport Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _prevTrack,
                      icon: const Icon(Icons.skip_previous_rounded, size: 30),
                    ),
                    const SizedBox(width: 14),
                    PressScale(
                      onTap: _loadingTrack ? null : _togglePlayPause,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _kSpotifyGreen,
                          boxShadow: [
                            BoxShadow(
                              color: _kSpotifyGreen.withValues(alpha: 0.35),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: _loadingTrack
                            ? const Padding(
                                padding: EdgeInsets.all(18),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    IconButton(
                      onPressed: _nextTrack,
                      icon: const Icon(Icons.skip_next_rounded, size: 30),
                    ),
                  ],
                ),
                if (current.isSpotify) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => ExternalActions.openUrl(
                        context,
                        current.spotifyUrl!,
                        copiedLabel: 'Enlace de Spotify copiado.',
                      ),
                      icon: const Icon(Icons.open_in_new_rounded,
                          size: 16, color: _kSpotifyGreen),
                      label: const Text('Abrir pista completa en Spotify'),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.volume_down_rounded, size: 18, color: cs.onSurfaceVariant),
                    Expanded(
                      child: Slider(
                        value: _volume,
                        activeColor: accent,
                        onChanged: (v) {
                          setState(() => _volume = v);
                          _player.setVolume(v);
                        },
                      ),
                    ),
                    Icon(Icons.volume_up_rounded, size: 18, color: cs.onSurfaceVariant),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 3. Shared Room Queue
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Cola de la Sala',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '${_queue.length} pistas',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _queue.length; i++) ...[
            PressScale(
              onTap: () => _playIndex(i),
              child: StitchCard(
                padding: const EdgeInsets.all(10),
                borderColor: i == _currentIndex
                    ? _kSpotifyGreen.withValues(alpha: 0.5)
                    : null,
                child: Row(
                  children: [
                    EditorialCoverImage(
                      imageUrl: _queue[i].coverUrl,
                      category: 'evento',
                      width: 52,
                      height: 52,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _queue[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: i == _currentIndex ? _kSpotifyGreen : cs.onSurface,
                            ),
                          ),
                          Text(
                            '${_queue[i].artist} · por ${_queue[i].addedBy}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Votar pista',
                      onPressed: () {
                        setState(() {
                          _queue[i] = _queue[i].copyWith(votes: _queue[i].votes + 1);
                        });
                        _persistQueue();
                      },
                      icon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.thumb_up_alt_outlined,
                              size: 15, color: cs.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text('${_queue[i].votes}',
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
