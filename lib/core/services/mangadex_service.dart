import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class MangaDexItem {
  const MangaDexItem({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    this.year,
    this.coverUrl,
    this.tags = const [],
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final int? year;
  final String? coverUrl;
  final List<String> tags;
}

class MangaDexChapter {
  const MangaDexChapter({
    required this.id,
    required this.chapter,
    this.volume,
    this.title,
    required this.language,
    required this.pagesCount,
    this.publishedAt,
  });

  final String id;
  final String chapter;
  final String? volume;
  final String? title;
  final String language;
  final int pagesCount;
  final DateTime? publishedAt;

  String get displayLabel {
    final base = chapter.isNotEmpty ? 'Capítulo $chapter' : 'Capítulo único';
    if (title != null && title!.trim().isNotEmpty) {
      return '$base · ${title!.trim()}';
    }
    return base;
  }
}

/// Real public MangaDex API client (no API key required).
/// Endpoints:
/// - Catalog & Search: GET https://api.mangadex.org/manga
/// - Chapters feed:    GET https://api.mangadex.org/manga/{mangaId}/feed
/// - At-Home pages:    GET https://api.mangadex.org/at-home/server/{chapterId}
class MangaDexService {
  MangaDexService._();
  static final MangaDexService instance = MangaDexService._();

  static const _host = 'api.mangadex.org';
  static const userAgent = 'MyworldReader/1.0.0 (Flutter)';
  static const imageHeaders = <String, String>{
    'User-Agent': userAgent,
  };
  static const _apiHeaders = <String, String>{
    'User-Agent': userAgent,
    'Accept': 'application/json',
  };

  Future<List<MangaDexItem>> fetchCatalog({
    String query = '',
    int limit = 20,
  }) async {
    final queryParams = <String, dynamic>{
      'limit': '$limit',
      'availableTranslatedLanguage[]': const ['es', 'es-la'],
      'includes[]': const ['cover_art'],
      'contentRating[]': const ['safe', 'suggestive'],
      if (query.trim().isNotEmpty)
        'title': query.trim()
      else
        'order[followedCount]': 'desc',
    };
    final uri = Uri.https(_host, '/manga', queryParams);
    final res = await http
        .get(uri, headers: _apiHeaders)
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      debugPrint(
        '[MangaDexService] fetchCatalog error HTTP ${res.statusCode} '
        'for $uri\nBody: ${res.body}',
      );
      throw Exception('Error al consultar MangaDex (HTTP ${res.statusCode}).');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final data = (decoded['data'] as List?) ?? const [];

    return data.whereType<Map>().map<MangaDexItem>((raw) {
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? '';
      final attrs = Map<String, dynamic>.from((map['attributes'] as Map?) ?? const {});
      final rels = (map['relationships'] as List?) ?? const [];

      final titleMap = Map<String, dynamic>.from((attrs['title'] as Map?) ?? const {});
      final descMap =
          Map<String, dynamic>.from((attrs['description'] as Map?) ?? const {});

      final title = _pickLocalized(titleMap, fallback: 'Sin título');
      final description = _pickLocalized(
        descMap,
        fallback: 'Sin sinopsis disponible en español.',
      );

      String? coverUrl;
      for (final rel in rels) {
        if (rel is Map && rel['type'] == 'cover_art') {
          final relAttrs = rel['attributes'] as Map?;
          final fileName = relAttrs?['fileName'] as String?;
          if (fileName != null && fileName.isNotEmpty) {
            coverUrl =
                'https://uploads.mangadex.org/covers/$id/$fileName.256.jpg';
            break;
          }
        }
      }

      final tagsRaw = (attrs['tags'] as List?) ?? const [];
      final tags = <String>[];
      for (final t in tagsRaw.take(4)) {
        if (t is Map) {
          final nameMap =
              Map<String, dynamic>.from(((t['attributes'] as Map?)?['name'] as Map?) ?? const {});
          final label = _pickLocalized(nameMap, fallback: '');
          if (label.isNotEmpty) tags.add(label);
        }
      }

      return MangaDexItem(
        id: id,
        title: title,
        description: description,
        status: (attrs['status'] as String?) ?? 'ongoing',
        year: (attrs['year'] as num?)?.toInt(),
        coverUrl: coverUrl,
        tags: tags,
      );
    }).toList();
  }

  Future<List<MangaDexChapter>> fetchChapters(String mangaId) async {
    final uri = Uri.https(_host, '/manga/$mangaId/feed', {
      'translatedLanguage[]': const ['es', 'es-la'],
      'order[chapter]': 'asc',
      'limit': '50',
    });
    final res = await http
        .get(uri, headers: _apiHeaders)
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      debugPrint(
        '[MangaDexService] fetchChapters error HTTP ${res.statusCode} '
        'for $uri\nBody: ${res.body}',
      );
      throw Exception(
        'No se pudieron cargar los capítulos (HTTP ${res.statusCode}).',
      );
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final data = (decoded['data'] as List?) ?? const [];

    final chapters = <MangaDexChapter>[];
    for (final raw in data) {
      if (raw is! Map) continue;
      final id = (raw['id'] as String?) ?? '';
      final attrs =
          Map<String, dynamic>.from((raw['attributes'] as Map?) ?? const {});
      final pagesCount = (attrs['pages'] as num?)?.toInt() ?? 0;
      final externalUrl = attrs['externalUrl'] as String?;
      // Skip external-only entries with no hosted pages
      if (pagesCount <= 0 && externalUrl != null && externalUrl.isNotEmpty) {
        continue;
      }
      chapters.add(
        MangaDexChapter(
          id: id,
          chapter: (attrs['chapter'] as String?) ?? '',
          volume: attrs['volume'] as String?,
          title: attrs['title'] as String?,
          language: (attrs['translatedLanguage'] as String?) ?? 'es',
          pagesCount: pagesCount,
          publishedAt: DateTime.tryParse((attrs['publishAt'] as String?) ?? ''),
        ),
      );
    }
    return chapters;
  }

  Future<List<String>> fetchChapterPages(String chapterId) async {
    final uri = Uri.https(_host, '/at-home/server/$chapterId');
    final res = await http
        .get(uri, headers: _apiHeaders)
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      debugPrint(
        '[MangaDexService] fetchChapterPages error HTTP ${res.statusCode} '
        'for $uri\nBody: ${res.body}',
      );
      throw Exception(
        'No se pudieron cargar las páginas (HTTP ${res.statusCode}).',
      );
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final baseUrl = (decoded['baseUrl'] as String?) ?? '';
    final chapter = Map<String, dynamic>.from((decoded['chapter'] as Map?) ?? const {});
    final hash = (chapter['hash'] as String?) ?? '';
    final dataSaver = List<String>.from((chapter['dataSaver'] as List?) ?? const []);

    if (baseUrl.isEmpty || hash.isEmpty) {
      throw Exception('Respuesta incompleta del servidor de páginas.');
    }

    if (dataSaver.isNotEmpty) {
      return dataSaver
          .map((file) => '$baseUrl/data-saver/$hash/$file')
          .toList();
    }

    final fullData = List<String>.from((chapter['data'] as List?) ?? const []);
    return fullData.map((file) => '$baseUrl/data/$hash/$file').toList();
  }

  String _pickLocalized(
    Map<String, dynamic> map, {
    required String fallback,
  }) {
    for (final key in const ['es-la', 'es', 'en', 'ja-ro']) {
      final v = map[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    for (final v in map.values) {
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return fallback;
  }
}
