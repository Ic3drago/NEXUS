import 'dart:convert';

import 'package:http/http.dart' as http;

class ArchiveMovie {
  const ArchiveMovie({
    required this.identifier,
    required this.title,
    required this.description,
    required this.posterUrl,
  });

  final String identifier;
  final String title;
  final String description;
  final String posterUrl;
}

/// 100% legal, public-domain movie discovery using Internet Archive's open API.
class InternetArchiveService {
  InternetArchiveService._();
  static final InternetArchiveService instance = InternetArchiveService._();

  static const _headers = {
    'Accept': 'application/json',
    'User-Agent': 'NEXUS-Flutter/1.0',
  };

  /// Lists public-domain feature films from Internet Archive.
  Future<List<ArchiveMovie>> fetchPublicDomainMovies({
    String query = '',
    int rows = 20,
  }) async {
    final cleanQ = query.trim();
    final qExpr = cleanQ.isEmpty
        ? 'mediatype:movies+AND+collection:feature_films'
        : 'mediatype:movies+AND+collection:feature_films+AND+title:(${Uri.encodeQueryComponent(cleanQ)})';
    final uri = Uri.parse(
      'https://archive.org/advancedsearch.php'
      '?q=$qExpr'
      '&fl[]=identifier,title,description'
      '&rows=$rows'
      '&output=json',
    );

    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw Exception('Internet Archive respondió HTTP ${res.statusCode}.');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final docs =
        ((decoded['response'] as Map?)?['docs'] as List?) ?? const [];

    return docs.whereType<Map>().map<ArchiveMovie>((raw) {
      final id = (raw['identifier'] as String?)?.trim() ?? '';
      final titleRaw = raw['title'];
      final title = titleRaw is List
          ? (titleRaw.isNotEmpty ? titleRaw.first.toString() : id)
          : (titleRaw?.toString() ?? id);
      final descRaw = raw['description'];
      final description = descRaw is List
          ? descRaw.join(' ')
          : (descRaw?.toString() ?? 'Película de dominio público en Internet Archive.');
      return ArchiveMovie(
        identifier: id,
        title: title.trim().isNotEmpty ? title.trim() : id,
        description: _stripHtml(description),
        posterUrl: 'https://archive.org/services/img/$id',
      );
    }).where((m) => m.identifier.isNotEmpty).toList();
  }

  /// Resolves a playable .mp4 URL for an Internet Archive movie identifier.
  Future<String> resolveMp4Url(String identifier) async {
    final uri = Uri.parse('https://archive.org/metadata/$identifier');
    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw Exception('No se pudo obtener metadata de Internet Archive.');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final files = (decoded['files'] as List?) ?? const [];

    String? bestName;
    for (final f in files) {
      if (f is! Map) continue;
      final name = (f['name'] as String?) ?? '';
      final format = ((f['format'] as String?) ?? '').toLowerCase();
      if (name.toLowerCase().endsWith('.mp4')) {
        // Prefer standard H.264/MPEG4 derivatives (fast mobile streaming)
        if (format.contains('mpeg4') || format.contains('h.264')) {
          bestName = name;
          break;
        }
        bestName ??= name;
      }
    }

    if (bestName == null || bestName.isEmpty) {
      throw Exception(
        'Esta película no tiene un archivo .mp4 compatible en Internet Archive.',
      );
    }

    final encodedName = bestName
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');
    return 'https://archive.org/download/$identifier/$encodedName';
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
