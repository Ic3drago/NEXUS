import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/stitch_ui.dart';
import 'supabase_service.dart';

class VoiceSoundEffect {
  const VoiceSoundEffect({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.assetPath,
    required this.icon,
    required this.accent,
  });

  final String id;
  final String label;
  final String subtitle;
  final String assetPath;
  final IconData icon;
  final Color accent;
}

class SoundboardBroadcastEvent {
  const SoundboardBroadcastEvent({
    required this.effect,
    required this.senderName,
    required this.senderId,
    required this.timestamp,
  });

  final VoiceSoundEffect effect;
  final String senderName;
  final String senderId;
  final DateTime timestamp;
}

const List<VoiceSoundEffect> kVoiceSoundEffects = [
  VoiceSoundEffect(
    id: 'aplausos',
    label: 'Aplausos',
    subtitle: 'Ovación en sala',
    assetPath: 'assets/sounds/aplausos.mp3',
    icon: Icons.celebration_rounded,
    accent: StitchColors.amber,
  ),
  VoiceSoundEffect(
    id: 'risas',
    label: 'Risas',
    subtitle: 'Carcajada grupal',
    assetPath: 'assets/sounds/risas.mp3',
    icon: Icons.sentiment_very_satisfied_rounded,
    accent: StitchColors.gold,
  ),
  VoiceSoundEffect(
    id: 'tambores',
    label: 'Tambores',
    subtitle: 'Ba-dum-tss',
    assetPath: 'assets/sounds/tambores.mp3',
    icon: Icons.music_note_rounded,
    accent: StitchColors.amberLight,
  ),
  VoiceSoundEffect(
    id: 'wow',
    label: 'Wow',
    subtitle: 'Asombro épico',
    assetPath: 'assets/sounds/wow.mp3',
    icon: Icons.auto_awesome_rounded,
    accent: StitchColors.indigoSoft,
  ),
  VoiceSoundEffect(
    id: 'grillos',
    label: 'Grillos',
    subtitle: 'Silencio incómodo',
    assetPath: 'assets/sounds/grillos.mp3',
    icon: Icons.nights_stay_rounded,
    accent: StitchColors.emerald,
  ),
  VoiceSoundEffect(
    id: 'campana',
    label: 'Campana',
    subtitle: 'Acierto / Aviso',
    assetPath: 'assets/sounds/campana.mp3',
    icon: Icons.notifications_active_rounded,
    accent: StitchColors.rose,
  ),
];

/// Dedicated soundboard audio engine + Supabase Realtime broadcast channel
/// for Voice Rooms. Uses its own `AudioPlayer` instance so effects never
/// interrupt background music playback.
class VoiceSoundboardService {
  final AudioPlayer _fxPlayer = AudioPlayer();
  RealtimeChannel? _channel;
  bool muted = false;
  double volume = 0.85;

  VoiceSoundEffect? findById(String id) {
    for (final e in kVoiceSoundEffects) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Connects to the room's Supabase Realtime Broadcast channel so every
  /// participant hears triggered sound effects in real time.
  void connect({
    required String roomKey,
    required void Function(SoundboardBroadcastEvent event) onEffectReceived,
  }) {
    disconnect();
    if (!SupabaseService.instance.isReady) return;

    final safeRoom = roomKey
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final channelName =
        'voice_soundboard_${safeRoom.isEmpty ? 'main' : safeRoom}';

    try {
      _channel = SupabaseService.instance.client.channel(
        channelName,
        opts: const RealtimeChannelConfig(self: false),
      );
      _channel!
          .onBroadcast(
            event: 'soundboard_fx',
            callback: (payload) {
              final fxId = (payload['effect_id'] as String?) ?? '';
              final senderName =
                  (payload['sender_name'] as String?) ?? 'Participante';
              final senderId = (payload['sender_id'] as String?) ?? '';
              final effect = findById(fxId);
              if (effect == null) return;

              playEffectLocally(effect);
              onEffectReceived(
                SoundboardBroadcastEvent(
                  effect: effect,
                  senderName: senderName,
                  senderId: senderId,
                  timestamp: DateTime.now(),
                ),
              );
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[VoiceSoundboardService] Realtime connect error: $e');
    }
  }

  /// Plays the local `.mp3` effect on the dedicated FX player.
  /// Returns `true` if played, `false` if the asset is missing or muted.
  Future<bool> playEffectLocally(VoiceSoundEffect effect) async {
    if (muted) return true;
    try {
      await _fxPlayer.stop();
      await _fxPlayer.setAsset(effect.assetPath);
      await _fxPlayer.setVolume(volume.clamp(0.0, 1.0));
      await _fxPlayer.play();
      return true;
    } catch (e) {
      debugPrint(
        '[VoiceSoundboardService] Asset missing or unreadable (${effect.assetPath}): $e',
      );
      return false;
    }
  }

  /// Triggers the effect locally AND broadcasts it to all participants in the room.
  /// Returns `true` if the local `.mp3` played, `false` if the `.mp3` file is missing.
  Future<bool> triggerAndBroadcast({
    required VoiceSoundEffect effect,
    required String senderName,
    required String senderId,
  }) async {
    final played = await playEffectLocally(effect);

    if (_channel != null) {
      try {
        await _channel!.sendBroadcastMessage(
          event: 'soundboard_fx',
          payload: {
            'effect_id': effect.id,
            'sender_name': senderName,
            'sender_id': senderId,
            'ts': DateTime.now().millisecondsSinceEpoch,
          },
        );
      } catch (e) {
        debugPrint('[VoiceSoundboardService] Broadcast error: $e');
      }
    }
    return played;
  }

  void disconnect() {
    if (_channel != null && SupabaseService.instance.isReady) {
      try {
        SupabaseService.instance.client.removeChannel(_channel!);
      } catch (_) {}
    }
    _channel = null;
  }

  Future<void> dispose() async {
    disconnect();
    await _fxPlayer.dispose();
  }
}
