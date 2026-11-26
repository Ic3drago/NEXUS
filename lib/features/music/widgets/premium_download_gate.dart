import 'package:material_ui/material_ui.dart';

import '../../../core/services/nexus_audio_engine.dart';
import '../../../core/widgets/stitch_ui.dart';
import '../../../state/app_state.dart';
import '../../billing/premium_checkout_screen.dart';

/// Enforces Premium gating for offline audio downloads with a clean upgrade modal.
class PremiumDownloadGate {
  static Future<void> handleDownload({
    required BuildContext context,
    required AppState appState,
    required NexusAudioEngine engine,
    required NexusTrack track,
  }) async {
    if (!appState.isPremiumActive) {
      await showPremiumUpsellModal(context, appState);
      return;
    }

    if (engine.isTrackDownloaded(track.id)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${track.title}" ya está disponible sin conexión.')),
        );
      }
      return;
    }

    if (engine.isDownloading(track.id)) return;

    try {
      await engine.downloadTrackOffline(track);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${track.title}" descargada en tu biblioteca offline.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo descargar: $e')),
        );
      }
    }
  }

  static Future<void> showPremiumUpsellModal(
    BuildContext context,
    AppState appState,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: StitchColors.gold.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: StitchColors.gold,
                  size: 32,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Descargas sin conexión con NEXUS Premium',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Guarda tus canciones favoritas en almacenamiento privado del dispositivo para escucharlas sin internet y sin interrupciones.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              StitchGlowButton(
                label: 'Mejorar a Premium',
                icon: Icons.bolt_rounded,
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PremiumCheckoutScreen(appState: appState),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Quizás después'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
