import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'character_avatar.dart';
import 'press_scale.dart';

/// Design tokens derived from Stitch "Luminescent Event Canvas"
/// that also adapt cleanly to the user's Pro molded theme accent.
class StitchColors {
  static const Color canvas = Color(0xFF0F0F11);
  static const Color surface = Color(0xFF18181B);
  static const Color surfaceAlt = Color(0xFF1F1F24);
  static const Color overlay = Color(0xFF27272A);
  static const Color amber = Color(0xFFF97316);
  static const Color amberLight = Color(0xFFFB923C);
  static const Color indigo = Color(0xFF6366F1);
  static const Color indigoSoft = Color(0xFFA5B4FC);
  static const Color gold = Color(0xFFD9A441);
  static const Color emerald = Color(0xFF34D399);
  static const Color rose = Color(0xFFEF4444);
  static const Color textMuted = Color(0xFFA1A1AA);
  static const Color textSubtle = Color(0xFF71717A);

  static Color accent(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static Color cardBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? surface : Colors.white;
  }

  static Color subtleBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? surfaceAlt : const Color(0xFFF1F2F6);
  }

  static Color border(BuildContext context, {double opacity = 0.085}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: opacity)
        : Colors.black.withValues(alpha: opacity);
  }
}

/// Vector Spark Mark adapting to the user's active molded primary accent.
class StitchSparkMark extends StatelessWidget {
  const StitchSparkMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = StitchColors.accent(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        color: accent,
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: size * 0.58,
      ),
    );
  }
}

/// Clean razor-bordered surface card respecting the user's molded card radius.
class StitchCard extends StatelessWidget {
  const StitchCard({
    super.key,
    required this.child,
    this.padding,
    this.radius,
    this.borderColor,
    this.backgroundColor,
    this.glowColor,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? radius;
  final Color? borderColor;
  final Color? backgroundColor;
  final Color? glowColor;
  final Clip clipBehavior;

  double _resolvedRadius(BuildContext context) {
    if (radius != null) return radius!;
    final shape = Theme.of(context).cardTheme.shape;
    if (shape is RoundedRectangleBorder) {
      final br = shape.borderRadius;
      if (br is BorderRadius) return br.topLeft.x;
    }
    return 20.0;
  }

  @override
  Widget build(BuildContext context) {
    final r = _resolvedRadius(context);
    return Container(
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: backgroundColor ?? StitchColors.cardBg(context),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
          color: borderColor ?? StitchColors.border(context),
          width: 1,
        ),
        boxShadow: glowColor != null
            ? [
                BoxShadow(
                  color: glowColor!.withValues(alpha: 0.14),
                  blurRadius: 20,
                  spreadRadius: -4,
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: padding != null ? Padding(padding: padding!, child: child) : child,
      ),
    );
  }
}

/// Primary CTA button adapting automatically to the user's molded palette.
class StitchGlowButton extends StatelessWidget {
  const StitchGlowButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.color,
    this.height = 48,
    this.busy = false,
    this.expand = true,
    this.enableGlow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final Color? color;
  final double height;
  final bool busy;
  final bool expand;
  final bool enableGlow;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? StitchColors.accent(context);
    final enabled = onPressed != null && !busy;
    final button = PressScale(
      onTap: enabled ? onPressed : null,
      scale: 0.985,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: enabled ? resolved : resolved.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          boxShadow: (enabled && enableGlow)
              ? [
                  BoxShadow(
                    color: resolved.withValues(alpha: 0.28),
                    blurRadius: 16,
                    spreadRadius: -3,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
            ] else ...[
              if (icon != null) ...[
                Icon(icon, size: 18, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, size: 18, color: Colors.white),
              ],
            ],
          ],
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Clean filter pill adapting to the user's molded accent.
class StitchFilterPill extends StatelessWidget {
  const StitchFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final accent = StitchColors.accent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8.5),
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (isDark ? const Color(0xFF1E1E23) : const Color(0xFFECEEF3)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? accent : StitchColors.border(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm status badge pill.
class StitchBadge extends StatelessWidget {
  const StitchBadge({
    super.key,
    required this.label,
    this.color = StitchColors.amber,
    this.showDot = false,
    this.icon,
    this.solid = false,
  });

  final String label;
  final Color color;
  final bool showDot;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final bg = solid ? color : color.withValues(alpha: 0.14);
    final fg = solid ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: solid
            ? null
            : Border.all(color: color.withValues(alpha: 0.28), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted stacked Date Square overlay (e.g., NOV / 24).
class StitchDateSquare extends StatelessWidget {
  const StitchDateSquare({
    super.key,
    required this.month,
    required this.day,
    this.compact = false,
  });

  final String month;
  final String day;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = StitchColors.accent(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 10 : 12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: compact ? 38 : 44,
          padding: EdgeInsets.symmetric(vertical: compact ? 4 : 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.64),
            borderRadius: BorderRadius.circular(compact ? 10 : 12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                month.toUpperCase(),
                style: TextStyle(
                  color: accent,
                  fontSize: compact ? 8.5 : 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              Text(
                day,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 14 : 16,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Overlapping circular character portraits + counter.
class StitchFacepile extends StatelessWidget {
  const StitchFacepile({
    super.key,
    required this.count,
    this.label,
    this.avatarRadius = 13,
    this.characters = const ['kitsune', 'samurai', 'mecha'],
  });

  final int count;
  final String? label;
  final double avatarRadius;
  final List<String> characters;

  @override
  Widget build(BuildContext context) {
    final cutout = StitchColors.cardBg(context);
    final step = avatarRadius * 1.45;
    final totalWidth = avatarRadius * 2 + (characters.length - 1) * step;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: totalWidth,
          height: avatarRadius * 2 + 4,
          child: Stack(
            children: [
              for (var i = 0; i < characters.length; i++)
                Positioned(
                  left: i * step,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(1.6),
                    decoration: BoxDecoration(
                      color: cutout,
                      shape: BoxShape.circle,
                    ),
                    child: CharacterAvatar(
                      characterId: characters[i],
                      radius: avatarRadius,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (label != null)
          Flexible(
            child: Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: StitchColors.subtleBg(context),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '+$count',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

/// Frosted glass sticky bottom container.
class StitchStickyGlassBar extends StatelessWidget {
  const StitchStickyGlassBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF141417) : Colors.white)
                .withValues(alpha: 0.88),
            border: Border(
              top: BorderSide(color: StitchColors.border(context, opacity: 0.10)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Stitch 5-slot Frosted Bottom Nav with optional GlobalKeys for Coach Marks.
class StitchBottomNavBar extends StatelessWidget {
  const StitchBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
    required this.onTapCreate,
    this.exploreKey,
    this.ticketsKey,
    this.createKey,
    this.tribesKey,
    this.profileKey,
    this.enableGlow = true,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onTapCreate;
  final GlobalKey? exploreKey;
  final GlobalKey? ticketsKey;
  final GlobalKey? createKey;
  final GlobalKey? tribesKey;
  final GlobalKey? profileKey;
  final bool enableGlow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = StitchColors.accent(context);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF121215) : Colors.white)
                .withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(color: StitchColors.border(context, opacity: 0.10)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 68,
              child: Row(
                children: [
                  _NavSlot(
                    key: exploreKey,
                    icon: Icons.explore_outlined,
                    activeIcon: Icons.explore_rounded,
                    label: 'Explorar',
                    selected: currentIndex == 0,
                    onTap: () => onSelectTab(0),
                  ),
                  _NavSlot(
                    key: ticketsKey,
                    icon: Icons.confirmation_number_outlined,
                    activeIcon: Icons.confirmation_number_rounded,
                    label: 'Tickets',
                    selected: currentIndex == 1,
                    onTap: () => onSelectTab(1),
                  ),
                  Expanded(
                    child: Center(
                      child: PressScale(
                        onTap: onTapCreate,
                        scale: 0.92,
                        child: Container(
                          key: createKey,
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                            boxShadow: enableGlow
                                ? [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.36),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _NavSlot(
                    key: tribesKey,
                    icon: Icons.groups_outlined,
                    activeIcon: Icons.groups_rounded,
                    label: 'Tribus',
                    selected: currentIndex == 2,
                    onTap: () => onSelectTab(2),
                  ),
                  _NavSlot(
                    key: profileKey,
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'Perfil',
                    selected: currentIndex == 3,
                    onTap: () => onSelectTab(3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = selected ? StitchColors.accent(context) : cs.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, size: 22, color: color),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
