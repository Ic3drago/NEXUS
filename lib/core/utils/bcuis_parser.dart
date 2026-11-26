import 'package:material_ui/material_ui.dart';

import '../widgets/editorial_cover_image.dart';

/// Safe Clean-Room Renderer for Amino's `[B][C][I][U][S]` & `[IMG=...]` tags.
/// Zero HTML evaluation, zero XSS risk.
class BcuisBodyView extends StatelessWidget {
  const BcuisBodyView({
    super.key,
    required this.body,
    this.baseUrl = '',
    this.maxLines,
  });

  final String body;
  final String baseUrl;
  final int? maxLines;

  static final RegExp _tagPattern = RegExp(r'^\[([BCIUS]+)\]\s*(.*)$');
  static final RegExp _imgPattern = RegExp(r'^\[IMG=([^\]]+)\]$');

  @override
  Widget build(BuildContext context) {
    final lines = body.split('\n');
    final displayLines = maxLines != null && lines.length > maxLines!
        ? lines.take(maxLines!).toList()
        : lines;

    final baseStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.55) ??
        const TextStyle(fontSize: 15, height: 1.55);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final rawLine in displayLines) _buildLine(context, rawLine, baseStyle),
      ],
    );
  }

  Widget _buildLine(BuildContext context, String rawLine, TextStyle baseStyle) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      return const SizedBox(height: 10);
    }

    final imgMatch = _imgPattern.firstMatch(trimmed);
    if (imgMatch != null) {
      var url = imgMatch.group(1)!.trim();
      if (url.startsWith('/media/') && baseUrl.isNotEmpty) {
        final cleanBase =
            baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
        url = '$cleanBase$url';
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: EditorialCoverImage(
          imageUrl: url,
          baseUrl: baseUrl,
          category: 'community',
          height: 210,
          width: double.infinity,
          borderRadius: BorderRadius.circular(14),
        ),
      );
    }

    final match = _tagPattern.firstMatch(rawLine);
    var flags = '';
    var text = rawLine;
    if (match != null) {
      flags = match.group(1)!;
      text = match.group(2)!;
    }

    final decorations = <TextDecoration>[];
    if (flags.contains('U')) decorations.add(TextDecoration.underline);
    if (flags.contains('S')) decorations.add(TextDecoration.lineThrough);

    final style = baseStyle.copyWith(
      fontWeight: flags.contains('B') ? FontWeight.w800 : FontWeight.normal,
      fontStyle: flags.contains('I') ? FontStyle.italic : FontStyle.normal,
      fontSize: flags.contains('B') && flags.contains('C') ? 17.5 : baseStyle.fontSize,
      decoration: decorations.isEmpty
          ? TextDecoration.none
          : TextDecoration.combine(decorations),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        text,
        textAlign: flags.contains('C') ? TextAlign.center : TextAlign.start,
        style: style,
      ),
    );
  }
}

/// Strips `[BCUIS]` and `[IMG=...]` prefixes for clean feed card previews.
String bcuisToPlainPreview(String body) {
  final lines = body
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('[IMG='))
      .map((l) => l.replaceFirst(RegExp(r'^\[[BCIUS]+\]\s*'), ''))
      .toList();
  return lines.join(' ');
}
