import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Reliable photographic cover surface with verified Unsplash category fallbacks,
/// relative backend `/uploads/...` URL resolution, smooth fade-in, and clean vector fallback.
class EditorialCoverImage extends StatelessWidget {
  const EditorialCoverImage({
    super.key,
    this.imageUrl,
    required this.category,
    this.baseUrl,
    this.width,
    this.height,
    this.aspectRatio,
    this.borderRadius = BorderRadius.zero,
    this.accentColor,
    this.showScrim = false,
    this.fit = BoxFit.cover,
    this.httpHeaders,
  });

  final String? imageUrl;
  final String category;
  final String? baseUrl;
  final double? width;
  final double? height;
  final double? aspectRatio;
  final BorderRadius borderRadius;
  final Color? accentColor;
  final bool showScrim;
  final BoxFit fit;
  final Map<String, String>? httpHeaders;

  static const Map<String, String> _curatedCategoryUrls = {
    'tech':
        'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1200&q=80',
    'cine':
        'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=1100&q=80',
    'anime':
        'https://images.unsplash.com/photo-1542051841857-5f90071e7989?auto=format&fit=crop&w=1200&q=80',
    'manga':
        'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=900&q=80',
    'book':
        'https://images.unsplash.com/photo-1544947950-fa07a98d237f?auto=format&fit=crop&w=900&q=80',
    'novel':
        'https://images.unsplash.com/photo-1512820790803-83ca734da794?auto=format&fit=crop&w=900&q=80',
    'webtoon':
        'https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=900&q=80',
    'evento':
        'https://images.unsplash.com/photo-1511578314322-379afb476865?auto=format&fit=crop&w=1200&q=80',
    'deal':
        'https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=900&q=80',
    'merch':
        'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&w=900&q=80',
    'community':
        'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=1200&q=80',
    'general':
        'https://images.unsplash.com/photo-1517245386807-bb43f82c33c4?auto=format&fit=crop&w=1000&q=80',
  };

  static String curatedUrlForCategory(String category) {
    final key = _normalizeCategory(category);
    return _curatedCategoryUrls[key] ?? _curatedCategoryUrls['general']!;
  }

  static String _normalizeCategory(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.contains('manga') || lower.contains('comic')) return 'manga';
    if (lower.contains('webtoon') || lower.contains('manhwa')) return 'webtoon';
    if (lower.contains('novel')) return 'novel';
    if (lower.contains('book') || lower.contains('libro') || lower.contains('pdf')) {
      return 'book';
    }
    if (lower.contains('tech') || lower.contains('dev') || lower.contains('tec')) {
      return 'tech';
    }
    if (lower.contains('cine') || lower.contains('film')) return 'cine';
    if (lower.contains('anime')) return 'anime';
    if (lower.contains('deal') || lower.contains('cafe') || lower.contains('rebaj')) {
      return 'deal';
    }
    if (lower.contains('merch') || lower.contains('store') || lower.contains('tiend')) {
      return 'merch';
    }
    if (lower.contains('comm') || lower.contains('comun')) return 'community';
    if (lower.contains('event')) return 'evento';
    return _curatedCategoryUrls.containsKey(lower) ? lower : 'general';
  }

  static IconData _iconForCategory(String normalized) {
    return switch (normalized) {
      'tech' => Icons.terminal_rounded,
      'cine' => Icons.local_movies_outlined,
      'anime' => Icons.auto_awesome_outlined,
      'manga' => Icons.menu_book_rounded,
      'book' => Icons.auto_stories_outlined,
      'novel' => Icons.import_contacts_outlined,
      'webtoon' => Icons.view_day_outlined,
      'evento' => Icons.local_activity_outlined,
      'deal' => Icons.local_offer_outlined,
      'merch' => Icons.shopping_bag_outlined,
      'community' => Icons.groups_outlined,
      _ => Icons.photo_library_outlined,
    };
  }

  static Color _colorForCategory(String normalized) {
    return switch (normalized) {
      'tech' => AppTheme.brandIndigoLight,
      'cine' => const Color(0xFFE8799B),
      'anime' => const Color(0xFF9F7AEA),
      'manga' => AppTheme.brandAmber,
      'book' => AppTheme.brandGold,
      'novel' => AppTheme.brandIndigoLight,
      'webtoon' => AppTheme.brandEmerald,
      'evento' => AppTheme.brandAmber,
      'deal' => AppTheme.brandGold,
      'merch' => const Color(0xFF2DD4BF),
      'community' => AppTheme.brandIndigoLight,
      _ => AppTheme.brandAmber,
    };
  }

  String _resolveUrl() {
    final trimmed = imageUrl?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      if (trimmed.startsWith('/') && baseUrl != null && baseUrl!.isNotEmpty) {
        final cleanBase = baseUrl!.endsWith('/')
            ? baseUrl!.substring(0, baseUrl!.length - 1)
            : baseUrl!;
        return '$cleanBase$trimmed';
      }
      final parsed = Uri.tryParse(trimmed);
      if (parsed != null &&
          (parsed.scheme == 'http' || parsed.scheme == 'https') &&
          parsed.host.isNotEmpty) {
        return trimmed;
      }
    }
    return curatedUrlForCategory(category);
  }

  @override
  Widget build(BuildContext context) {
    final normalized = _normalizeCategory(category);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final effectiveAccent = accentColor ?? _colorForCategory(normalized);
    final baseSurface =
        isDark ? const Color(0xFF18181B) : const Color(0xFFE9ECF4);
    final resolvedUrl = _resolveUrl();
    final fallbackUrl = curatedUrlForCategory(normalized);

    Widget fallbackSurface({required bool showIcon}) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: baseSurface,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                effectiveAccent.withValues(alpha: 0.24),
                baseSurface,
              ),
              Color.alphaBlend(
                effectiveAccent.withValues(alpha: 0.06),
                baseSurface,
              ),
            ],
          ),
        ),
        child: showIcon
            ? Center(
                child: Icon(
                  _iconForCategory(normalized),
                  size: 30,
                  color: effectiveAccent.withValues(alpha: 0.65),
                ),
              )
            : null,
      );
    }

    Widget buildNetImage(String url, {required bool allowSecondaryFallback}) {
      return Image.network(
        url,
        fit: fit,
        headers: allowSecondaryFallback ? httpHeaders : null,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || disableAnimations) {
            return child;
          }
          return AnimatedOpacity(
            opacity: frame == null ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: child,
          );
        },
        errorBuilder: (_, _, _) {
          if (allowSecondaryFallback && url != fallbackUrl) {
            return buildNetImage(fallbackUrl, allowSecondaryFallback: false);
          }
          return fallbackSurface(showIcon: true);
        },
      );
    }

    Widget content = Stack(
      fit: StackFit.expand,
      children: [
        fallbackSurface(showIcon: false),
        buildNetImage(resolvedUrl, allowSecondaryFallback: true),
        if (showScrim)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.48, 1.0],
                colors: [
                  Color(0x440F0F11),
                  Color(0x660F0F11),
                  Color(0xE80F0F11),
                ],
              ),
            ),
          ),
      ],
    );

    if (aspectRatio != null) {
      content = AspectRatio(aspectRatio: aspectRatio!, child: content);
    }
    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }
    if (borderRadius != BorderRadius.zero) {
      content = ClipRRect(borderRadius: borderRadius, child: content);
    }
    return content;
  }
}
