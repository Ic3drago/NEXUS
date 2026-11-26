import 'package:material_ui/material_ui.dart';

import 'stitch_ui.dart';

class CoachMarkStep {
  const CoachMarkStep({
    required this.targetKey,
    required this.title,
    required this.description,
    this.padding = 8,
    this.borderRadius = 16,
  });

  final GlobalKey targetKey;
  final String title;
  final String description;
  final double padding;
  final double borderRadius;
}

/// Interactive Spotlight Coach Mark Tour with instant "Omitir" escape hatch.
class CoachMarkOverlay extends StatefulWidget {
  const CoachMarkOverlay({
    super.key,
    required this.steps,
    required this.onFinish,
    required this.onSkip,
  });

  final List<CoachMarkStep> steps;
  final VoidCallback onFinish;
  final VoidCallback onSkip;

  @override
  State<CoachMarkOverlay> createState() => _CoachMarkOverlayState();
}

class _CoachMarkOverlayState extends State<CoachMarkOverlay> {
  int _index = 0;

  Rect? _resolveTargetRect(GlobalKey key, double pad) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final origin = box.localToGlobal(Offset.zero);
    return Rect.fromLTWH(
      origin.dx - pad,
      origin.dy - pad,
      box.size.width + pad * 2,
      box.size.height + pad * 2,
    );
  }

  void _next() {
    if (_index < widget.steps.length - 1) {
      setState(() => _index++);
    } else {
      widget.onFinish();
    }
  }

  void _prev() {
    if (_index > 0) setState(() => _index--);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.steps.isEmpty) return const SizedBox.shrink();
    final step = widget.steps[_index];
    final size = MediaQuery.sizeOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    final targetRect = _resolveTargetRect(step.targetKey, step.padding);
    final isBottomTarget = targetRect != null && targetRect.center.dy > size.height * 0.52;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Dimmed scrim with crisp spotlight cutout
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: CustomPaint(
                painter: _SpotlightScrimPainter(
                  hole: targetRect,
                  radius: step.borderRadius,
                  accent: accent,
                ),
              ),
            ),
          ),

          // Floating Calm Tooltip Card
          Positioned(
            left: 20,
            right: 20,
            top: isBottomTarget ? null : (targetRect != null ? targetRect.bottom + 18 : size.height * 0.28),
            bottom: isBottomTarget ? (size.height - targetRect.top + 18) : null,
            child: SafeArea(
              child: StitchCard(
                radius: 22,
                padding: const EdgeInsets.all(18),
                backgroundColor: const Color(0xF518181B),
                borderColor: accent.withValues(alpha: 0.45),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: size.height * 0.45),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Paso ${_index + 1} de ${widget.steps.length}',
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: widget.onSkip,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: Colors.white70,
                          ),
                          child: const Text(
                            'Omitir',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.description,
                      style: const TextStyle(
                        color: Color(0xFFC4C4CC),
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        // Step progress dots
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: List.generate(
                              widget.steps.length,
                              (i) => AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: i == _index ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == _index ? accent : Colors.white24,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_index > 0) ...[
                          TextButton(
                            onPressed: _prev,
                            style: TextButton.styleFrom(foregroundColor: Colors.white70),
                            child: const Text('Atrás'),
                          ),
                          const SizedBox(width: 4),
                        ],
                        FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _index == widget.steps.length - 1 ? 'Empezar' : 'Siguiente',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  _SpotlightScrimPainter({
    required this.hole,
    required this.radius,
    required this.accent,
  });

  final Rect? hole;
  final double radius;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    if (hole != null) {
      final rrect = RRect.fromRectAndRadius(hole!, Radius.circular(radius));
      final cutout = Path()..addRRect(rrect);
      final combined = Path.combine(PathOperation.difference, full, cutout);
      canvas.drawPath(
        combined,
        Paint()..color = const Color(0xCC09090B),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = accent.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    } else {
      canvas.drawPath(full, Paint()..color = const Color(0xCC09090B));
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) =>
      oldDelegate.hole != hole || oldDelegate.accent != accent;
}
