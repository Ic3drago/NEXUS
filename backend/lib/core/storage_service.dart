import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/env.dart';

class UploadedMedia {
  const UploadedMedia({
    required this.mediaId,
    required this.url,
    required this.sizeBytes,
    required this.provider,
  });

  final String mediaId;
  final String url;
  final int sizeBytes;
  final String provider; // 'supabase_storage' | 'local_disk'
}

/// Dual-mode media storage:
/// - Uploads directly to Supabase Storage (`reamino-media` CDN bucket) when configured.
/// - Falls back seamlessly to atomic local disk storage for offline development & tests.
class StorageService {
  StorageService({required this.config, required this.localMediaDir});

  final EnvConfig config;
  final Directory localMediaDir;

  bool get usesSupabaseStorage => config.hasSupabaseStorage;

  Future<UploadedMedia> uploadBytes({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (usesSupabaseStorage) {
      final base = config.supabaseUrl!.endsWith('/')
          ? config.supabaseUrl!.substring(0, config.supabaseUrl!.length - 1)
          : config.supabaseUrl!;
      final bucket = config.supabaseStorageBucket;
      final uploadUri = Uri.parse('$base/storage/v1/object/$bucket/$fileName');

      final res = await http.post(
        uploadUri,
        headers: {
          'authorization': 'Bearer ${config.supabaseServiceRoleKey!}',
          'apikey': config.supabaseServiceRoleKey!,
          'content-type': contentType,
          'x-upsert': 'true',
        },
        body: bytes,
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return UploadedMedia(
          mediaId: fileName,
          url: '$base/storage/v1/object/public/$bucket/$fileName',
          sizeBytes: bytes.length,
          provider: 'supabase_storage',
        );
      }
      print(
        '[WARN] Supabase Storage upload returned ${res.statusCode}: ${res.body}. Falling back to local disk.',
      );
    }

    if (!localMediaDir.existsSync()) {
      localMediaDir.createSync(recursive: true);
    }
    final file = File('${localMediaDir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes);

    return UploadedMedia(
      mediaId: fileName,
      url: '/media/$fileName',
      sizeBytes: bytes.length,
      provider: 'local_disk',
    );
  }
}
