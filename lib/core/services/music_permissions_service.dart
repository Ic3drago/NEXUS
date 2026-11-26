import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'nexus_audio_engine.dart';

/// Handles real Android runtime permissions for local audio scanning & media notifications,
/// with friendly rationale dialogs and direct `openAppSettings()` recovery.
class MusicPermissionsService {
  MusicPermissionsService._();
  static final MusicPermissionsService instance = MusicPermissionsService._();

  static const _audioExtensions = {'.mp3', '.m4a', '.wav', '.ogg', '.flac', '.aac'};

  /// Requests audio storage + notification permissions on Android with a friendly dialog.
  /// Returns `true` if audio access was granted (or if running on non-Android platforms).
  Future<bool> ensureAudioPermissions(BuildContext context) async {
    if (kIsWeb || !Platform.isAndroid) return true;

    final audioStatus = await Permission.audio.status;
    final storageStatus = await Permission.storage.status;
    if (audioStatus.isGranted || storageStatus.isGranted) {
      // Also request notification permission silently if not yet granted
      final notif = await Permission.notification.status;
      if (notif.isDenied) {
        await Permission.notification.request();
      }
      return true;
    }

    if (!context.mounted) return false;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permisos de música y notificaciones'),
        content: const SingleChildScrollView(
          child: Text(
            'NEXUS necesita acceso al audio de tu dispositivo para escanear tus canciones locales y permiso de notificaciones para mostrar los controles de reproducción en la barra superior.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (proceed != true) return false;

    final statuses = await [
      Permission.audio,
      Permission.storage,
      Permission.notification,
    ].request();

    final granted = (statuses[Permission.audio]?.isGranted ?? false) ||
        (statuses[Permission.storage]?.isGranted ?? false);
    if (granted) return true;

    final permanentlyDenied =
        (statuses[Permission.audio]?.isPermanentlyDenied ?? false) ||
            (statuses[Permission.storage]?.isPermanentlyDenied ?? false);

    if (permanentlyDenied && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Permiso desactivado'),
          content: const SingleChildScrollView(
            child: Text(
              'El acceso a los archivos de audio fue denegado permanentemente. Puedes habilitarlo desde los Ajustes del sistema para escanear tu biblioteca local.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                openAppSettings();
              },
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('Abrir Ajustes'),
            ),
          ],
        ),
      );
    }

    return false;
  }

  /// Scans common device music folders safely after permissions are granted.
  Future<List<NexusTrack>> scanDeviceAudioFiles() async {
    if (kIsWeb) return const [];

    final candidateDirs = <Directory>[];
    if (Platform.isAndroid) {
      candidateDirs.addAll([
        Directory('/storage/emulated/0/Music'),
        Directory('/storage/emulated/0/Download'),
        Directory('/storage/emulated/0/Audio'),
        Directory('/storage/emulated/0/Podcasts'),
      ]);
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) candidateDirs.add(ext);
      } catch (_) {}
    } else {
      try {
        final docs = await getApplicationDocumentsDirectory();
        candidateDirs.add(docs);
      } catch (_) {}
    }

    final found = <NexusTrack>[];
    final seenPaths = <String>{};

    for (final dir in candidateDirs) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final path = entity.path;
          if (seenPaths.contains(path)) continue;
          final lower = path.toLowerCase();
          final isAudio = _audioExtensions.any((ext) => lower.endsWith(ext));
          if (!isAudio) continue;
          seenPaths.add(path);

          final fileName = path.split(Platform.pathSeparator).last;
          final cleanTitle = fileName
              .replaceAll(RegExp(r'\.[^.]+$'), '')
              .replaceAll('_', ' ')
              .trim();
          final parentFolder =
              entity.parent.path.split(Platform.pathSeparator).last;

          found.add(
            NexusTrack(
              id: 'dev_${path.hashCode.abs()}',
              title: cleanTitle.isNotEmpty ? cleanTitle : 'Audio local',
              artist: 'Dispositivo',
              album: parentFolder.isNotEmpty ? parentFolder : 'Música local',
              audioSource: path,
              isLocalFile: true,
            ),
          );
          if (found.length >= 150) break;
        }
      } catch (_) {
        // Safely skip protected folders
      }
      if (found.length >= 150) break;
    }

    return found;
  }
}
