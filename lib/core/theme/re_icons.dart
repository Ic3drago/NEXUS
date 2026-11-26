import 'package:material_ui/material_ui.dart';

/// Unified vector icon vocabulary for Nexus.
/// Replaces raw Unicode emojis across communities, frames, badges, chats, and posts
/// with a single consistent rounded Material icon stroke system.
class ReIcons {
  static const List<({String id, String label, IconData icon})> communityIcons =
      [
        (id: 'torii', label: 'Anime', icon: Icons.auto_stories_rounded),
        (id: 'palette', label: 'Arte', icon: Icons.palette_outlined),
        (id: 'castle', label: 'Rol', icon: Icons.shield_outlined),
        (id: 'rocket', label: 'Ciencia', icon: Icons.rocket_launch_outlined),
        (id: 'gamepad', label: 'Juegos', icon: Icons.sports_esports_outlined),
        (id: 'music', label: 'Música', icon: Icons.headphones_outlined),
        (id: 'code', label: 'Tech', icon: Icons.terminal_rounded),
        (id: 'spark', label: 'General', icon: Icons.hub_outlined),
      ];

  /// Maps either a semantic icon key OR a legacy emoji from the database to a clean vector icon.
  static IconData communityIconFor(String? rawKey, {String? category}) {
    final key = (rawKey ?? '').trim();
    switch (key) {
      case 'torii':
      case '⛩️':
      case '📚':
        return Icons.auto_stories_rounded;
      case 'palette':
      case '🎨':
        return Icons.palette_outlined;
      case 'castle':
      case '🐉':
        return Icons.shield_outlined;
      case 'rocket':
      case '🚀':
        return Icons.rocket_launch_outlined;
      case 'gamepad':
      case '🎮':
        return Icons.sports_esports_outlined;
      case 'music':
      case '🎧':
        return Icons.headphones_outlined;
      case 'code':
      case '💻':
        return Icons.terminal_rounded;
      case 'cinema':
      case 'cine':
        return Icons.local_movies_outlined;
      case 'coffee':
      case 'cafe':
        return Icons.local_cafe_outlined;
      case 'evento':
        return Icons.festival_outlined;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'spark':
      case '✨':
        return Icons.hub_outlined;
    }

    final cat = (category ?? '').toLowerCase();
    if (cat.contains('anime') || cat.contains('manga')) {
      return Icons.auto_stories_rounded;
    }
    if (cat.contains('arte') || cat.contains('diseño')) {
      return Icons.palette_outlined;
    }
    if (cat.contains('cine')) {
      return Icons.local_movies_outlined;
    }
    if (cat.contains('caf')) {
      return Icons.local_cafe_outlined;
    }
    if (cat.contains('event')) {
      return Icons.festival_outlined;
    }
    if (cat.contains('rol')) return Icons.shield_outlined;
    if (cat.contains('juego')) return Icons.sports_esports_outlined;
    if (cat.contains('tec')) return Icons.terminal_rounded;
    return Icons.hub_outlined;
  }

  /// Maps equipped cosmetic frame IDs to a clean vector emblem (no floating emojis).
  static IconData? frameIconFor(String? frameId) {
    return switch (frameId) {
      'frame_gold' => Icons.workspace_premium_rounded,
      'frame_neon' => Icons.bolt_rounded,
      'frame_sakura' => Icons.local_florist_rounded,
      _ => null,
    };
  }

  static final RegExp _keycapEmojiRegex = RegExp(
    r'[0-9#*]\u{FE0F}?\u{20E3}',
    unicode: true,
  );

  static final RegExp _emojiAndChromeRegex = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2300}-\u{23FF}\u{24C2}\u{25AA}-\u{25FF}\u{2600}-\u{27BF}\u{2934}-\u{2935}\u{2B00}-\u{2BFF}\u{3030}\u{303D}\u{3297}\u{3299}\u{FE00}-\u{FE0F}\u{200C}-\u{200D}\u{20D0}-\u{20FF}\u{E0020}-\u{E007F}\u{00A9}\u{00AE}\u{203C}\u{2049}\u{2122}\u{2139}\u{2194}-\u{21AA}]',
    unicode: true,
  );

  /// Strips leading/decorative emojis and symbol chrome from user/backend strings so UI stays crisp and typographic.
  static String cleanLabel(String raw, {String fallback = ''}) {
    final cleaned = raw
        .replaceAll(_keycapEmojiRegex, '')
        .replaceAll(_emojiAndChromeRegex, '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }
}

/// Clean vector squircle emblem for a community (replaces noisy emoji squares).
class CommunityMark extends StatelessWidget {
  const CommunityMark({
    super.key,
    required this.iconKey,
    this.category,
    required this.color,
    this.size = 42,
  });

  final String? iconKey;
  final String? category;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: color.withValues(alpha: 0.28), width: 1),
      ),
      child: Icon(
        ReIcons.communityIconFor(iconKey, category: category),
        color: color,
        size: size * 0.52,
      ),
    );
  }
}
