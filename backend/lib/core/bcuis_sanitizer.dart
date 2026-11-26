/// Anti-XSS sanitizer & Markdown exporter for Amino's `[B][C][I][U][S]` formatting.
class BcuisSanitizer {
  static final RegExp _htmlTagPattern = RegExp(r'<[^>]*>', multiLine: true);
  static final RegExp _jsProtoPattern = RegExp(
    r'(javascript|vbscript|data\s*:\s*text/html)\s*:',
    caseSensitive: false,
  );
  static final RegExp _bcuisPrefix = RegExp(r'^\[([BCIUS]+)\]\s*(.*)$');
  static final RegExp _imgTag = RegExp(r'^\[IMG=(https?://[^\]]+|/media/[a-zA-Z0-9._-]+)\]$');

  /// Strips raw HTML/script payloads while preserving safe Amino `[BCIUS]` and `[IMG=...]` markers.
  static String sanitize(String raw) {
    var cleaned = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    cleaned = cleaned.replaceAll(_htmlTagPattern, '');
    cleaned = cleaned.replaceAll(_jsProtoPattern, '');
    // Normalize any control characters except tab and newline.
    cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
    return cleaned.trim();
  }

  static String sanitizePlainText(String raw, {int maxLength = 500}) {
    final s = sanitize(raw);
    if (s.length <= maxLength) return s;
    return s.substring(0, maxLength);
  }

  /// Exports a Blog or Wiki (with optional key-value attributes) into clean GitHub-Flavored Markdown `.md`.
  static String exportToMarkdown({
    required String title,
    required String postType,
    required String authorNickname,
    required String communityName,
    required DateTime createdAt,
    required String bodyBcuis,
    Map<String, String>? wikiAttributes,
    List<String>? tags,
    String? wikiStatus,
  }) {
    final buf = StringBuffer();
    buf.writeln('# $title');
    buf.writeln();
    buf.writeln('> **Comunidad:** $communityName  ');
    buf.writeln('> **Autor:** $authorNickname  ');
    buf.writeln('> **Tipo:** ${postType.toUpperCase()}${wikiStatus == 'approved' ? ' ⭐ (Catálogo Dorado)' : ''}  ');
    buf.writeln('> **Fecha:** ${createdAt.toUtc().toIso8601String()}');
    if (tags != null && tags.isNotEmpty) {
      buf.writeln('> **Etiquetas:** ${tags.map((t) => '#$t').join(' ')}');
    }
    buf.writeln();

    if (wikiAttributes != null && wikiAttributes.isNotEmpty) {
      buf.writeln('## Ficha Técnica');
      buf.writeln();
      buf.writeln('| Atributo | Valor |');
      buf.writeln('| :--- | :--- |');
      wikiAttributes.forEach((k, v) {
        buf.writeln('| ${k.replaceAll('|', '\\|')} | ${v.replaceAll('|', '\\|')} |');
      });
      buf.writeln();
    }

    buf.writeln('---');
    buf.writeln();

    for (final rawLine in bodyBcuis.split('\n')) {
      final line = rawLine.trimRight();
      if (line.isEmpty) {
        buf.writeln();
        continue;
      }

      final imgMatch = _imgTag.firstMatch(line.trim());
      if (imgMatch != null) {
        buf.writeln('![Imagen adjunta](${imgMatch.group(1)})');
        buf.writeln();
        continue;
      }

      final match = _bcuisPrefix.firstMatch(line);
      if (match == null) {
        buf.writeln(line);
        continue;
      }

      final flags = match.group(1)!;
      var text = match.group(2)!;
      if (flags.contains('S')) text = '~~$text~~';
      if (flags.contains('I')) text = '*$text*';
      if (flags.contains('B')) text = '**$text**';
      if (flags.contains('U')) text = '<u>$text</u>';
      if (flags.contains('C')) text = '<p align="center">$text</p>';
      buf.writeln(text);
    }

    return buf.toString();
  }
}
