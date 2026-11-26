import 'package:material_ui/material_ui.dart';

import '../widgets/character_avatar.dart';
import 're_icons.dart';

Color parseHexColor(String? hex, {Color fallback = const Color(0xFF5B5BD6)}) {
  if (hex == null || hex.trim().isEmpty) return fallback;
  var clean = hex.trim().replaceAll('#', '');
  if (clean.length == 6) clean = 'FF$clean';
  if (clean.length != 8) return fallback;
  final value = int.tryParse(clean, radix: 16);
  return value != null ? Color(value) : fallback;
}

/// Balances community colors so accents feel vivid and refined without harsh neon glare,
/// while guaranteeing WCAG AA (>= 4.5:1) contrast on light surfaces.
Color calmAccent(Color color, {required Brightness brightness}) {
  final hsl = HSLColor.fromColor(color);
  final sat = (hsl.saturation * 0.86).clamp(0.38, 0.80);
  if (brightness == Brightness.dark) {
    final light = hsl.lightness.clamp(0.58, 0.72);
    return hsl.withSaturation(sat).withLightness(light).toColor();
  }
  final initialLight = hsl.lightness.clamp(0.34, 0.52);
  final base = hsl.withSaturation(sat).withLightness(initialLight);
  var resolved = base.toColor();
  const maxLuminance = 0.135;
  if (resolved.computeLuminance() > maxLuminance) {
    var lo = 0.14;
    var hi = initialLight;
    for (var i = 0; i < 12; i++) {
      final mid = (lo + hi) * 0.5;
      final test = base.withLightness(mid).toColor();
      if (test.computeLuminance() > maxLuminance) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    resolved = base.withLightness(lo).toColor();
  }
  return resolved;
}

class AppTheme {
  static const Color brandAmber = Color(0xFFF97316);
  static const Color brandAmberSoft = Color(0xFFFFB690);
  static const Color brandIndigo = Color(0xFF6366F1);
  static const Color brandIndigoLight = Color(0xFF818CF8);
  static const Color brandGold = Color(0xFFD9A441);
  static const Color brandGoldDarkText = Color(0xFF8A6212);
  static const Color brandEmerald = Color(0xFF34D399);

  /// Readable gold foreground color for text/icons on dark vs light surfaces.
  static Color goldFor(Brightness brightness) =>
      brightness == Brightness.dark ? brandGold : brandGoldDarkText;

  static const Color darkCanvas = Color(0xFF0F0F11);
  static const Color darkSurface = Color(0xFF18181B);
  static const Color darkSurfaceElevated = Color(0xFF222227);
  static const Color darkSurfaceOverlay = Color(0xFF27272A);

  static const Color lightCanvas = Color(0xFFF6F6F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFEEEEF2);

  static const double gutter = 16.0;
  static const double cardRadius = 22.0;
  static const double heroRadius = 24.0;

  static ThemeData buildTheme({
    required Brightness brightness,
    Color seedColor = const Color(0xFFF97316),
    Color? secondaryAccent,
    double? cardRadiusOverride,
  }) {
    final isDark = brightness == Brightness.dark;
    final resolvedCardRadius = cardRadiusOverride ?? cardRadius;
    final primaryAccent = seedColor == brandAmber
        ? brandAmber
        : calmAccent(seedColor, brightness: brightness);
    final resolvedSecondary = secondaryAccent != null
        ? calmAccent(secondaryAccent, brightness: brightness)
        : (isDark ? brandIndigoLight : brandIndigo);
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primaryAccent,
      brightness: brightness,
      secondary: resolvedSecondary,
    );

    final canvas = isDark ? darkCanvas : lightCanvas;
    final surface = isDark ? darkSurface : lightSurface;
    final subtleBorder = isDark
        ? Colors.white.withValues(alpha: 0.085)
        : Colors.black.withValues(alpha: 0.075);

    final colorScheme = baseScheme.copyWith(
      primary: primaryAccent,
      onPrimary: Colors.white,
      secondary: resolvedSecondary,
      tertiary: brandGold,
      surface: surface,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: surface,
      surfaceContainer:
          isDark ? const Color(0xFF1C1C20) : const Color(0xFFF1F2F6),
      surfaceContainerHigh: isDark ? darkSurfaceElevated : lightSurfaceMuted,
      surfaceContainerHighest:
          isDark ? darkSurfaceOverlay : const Color(0xFFE5E7EE),
      onSurface: isDark ? const Color(0xFFF4F4F5) : const Color(0xFF111318),
      onSurfaceVariant:
          isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B),
      outlineVariant: subtleBorder,
    );

    final baseText = ThemeData(brightness: brightness).textTheme;
    final editorialText = baseText.copyWith(
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.15,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        height: 1.2,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: baseText.bodyMedium?.copyWith(height: 1.45),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      textTheme: editorialText,
      dividerTheme: DividerThemeData(
        color: subtleBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(resolvedCardRadius),
          side: BorderSide(color: subtleBorder, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: canvas,
        foregroundColor:
            isDark ? const Color(0xFFF3F4F6) : const Color(0xFF111318),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: isDark ? const Color(0xFFF3F4F6) : const Color(0xFF111318),
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.25,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 68,
        backgroundColor: surface,
        indicatorColor: primaryAccent.withValues(alpha: 0.16),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: subtleBorder, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: subtleBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1C1C20) : lightSurfaceMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: subtleBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: subtleBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryAccent.withValues(alpha: 0.7), width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? const Color(0xFF1F1F24) : lightSurfaceMuted,
        selectedColor: primaryAccent,
        side: BorderSide(color: subtleBorder),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: primaryAccent,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: subtleBorder),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primaryAccent
              : (isDark ? const Color(0xFF2E2E34) : const Color(0xFFD4D4D8)),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}

class AvatarBadge extends StatelessWidget {
  const AvatarBadge({
    super.key,
    required this.name,
    required this.hexColor,
    this.radius = 20,
    this.level,
    this.frameId,
    this.characterId,
    this.isPremium = false,
  });

  final String name;
  final String hexColor;
  final double radius;
  final int? level;
  final String? frameId;
  final String? characterId;
  final bool isPremium;

  List<Color>? _frameRingColors(String? id) {
    return switch (id) {
      'frame_neon' => const [Color(0xFF2DD4BF), Color(0xFF818CF8)],
      'frame_gold' => const [Color(0xFFD9A441), Color(0xFFF3CF7A)],
      'frame_sakura' => const [Color(0xFFE8799B), Color(0xFFF4B6C9)],
      _ => isPremium ? const [Color(0xFFD9A441), Color(0xFF818CF8)] : null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bg = parseHexColor(hexColor);
    final ringColors = _frameRingColors(frameId);
    final frameIcon = ReIcons.frameIconFor(frameId) ??
        (isPremium ? Icons.diamond_outlined : null);

    // Deterministic character preset if characterId is omitted so every member looks expressive
    final resolvedChar = (characterId != null && characterId!.isNotEmpty)
        ? characterId!
        : kCharacterPresets[name.hashCode.abs() % kCharacterPresets.length].id;

    Widget avatar = CharacterAvatar(
      characterId: resolvedChar,
      radius: radius,
      tintColor: bg,
    );

    if (ringColors != null) {
      avatar = Container(
        padding: EdgeInsets.all(radius >= 24 ? 2.4 : 1.8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: ringColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).scaffoldBackgroundColor,
          ),
          child: avatar,
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (frameIcon != null && radius >= 20)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: ringColors?.first ?? bg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  width: 1.5,
                ),
              ),
              child: Icon(frameIcon, size: radius * 0.42, color: const Color(0xFF111318)),
            ),
          ),
        if (level != null)
          Positioned(
            right: -4,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF151821),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (ringColors?.first ?? bg).withValues(alpha: 0.7),
                  width: 1,
                ),
              ),
              child: Text(
                'N$level',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Visual styling helper for equipped Store Chat Bubbles (restrained contrast, zero neon glare).
({Color bg, Color border, Color text})? resolveChatBubbleStyle(String? bubbleId) {
  return switch (bubbleId) {
    'bubble_cyber' => (
        bg: const Color(0xFF131B26),
        border: const Color(0xFF2DD4BF),
        text: const Color(0xFFE6FFFA),
      ),
    'bubble_gold' => (
        bg: const Color(0xFF272011),
        border: const Color(0xFFD9A441),
        text: const Color(0xFFFFF7E0),
      ),
    'bubble_sakura' => (
        bg: const Color(0xFF2A1620),
        border: const Color(0xFFE8799B),
        text: const Color(0xFFFFEBF2),
      ),
    _ => null,
  };
}
