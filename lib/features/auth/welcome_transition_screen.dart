import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/character_avatar.dart';
import '../../models/models.dart';

/// Purposeful, brief post-login entrance animation (~1.3s).
/// Follows exponential ease-out motion choreography and honors reduced-motion preferences.
class WelcomeTransitionScreen extends StatefulWidget {
  const WelcomeTransitionScreen({
    super.key,
    required this.user,
    required this.onComplete,
  });

  final GlobalUser user;
  final VoidCallback onComplete;

  @override
  State<WelcomeTransitionScreen> createState() =>
      _WelcomeTransitionScreenState();
}

class _WelcomeTransitionScreenState extends State<WelcomeTransitionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _avatarScale;
  late final Animation<double> _avatarOpacity;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _textOpacity;
  Timer? _autoTimer;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _avatarScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.58, curve: Curves.easeOutExpo),
      ),
    );
    _avatarOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
      ),
    );
    _ringScale = Tween<double>(begin: 0.85, end: 1.55).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.12, 0.85, curve: Curves.easeOutExpo),
      ),
    );
    _ringOpacity = Tween<double>(begin: 0.42, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.18, 0.90, curve: Curves.easeOut),
      ),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.22), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _ctrl,
            curve: const Interval(0.28, 0.82, curve: Curves.easeOutExpo),
          ),
        );
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.28, 0.72, curve: Curves.easeOut),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoTimer != null || _completed) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      return;
    }
    _ctrl.forward();
    _autoTimer = Timer(const Duration(milliseconds: 1320), _finish);
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    _autoTimer?.cancel();
    widget.onComplete();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final goldText = AppTheme.goldFor(Theme.of(context).brightness);
    final preset = characterPresetById(widget.user.avatarCharacter);
    final cleanName = ReIcons.cleanLabel(
      widget.user.globalName,
      fallback: 'Explorer',
    );
    final firstName = cleanName.split(' ').first;
    final cleanCity = ReIcons.cleanLabel(widget.user.city);
    final cleanCountry = ReIcons.cleanLabel(widget.user.country);
    final locationParts = [
      if (cleanCity.isNotEmpty) cleanCity,
      if (cleanCountry.isNotEmpty) cleanCountry,
    ];
    final locationLabel = locationParts.isEmpty
        ? 'Comunidad global'
        : locationParts.join(', ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Soft radial ambient glow matched to the user's chosen character
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.15),
                    radius: 0.95,
                    colors: [
                      preset.accent.withValues(alpha: 0.16),
                      Theme.of(context).scaffoldBackgroundColor,
                    ],
                  ),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 140,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AnimatedBuilder(
                              animation: _ctrl,
                              builder: (_, _) => Transform.scale(
                                scale: _ringScale.value,
                                child: Opacity(
                                  opacity: _ringOpacity.value,
                                  child: Container(
                                    width: 102,
                                    height: 102,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: preset.accent,
                                        width: 2.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _ctrl,
                              builder: (_, child) => Opacity(
                                opacity: _avatarOpacity.value,
                                child: Transform.scale(
                                  scale: _avatarScale.value,
                                  child: child,
                                ),
                              ),
                              child: AvatarBadge(
                                name: widget.user.globalName,
                                hexColor: widget.user.avatarColor,
                                characterId: widget.user.avatarCharacter,
                                frameId: widget.user.equippedFrameId,
                                isPremium: widget.user.isPremium,
                                radius: 44,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SlideTransition(
                        position: _textSlide,
                        child: FadeTransition(
                          opacity: _textOpacity,
                          child: Column(
                            children: [
                              Text(
                                'Bienvenido, $firstName',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.6,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 15,
                                    color: cs.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      locationLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (widget.user.isPremium) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD9A441)
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFD9A441)
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.workspace_premium_rounded,
                                        size: 14,
                                        color: goldText,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'NEXUS PLUS',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: goldText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 20,
                child: Text(
                  'Toca para continuar',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
