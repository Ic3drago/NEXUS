import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/stitch_ui.dart';

/// Fluid, GPU-composited launch animation shown when opening NEXUS.
/// Respects system reduced-motion settings and finishes cleanly in ~1.4s.
class NexusSplashScreen extends StatefulWidget {
  const NexusSplashScreen({
    super.key,
    required this.onFinished,
    required this.readyToDismiss,
  });

  final VoidCallback onFinished;
  final bool readyToDismiss;

  @override
  State<NexusSplashScreen> createState() => _NexusSplashScreenState();
}

class _NexusSplashScreenState extends State<NexusSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _orbitCtrl;
  bool _minDurationDone = false;
  bool _dismissed = false;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subtitleOpacity;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.38, curve: Curves.easeOut),
      ),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.32, 0.72, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.32, 0.76, curve: Curves.easeOutCubic),
      ),
    );
    _subtitleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.55, 0.92, curve: Curves.easeOut),
      ),
    );

    _introCtrl.forward();
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      _minDurationDone = true;
      _tryFinish();
    });
  }

  @override
  void didUpdateWidget(covariant NexusSplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.readyToDismiss) {
      _tryFinish();
    }
  }

  void _tryFinish() {
    if (_dismissed || !_minDurationDone || !widget.readyToDismiss) return;
    _dismissed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _orbitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = StitchColors.accent(context);
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle ambient radial glow
          AnimatedBuilder(
            animation: _orbitCtrl,
            builder: (_, _) {
              final pulse = reducedMotion
                  ? 0.18
                  : 0.14 + 0.06 * math.sin(_orbitCtrl.value * 2 * math.pi);
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.12),
                    radius: 0.85,
                    colors: [
                      accent.withValues(alpha: pulse),
                      StitchColors.indigo.withValues(alpha: pulse * 0.55),
                      const Color(0xFF0F0F11),
                    ],
                  ),
                ),
              );
            },
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Animated emblem + rotating orbital ring
                FadeTransition(
                  opacity: _logoOpacity,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!reducedMotion)
                            AnimatedBuilder(
                              animation: _orbitCtrl,
                              builder: (_, child) => Transform.rotate(
                                angle: _orbitCtrl.value * 2 * math.pi,
                                child: child,
                              ),
                              child: Container(
                                width: 108,
                                height: 108,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.28),
                                    width: 1.5,
                                  ),
                                ),
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.7),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Container(
                            width: 74,
                            height: 74,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [accent, StitchColors.indigo],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.38),
                                  blurRadius: 28,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.hub_rounded,
                              color: Colors.white,
                              size: 38,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SlideTransition(
                  position: _titleSlide,
                  child: FadeTransition(
                    opacity: _titleOpacity,
                    child: const Text(
                      'NEXUS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _subtitleOpacity,
                  child: Text(
                    'COMUNIDADES · CHATS · EVENTOS',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.56),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Minimalist bottom progress bar
          Positioned(
            left: 72,
            right: 72,
            bottom: 54,
            child: FadeTransition(
              opacity: _subtitleOpacity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  color: accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
