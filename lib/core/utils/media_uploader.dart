import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import '../network/api_client.dart';

class MediaUploader {
  static final ImagePicker _picker = ImagePicker();

  /// Picks an image from the device gallery, uploads it to `/api/v1/media/upload`,
  /// and returns the relative server path (e.g. `/media/med_xxxx.jpg`).
  static Future<String?> pickAndUploadImage(ApiClient api) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      imageQuality: 82,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final name = picked.name;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'jpg';

    final res = await api.post(
      '/api/v1/media/upload',
      body: {
        'base64Data': base64Encode(bytes),
        'extension': ext,
      },
    );
    return res['url'] as String?;
  }

  static String resolveUrl(String? rawUrl, String baseUrl) {
    if (rawUrl == null || rawUrl.isEmpty) return '';
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final cleanBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return '$cleanBase$rawUrl';
  }
}
