import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Restrained 4-bar animated audio equalizer for Live Music Rooms.
/// Uses GPU-friendly Transform/Container height animation and respects reduced motion.
class AnimatedEqualizer extends StatefulWidget {
  const AnimatedEqualizer({
    super.key,
    required this.color,
    this.isPlaying = true,
    this.size = 18,
  });

  final Color color;
  final bool isPlaying;
  final double size;

  @override
  State<AnimatedEqualizer> createState() => _AnimatedEqualizerState();
}

class _AnimatedEqualizerState extends State<AnimatedEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.isPlaying) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.isPlaying && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final barWidth = (widget.size / 6.5).clamp(2.2, 3.5);

    return SizedBox(
      width: widget.size + 4,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(4, (index) {
              final phase = index * 1.45;
              final factor = (!widget.isPlaying || disableMotion)
                  ? (0.35 + (index % 2) * 0.25)
                  : (0.28 + 0.72 * (0.5 + 0.5 * math.sin(_ctrl.value * 2 * math.pi + phase)));
              return Container(
                width: barWidth,
                height: widget.size * factor,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
