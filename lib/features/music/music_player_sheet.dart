import 'dart:ui';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/nexus_audio_engine.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';
import 'widgets/premium_download_gate.dart';

/// Full-screen dynamic-color music player with:
/// - Animated dark gradient tinted from the cover's dominant color
/// - Hero rounded artwork with horizontal swipe gesture to switch tracks
/// - Interactive seek slider, Shuffle, Repeat, Play/Pause, Next/Previous, Favorite
/// - Bottom buttons for Lyrics (auto-fetched via LRCLIB), Premium Offline Download, and Queue
class MusicPlayerSheet extends StatelessWidget {
  const MusicPlayerSheet({
    super.key,
    required this.engine,
    required this.appState,
  });

  final NexusAudioEngine engine;
  final AppState appState;

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openQueueSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.38,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollCtrl) => ListenableBuilder(
          listenable: engine,
          builder: (ctx, _) {
            final q = engine.queue;
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFF15161C),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Cola de reproducción',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                            ),
                          ),
                        ),
                        Text(
                          '${q.length} pistas',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  Expanded(
                    child: q.isEmpty
                        ? const Center(
                            child: Text(
                              'La cola está vacía.',
                              style: TextStyle(color: Colors.white60),
                            ),
                          )
                        : ReorderableListView.builder(
                            scrollController: scrollCtrl,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: q.length,
                            onReorderItem: engine.reorderQueue,
                            itemBuilder: (_, i) {
                              final item = q[i];
                              final active = i == engine.currentIndex;
                              return ListTile(
                                key: ValueKey('q_${item.id}_$i'),
                                onTap: () => engine.playQueueIndex(i),
                                leading: EditorialCoverImage(
                                  imageUrl: item.coverUrl,
                                  category: 'evento',
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                title: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: active
                                        ? engine.dominantColor
                                        : Colors.white,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  item.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.drag_handle_rounded,
                                  color: Colors.white38,
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openLyricsSheet(BuildContext context, NexusTrack track) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.68,
        minChildSize: 0.42,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollCtrl) => _LyricsSheetBody(
          engine: engine,
          track: track,
          scrollController: scrollCtrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([engine, appState]),
      builder: (context, _) {
        final track = engine.currentTrack;
        if (track == null) {
          return Scaffold(
            backgroundColor: const Color(0xFF0F0F11),
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: const Center(
              child: Text(
                'No hay ninguna pista seleccionada.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          );
        }

        final tint = engine.dominantColor;
        final maxMs = engine.duration.inMilliseconds > 0
            ? engine.duration.inMilliseconds.toDouble()
            : 1.0;
        final posMs =
            engine.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

        final isDownloading = engine.isDownloading(track.id);
        final dlProgress = engine.progressFor(track.id);
        final isDownloaded = engine.isTrackDownloaded(track.id);
        final canDownload =
            track.onlineVideoId != null || track.audioSource.startsWith('http');

        return Scaffold(
          backgroundColor: const Color(0xFF0C0D12),
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: [
                  Color.lerp(const Color(0xFF14151B), tint, 0.48)!,
                  Color.lerp(const Color(0xFF101117), tint, 0.16)!,
                  const Color(0xFF0B0B0F),
                ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final artSize = (constraints.maxWidth - 64).clamp(180.0, 310.0);
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 30,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // 1. Top Header
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Minimizar',
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      isDownloaded
                                          ? 'REPRODUCIENDO OFFLINE'
                                          : 'REPRODUCIENDO',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isDownloaded
                                            ? StitchColors.emerald
                                            : Colors.white.withValues(alpha: 0.6),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    Text(
                                      track.album,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Cola de reproducción',
                                onPressed: () => _openQueueSheet(context),
                                icon: const Icon(
                                  Icons.queue_music_rounded,
                                  color: Colors.white,
                                  size: 23,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // 2. Large Rounded Hero Artwork with Swipe Left/Right to Change Track
                          GestureDetector(
                            onHorizontalDragEnd: (details) {
                              final v = details.primaryVelocity ?? 0;
                              if (v < -250) {
                                engine.next();
                              } else if (v > 250) {
                                engine.previous();
                              }
                            },
                            child: Hero(
                              tag: 'nexus_cover_${track.id}',
                              child: Container(
                                width: artSize,
                                height: artSize,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: [
                                    BoxShadow(
                                      color: tint.withValues(alpha: 0.34),
                                      blurRadius: 36,
                                      offset: const Offset(0, 18),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 24,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: EditorialCoverImage(
                                  imageUrl: track.coverUrl,
                                  category: 'evento',
                                  width: artSize,
                                  height: artSize,
                                  borderRadius: BorderRadius.circular(26),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // 3. Title, Artist & Favorite
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 21,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.72),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Favorito',
                                onPressed: () => engine.toggleFavorite(track.id),
                                icon: Icon(
                                  track.isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: track.isFavorite
                                      ? tint
                                      : Colors.white70,
                                  size: 26,
                                ),
                              ),
                            ],
                          ),
                          if (engine.lastError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              engine.lastError!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),

                          // 4. Interactive Seek Slider
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              activeTrackColor: Colors.white,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: SliderComponentShape.noOverlay,
                            ),
                            child: Slider(
                              value: posMs,
                              max: maxMs,
                              onChanged: (v) => engine.seek(
                                Duration(milliseconds: v.round()),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _fmt(engine.position),
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                ),
                              ),
                              Text(
                                _fmt(engine.duration),
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // 5. Transport Controls
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: 'Aleatorio',
                                onPressed: engine.toggleShuffle,
                                icon: Icon(
                                  Icons.shuffle_rounded,
                                  color: engine.shuffleEnabled
                                      ? tint
                                      : Colors.white54,
                                  size: 22,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Anterior',
                                onPressed: engine.previous,
                                icon: const Icon(
                                  Icons.skip_previous_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                              SizedBox(
                                width: 68,
                                height: 68,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF111217),
                                    shape: const CircleBorder(),
                                    padding: EdgeInsets.zero,
                                  ),
                                  onPressed: engine.togglePlayPause,
                                  child: engine.isBuffering
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : Icon(
                                          engine.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          size: 36,
                                        ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Siguiente',
                                onPressed: engine.next,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Repetir',
                                onPressed: engine.cycleRepeatMode,
                                icon: Icon(
                                  engine.loopMode == LoopMode.one
                                      ? Icons.repeat_one_rounded
                                      : Icons.repeat_rounded,
                                  color: engine.loopMode != LoopMode.off
                                      ? tint
                                      : Colors.white54,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),

                          // 6. Glassmorphism Bottom Action Pills (Lyrics, Download, Queue)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                        ),
                                        onPressed: () =>
                                            _openLyricsSheet(context, track),
                                        icon: const Icon(
                                          Icons.lyrics_outlined,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                        label: const Text(
                                          'Letras',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (canDownload) ...[
                                      Container(
                                        width: 1,
                                        height: 20,
                                        color: Colors.white24,
                                      ),
                                      Expanded(
                                        child: TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                          ),
                                          onPressed: isDownloading
                                              ? null
                                              : () =>
                                                  PremiumDownloadGate.handleDownload(
                                                    context: context,
                                                    appState: appState,
                                                    engine: engine,
                                                    track: track,
                                                  ),
                                          icon: isDownloading
                                              ? SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    value: dlProgress,
                                                    strokeWidth: 2,
                                                    color: StitchColors.gold,
                                                  ),
                                                )
                                              : Icon(
                                                  isDownloaded
                                                      ? Icons
                                                          .download_done_rounded
                                                      : (appState.isPremiumActive
                                                          ? Icons
                                                              .download_rounded
                                                          : Icons
                                                              .workspace_premium_rounded),
                                                  size: 17,
                                                  color: isDownloaded
                                                      ? StitchColors.emerald
                                                      : (appState.isPremiumActive
                                                          ? Colors.white
                                                          : StitchColors.gold),
                                                ),
                                          label: Text(
                                            isDownloading
                                                ? '${((dlProgress ?? 0) * 100).round()}%'
                                                : (isDownloaded
                                                    ? 'Offline'
                                                    : 'Descargar'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isDownloaded
                                                  ? StitchColors.emerald
                                                  : Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    Container(
                                      width: 1,
                                      height: 20,
                                      color: Colors.white24,
                                    ),
                                    Expanded(
                                      child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                        ),
                                        onPressed: () =>
                                            _openQueueSheet(context),
                                        icon: const Icon(
                                          Icons.queue_music_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                        label: const Text(
                                          'Cola',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LyricsSheetBody extends StatefulWidget {
  const _LyricsSheetBody({
    required this.engine,
    required this.track,
    required this.scrollController,
  });

  final NexusAudioEngine engine;
  final NexusTrack track;
  final ScrollController scrollController;

  @override
  State<_LyricsSheetBody> createState() => _LyricsSheetBodyState();
}

class _LyricsSheetBodyState extends State<_LyricsSheetBody> {
  late final TextEditingController _editCtrl;
  bool _fetching = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _editCtrl = TextEditingController(text: widget.track.lyrics ?? '');
    if (_editCtrl.text.trim().isEmpty) {
      _autoFetchLyrics();
    }
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  Future<void> _autoFetchLyrics() async {
    if (_fetching) return;
    setState(() {
      _fetching = true;
      _statusMsg = 'Buscando letra en LRCLIB...';
    });
    try {
      final fetched = await widget.engine.fetchLyricsForTrack(widget.track);
      if (!mounted) return;
      if (fetched != null && fetched.isNotEmpty) {
        _editCtrl.text = fetched;
        setState(() {
          _fetching = false;
          _statusMsg = 'Letra obtenida automáticamente';
        });
      } else {
        setState(() {
          _fetching = false;
          _statusMsg =
              'No se encontró letra automática. Puedes escribirla o pegarla abajo.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _fetching = false;
          _statusMsg = 'Error al consultar LRCLIB.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(
              const Color(0xFF15161C),
              widget.engine.dominantColor,
              0.35,
            )!,
            const Color(0xFF0E0F14),
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Letras',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        Text(
                          widget.track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Buscar letra en LRCLIB',
                    onPressed: _fetching ? null : _autoFetchLyrics,
                    icon: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await widget.engine.updateLyrics(
                        widget.track.id,
                        _editCtrl.text.trim(),
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
            if (_fetching)
              LinearProgressIndicator(
                minHeight: 2,
                color: widget.engine.dominantColor,
                backgroundColor: Colors.white12,
              )
            else
              const Divider(height: 1, color: Colors.white12),
            if (_statusMsg != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _statusMsg!,
                    style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: widget.scrollController,
                padding: const EdgeInsets.all(20),
                child: TextField(
                  controller: _editCtrl,
                  maxLines: null,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    height: 1.65,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: const InputDecoration(
                    hintText:
                        'Pega o escribe aquí la letra de esta canción para leerla mientras suena...',
                    hintStyle: TextStyle(color: Colors.white38),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
