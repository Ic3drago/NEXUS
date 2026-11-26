import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/nexus_audio_engine.dart';
import '../../../core/widgets/editorial_cover_image.dart';
import '../../../state/app_state.dart';
import '../music_player_sheet.dart';

/// Persistent floating glassmorphism mini-player at the bottom of the Music section.
/// Supports tap or swipe-up to smoothly expand into the full-screen player.
class MusicMiniPlayer extends StatelessWidget {
  const MusicMiniPlayer({
    super.key,
    required this.engine,
    required this.appState,
  });

  final NexusAudioEngine engine;
  final AppState appState;

  void _openFullPlayer(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, _, _) =>
            MusicPlayerSheet(engine: engine, appState: appState),
        transitionsBuilder: (_, animation, _, child) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.14),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          );
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final track = engine.currentTrack;
        if (track == null) return const SizedBox.shrink();

        final durMs = engine.duration.inMilliseconds;
        final progress = durMs > 0
            ? (engine.position.inMilliseconds / durMs).clamp(0.0, 1.0)
            : 0.0;
        final tint = engine.dominantColor;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: GestureDetector(
              onTap: () => _openFullPlayer(context),
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -180) {
                  _openFullPlayer(context);
                }
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(const Color(0xFF17181E), tint, 0.28)!,
                          const Color(0xE813141A),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: tint.withValues(alpha: 0.35),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Slim top progress bar
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 2.5,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          color: tint,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                          child: Row(
                            children: [
                              Hero(
                                tag: 'nexus_cover_${track.id}',
                                child: EditorialCoverImage(
                                  imageUrl: track.coverUrl,
                                  category: 'evento',
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.7),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip:
                                    engine.isPlaying ? 'Pausar' : 'Reproducir',
                                onPressed: engine.togglePlayPause,
                                icon: engine.isBuffering
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        engine.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Siguiente',
                                onPressed: engine.next,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  color: Colors.white70,
                                  size: 24,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
