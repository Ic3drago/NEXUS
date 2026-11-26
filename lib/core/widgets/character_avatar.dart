import 'package:material_ui/material_ui.dart';

class CharacterPreset {
  const CharacterPreset({
    required this.id,
    required this.name,
    required this.role,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
  });

  final String id;
  final String name;
  final String role;
  final Color bgStart;
  final Color bgEnd;
  final Color accent;
}

const List<CharacterPreset> kCharacterPresets = [
  CharacterPreset(
    id: 'kitsune',
    name: 'Kitsune',
    role: 'Místico',
    bgStart: Color(0xFF2B1D42),
    bgEnd: Color(0xFF4C2A6E),
    accent: Color(0xFFFF8FA3),
  ),
  CharacterPreset(
    id: 'samurai',
    name: 'Samurái Cyber',
    role: 'Estratega',
    bgStart: Color(0xFF141B2D),
    bgEnd: Color(0xFF243456),
    accent: Color(0xFF60A5FA),
  ),
  CharacterPreset(
    id: 'mage',
    name: 'Mago Estelar',
    role: 'Sabio',
    bgStart: Color(0xFF1A173B),
    bgEnd: Color(0xFF332B75),
    accent: Color(0xFFF3CF7A),
  ),
  CharacterPreset(
    id: 'mecha',
    name: 'Piloto Mecha',
    role: 'Tech',
    bgStart: Color(0xFF12232E),
    bgEnd: Color(0xFF1E3F52),
    accent: Color(0xFF2DD4BF),
  ),
  CharacterPreset(
    id: 'neko',
    name: 'Artista Neko',
    role: 'Creador',
    bgStart: Color(0xFF2D1B2E),
    bgEnd: Color(0xFF56294E),
    accent: Color(0xFFF4B6C9),
  ),
  CharacterPreset(
    id: 'dragon',
    name: 'Dragón Rúnico',
    role: 'Leyenda',
    bgStart: Color(0xFF2B1814),
    bgEnd: Color(0xFF5A2A1E),
    accent: Color(0xFFF59E0B),
  ),
  CharacterPreset(
    id: 'dj',
    name: 'DJ Lo-Fi',
    role: 'Música',
    bgStart: Color(0xFF13262F),
    bgEnd: Color(0xFF1D4554),
    accent: Color(0xFF38BDF8),
  ),
  CharacterPreset(
    id: 'explorer',
    name: 'Explorador',
    role: 'Aventura',
    bgStart: Color(0xFF182920),
    bgEnd: Color(0xFF2B4D3B),
    accent: Color(0xFF6EE7B7),
  ),
  CharacterPreset(
    id: 'lunar_guardian',
    name: 'Guardiana Lunar',
    role: 'Custodia',
    bgStart: Color(0xFF171B3A),
    bgEnd: Color(0xFF37336B),
    accent: Color(0xFFB8C7FF),
  ),
  CharacterPreset(
    id: 'crimson_blade',
    name: 'Espadachín Carmesí',
    role: 'Vanguardia',
    bgStart: Color(0xFF351B27),
    bgEnd: Color(0xFF692A3C),
    accent: Color(0xFFFF7A90),
  ),
  CharacterPreset(
    id: 'star_mechanic',
    name: 'Mecánica Estelar',
    role: 'Inventora',
    bgStart: Color(0xFF15303A),
    bgEnd: Color(0xFF245568),
    accent: Color(0xFF61E4D2),
  ),
];

CharacterPreset characterPresetById(String? id) {
  return kCharacterPresets.firstWhere(
    (c) => c.id == id,
    orElse: () => kCharacterPresets.first,
  );
}

/// Crisp custom-drawn geometric character portrait widget (zero emojis, scalable vector art).
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    super.key,
    required this.characterId,
    required this.radius,
    this.tintColor,
  });

  final String characterId;
  final double radius;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final preset = characterPresetById(characterId);
    final accent = tintColor ?? preset.accent;

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [preset.bgStart, preset.bgEnd],
        ),
      ),
      child: ClipOval(
        child: CustomPaint(
          painter: _CharacterPainter(characterId: preset.id, accent: accent),
        ),
      ),
    );
  }
}

class _CharacterPainter extends CustomPainter {
  _CharacterPainter({required this.characterId, required this.accent});

  final String characterId;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final light = Paint()
      ..color = const Color(0xFFF4F6FA)
      ..style = PaintingStyle.fill;
    final accentPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;
    final accentStroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round;
    final dark = Paint()
      ..color = const Color(0xFF0E111A)
      ..style = PaintingStyle.fill;

    // Subtle shoulder silhouette
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.96),
        width: w * 0.72,
        height: h * 0.36,
      ),
      accentPaint..color = accent.withValues(alpha: 0.35),
    );
    accentPaint.color = accent;

    // Base stylized head
    final headCenter = Offset(cx, cy + h * 0.04);
    final headRadius = w * 0.27;
    canvas.drawCircle(headCenter, headRadius, light);

    switch (characterId) {
      case 'kitsune':
        // Pointed fox ears
        final leftEar = Path()
          ..moveTo(cx - headRadius * 0.92, headCenter.dy - headRadius * 0.35)
          ..lineTo(cx - headRadius * 0.98, headCenter.dy - headRadius * 1.48)
          ..lineTo(cx - headRadius * 0.12, headCenter.dy - headRadius * 0.85)
          ..close();
        final rightEar = Path()
          ..moveTo(cx + headRadius * 0.92, headCenter.dy - headRadius * 0.35)
          ..lineTo(cx + headRadius * 0.98, headCenter.dy - headRadius * 1.48)
          ..lineTo(cx + headRadius * 0.12, headCenter.dy - headRadius * 0.85)
          ..close();
        canvas.drawPath(leftEar, light);
        canvas.drawPath(rightEar, light);
        canvas.drawCircle(
          Offset(cx - headRadius * 0.56, headCenter.dy - headRadius * 0.92),
          w * 0.045,
          accentPaint,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.56, headCenter.dy - headRadius * 0.92),
          w * 0.045,
          accentPaint,
        );
        // Sharp fox eyes & cheek marks
        canvas.drawCircle(
          Offset(cx - headRadius * 0.38, headCenter.dy + 1),
          w * 0.045,
          dark,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.38, headCenter.dy + 1),
          w * 0.045,
          dark,
        );
        canvas.drawLine(
          Offset(cx - headRadius * 0.65, headCenter.dy + headRadius * 0.38),
          Offset(cx - headRadius * 0.32, headCenter.dy + headRadius * 0.38),
          accentStroke..strokeWidth = w * 0.035,
        );
        canvas.drawLine(
          Offset(cx + headRadius * 0.32, headCenter.dy + headRadius * 0.38),
          Offset(cx + headRadius * 0.65, headCenter.dy + headRadius * 0.38),
          accentStroke,
        );
        break;

      case 'samurai':
        // Kabuto helmet crest + glowing cyber visor
        final helm = Path()
          ..moveTo(cx - headRadius * 1.15, headCenter.dy - headRadius * 0.1)
          ..quadraticBezierTo(
            cx,
            headCenter.dy - headRadius * 1.55,
            cx + headRadius * 1.15,
            headCenter.dy - headRadius * 0.1,
          )
          ..close();
        canvas.drawPath(helm, dark);
        // Crescent V-crest
        final crest = Path()
          ..moveTo(cx - headRadius * 0.72, headCenter.dy - headRadius * 1.28)
          ..lineTo(cx, headCenter.dy - headRadius * 0.75)
          ..lineTo(cx + headRadius * 0.72, headCenter.dy - headRadius * 1.28);
        canvas.drawPath(crest, accentStroke..strokeWidth = w * 0.055);
        // Cyber visor bar
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, headCenter.dy + 1),
              width: headRadius * 1.55,
              height: headRadius * 0.42,
            ),
            Radius.circular(w * 0.06),
          ),
          dark,
        );
        canvas.drawLine(
          Offset(cx - headRadius * 0.52, headCenter.dy + 1),
          Offset(cx + headRadius * 0.52, headCenter.dy + 1),
          accentStroke..strokeWidth = w * 0.048,
        );
        break;

      case 'mage':
        // Wizard brim & pointed hat
        final hat = Path()
          ..moveTo(cx - headRadius * 1.35, headCenter.dy - headRadius * 0.38)
          ..lineTo(cx + headRadius * 1.35, headCenter.dy - headRadius * 0.38)
          ..lineTo(cx + headRadius * 0.25, headCenter.dy - headRadius * 1.65)
          ..lineTo(cx - headRadius * 0.75, headCenter.dy - headRadius * 0.55)
          ..close();
        canvas.drawPath(hat, dark);
        canvas.drawLine(
          Offset(cx - headRadius * 0.9, headCenter.dy - headRadius * 0.46),
          Offset(cx + headRadius * 0.9, headCenter.dy - headRadius * 0.46),
          accentStroke..strokeWidth = w * 0.05,
        );
        // Luminous star eyes
        canvas.drawCircle(
          Offset(cx - headRadius * 0.35, headCenter.dy + headRadius * 0.1),
          w * 0.052,
          accentPaint,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.35, headCenter.dy + headRadius * 0.1),
          w * 0.052,
          accentPaint,
        );
        break;

      case 'mecha':
        // Angular V-fin & tactical visor
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: headCenter,
              width: headRadius * 2.05,
              height: headRadius * 1.95,
            ),
            Radius.circular(w * 0.14),
          ),
          light,
        );
        final vFin = Path()
          ..moveTo(cx - headRadius * 1.1, headCenter.dy - headRadius * 1.15)
          ..lineTo(cx, headCenter.dy - headRadius * 0.55)
          ..lineTo(cx + headRadius * 1.1, headCenter.dy - headRadius * 1.15);
        canvas.drawPath(vFin, accentStroke..strokeWidth = w * 0.06);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, headCenter.dy + 1),
              width: headRadius * 1.5,
              height: headRadius * 0.5,
            ),
            Radius.circular(w * 0.05),
          ),
          accentPaint,
        );
        break;

      case 'neko':
        // Soft cat ears + whiskers
        final lEar = Path()
          ..moveTo(cx - headRadius * 0.9, headCenter.dy - headRadius * 0.4)
          ..lineTo(cx - headRadius * 0.72, headCenter.dy - headRadius * 1.32)
          ..lineTo(cx - headRadius * 0.15, headCenter.dy - headRadius * 0.82)
          ..close();
        final rEar = Path()
          ..moveTo(cx + headRadius * 0.9, headCenter.dy - headRadius * 0.4)
          ..lineTo(cx + headRadius * 0.72, headCenter.dy - headRadius * 1.32)
          ..lineTo(cx + headRadius * 0.15, headCenter.dy - headRadius * 0.82)
          ..close();
        canvas.drawPath(lEar, accentPaint);
        canvas.drawPath(rEar, accentPaint);
        canvas.drawCircle(
          Offset(cx - headRadius * 0.36, headCenter.dy),
          w * 0.05,
          dark,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.36, headCenter.dy),
          w * 0.05,
          dark,
        );
        canvas.drawCircle(
          Offset(cx, headCenter.dy + headRadius * 0.25),
          w * 0.032,
          accentPaint,
        );
        break;

      case 'dragon':
        // Twin swept horns + fierce eyes
        final lHorn = Path()
          ..moveTo(cx - headRadius * 0.55, headCenter.dy - headRadius * 0.7)
          ..quadraticBezierTo(
            cx - headRadius * 1.35,
            headCenter.dy - headRadius * 1.1,
            cx - headRadius * 1.1,
            headCenter.dy - headRadius * 1.58,
          );
        final rHorn = Path()
          ..moveTo(cx + headRadius * 0.55, headCenter.dy - headRadius * 0.7)
          ..quadraticBezierTo(
            cx + headRadius * 1.35,
            headCenter.dy - headRadius * 1.1,
            cx + headRadius * 1.1,
            headCenter.dy - headRadius * 1.58,
          );
        canvas.drawPath(lHorn, accentStroke..strokeWidth = w * 0.075);
        canvas.drawPath(rHorn, accentStroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx - headRadius * 0.36, headCenter.dy),
            width: w * 0.08,
            height: w * 0.055,
          ),
          accentPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + headRadius * 0.36, headCenter.dy),
            width: w * 0.08,
            height: w * 0.055,
          ),
          accentPaint,
        );
        break;

      case 'dj':
        // Studio headphones arc + earcups
        canvas.drawArc(
          Rect.fromCircle(center: headCenter, radius: headRadius * 1.18),
          3.14,
          3.14,
          false,
          accentStroke..strokeWidth = w * 0.068,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx - headRadius * 1.15, headCenter.dy),
              width: w * 0.13,
              height: w * 0.24,
            ),
            Radius.circular(w * 0.06),
          ),
          accentPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx + headRadius * 1.15, headCenter.dy),
              width: w * 0.13,
              height: w * 0.24,
            ),
            Radius.circular(w * 0.06),
          ),
          accentPaint,
        );
        // Cool shades
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, headCenter.dy - 1),
              width: headRadius * 1.45,
              height: headRadius * 0.44,
            ),
            Radius.circular(w * 0.06),
          ),
          dark,
        );
        break;

      case 'lunar_guardian':
        final moon = Paint()..color = accent.withValues(alpha: 0.9);
        canvas.drawCircle(
          Offset(cx, headCenter.dy - headRadius * 0.95),
          headRadius * 0.36,
          moon,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.18, headCenter.dy - headRadius * 1.05),
          headRadius * 0.32,
          Paint()..color = characterPresetById(characterId).bgStart,
        );
        canvas.drawCircle(
          Offset(cx - headRadius * 0.36, headCenter.dy + headRadius * 0.08),
          w * 0.045,
          dark,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.36, headCenter.dy + headRadius * 0.08),
          w * 0.045,
          dark,
        );
        break;

      case 'crimson_blade':
        final blade = Path()
          ..moveTo(cx - headRadius * 1.2, headCenter.dy - headRadius * 0.55)
          ..lineTo(cx, headCenter.dy - headRadius * 1.65)
          ..lineTo(cx + headRadius * 1.2, headCenter.dy - headRadius * 0.55);
        canvas.drawPath(blade, accentStroke..strokeWidth = w * 0.07);
        canvas.drawLine(
          Offset(cx - headRadius * 0.45, headCenter.dy + headRadius * 0.12),
          Offset(cx + headRadius * 0.45, headCenter.dy + headRadius * 0.12),
          dark..strokeWidth = w * 0.07,
        );
        break;

      case 'star_mechanic':
        canvas.drawArc(
          Rect.fromCircle(center: headCenter, radius: headRadius * 1.18),
          3.14,
          3.14,
          false,
          accentStroke..strokeWidth = w * 0.065,
        );
        canvas.drawCircle(
          Offset(cx - headRadius * 0.4, headCenter.dy),
          w * 0.06,
          accentPaint,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.4, headCenter.dy),
          w * 0.06,
          accentPaint,
        );
        canvas.drawLine(
          Offset(cx - headRadius * 0.28, headCenter.dy + headRadius * 0.4),
          Offset(cx + headRadius * 0.28, headCenter.dy + headRadius * 0.4),
          accentStroke..strokeWidth = w * 0.04,
        );
        break;

      case 'explorer':
      default:
        // Adventure goggles on forehead + bright eyes
        canvas.drawLine(
          Offset(cx - headRadius, headCenter.dy - headRadius * 0.48),
          Offset(cx + headRadius, headCenter.dy - headRadius * 0.48),
          dark..strokeWidth = w * 0.06,
        );
        canvas.drawCircle(
          Offset(cx - headRadius * 0.42, headCenter.dy - headRadius * 0.5),
          w * 0.09,
          accentPaint,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.42, headCenter.dy - headRadius * 0.5),
          w * 0.09,
          accentPaint,
        );
        canvas.drawCircle(
          Offset(cx - headRadius * 0.35, headCenter.dy + headRadius * 0.12),
          w * 0.045,
          dark,
        );
        canvas.drawCircle(
          Offset(cx + headRadius * 0.35, headCenter.dy + headRadius * 0.12),
          w * 0.045,
          dark,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _CharacterPainter oldDelegate) =>
      oldDelegate.characterId != characterId || oldDelegate.accent != accent;
}
