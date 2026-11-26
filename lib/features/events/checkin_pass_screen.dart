import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Stitch Screen #13: Check-in Presencial (Geofence, Official QR Pass, NFC Door Validator, Venue Info)
class CheckinPassScreen extends StatefulWidget {
  const CheckinPassScreen({
    super.key,
    required this.appState,
    required this.event,
    this.onOpenEventDetail,
  });

  final AppState appState;
  final LocalEvent event;
  final VoidCallback? onOpenEventDetail;

  @override
  State<CheckinPassScreen> createState() => _CheckinPassScreenState();
}

class _CheckinPassScreenState extends State<CheckinPassScreen> {
  bool _checkedIn = false;

  String get _ticketCode {
    final uid = (widget.appState.currentUser?.id ?? 'USR').toUpperCase();
    final eid = widget.event.id.replaceAll('evt_', '').toUpperCase();
    final shortUid = uid.length > 4 ? uid.substring(uid.length - 4) : uid;
    final shortEid = eid.length > 5 ? eid.substring(0, 5) : eid;
    return 'PASS-$shortEid-$shortUid';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = widget.appState.currentUser;
    final firstName = (user?.globalName ?? 'Invitado').split(' ').first;
    final ev = widget.event;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Text('Check-in Presencial', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copiar clave',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _ticketCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Clave $_ticketCode copiada.')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 20),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 1. GEOFENCE ACTIVO Card
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.near_me_outlined, size: 14, color: StitchColors.amberLight),
                    const SizedBox(width: 6),
                    const Text(
                      'GEOFENCE ACTIVO',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: StitchColors.amberLight,
                      ),
                    ),
                    const Spacer(),
                    const StitchBadge(
                      label: 'En rango (12m)',
                      color: StitchColors.emerald,
                      showDot: true,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${ev.venue} · ${ev.city}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    Text(
                      'Lat: ${ev.latitude.toStringAsFixed(3)}',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Amber Welcome Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  StitchColors.amber.withValues(alpha: 0.22),
                  StitchColors.amber.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: StitchColors.amber.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: StitchColors.amber,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.how_to_reg_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '¡Hola $firstName!',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                      Text(
                        _checkedIn
                            ? 'Tu asistencia presencial ya fue validada.'
                            : 'Tu acreditación digital te espera en recepción.',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.verified_outlined, color: StitchColors.amberLight, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Official QR Pass Card
          StitchCard(
            radius: 24,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'PASE OFICIAL • SALÓN PRESENCIAL',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: StitchColors.amberLight,
                        ),
                      ),
                    ),
                    StitchBadge(
                      label: user?.isPremium == true ? 'VIP PASS' : 'ASISTENTE',
                      color: StitchColors.gold,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  ev.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    CharacterAvatar(
                      characterId: user?.avatarCharacter ?? 'kitsune',
                      radius: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.globalName ?? 'Miembro Re:Amino',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                          ),
                          Text(
                            _ticketCode,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.amberLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101013),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: SizedBox(
                          width: 196,
                          height: 196,
                          child: CustomPaint(
                            painter: _StitchQrPainter(_ticketCode),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.sensors_rounded,
                              size: 16, color: StitchColors.amberLight),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Toca tu móvil en el tótem o muestra este QR al staff',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Pase listo para Apple Wallet.')),
                        ),
                        icon: const Icon(Icons.wallet_rounded, size: 17),
                        label: const Text('Apple Wallet', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Pase listo para Google Wallet.')),
                        ),
                        icon: const Icon(Icons.credit_card_rounded, size: 17),
                        label: const Text('Google Wallet', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Door Validator (NFC 1-Tap Check-in)
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (_checkedIn ? StitchColors.emerald : StitchColors.amber)
                        .withValues(alpha: 0.14),
                  ),
                  child: Center(
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _checkedIn ? StitchColors.emerald : StitchColors.amber,
                        boxShadow: [
                          BoxShadow(
                            color: (_checkedIn ? StitchColors.emerald : StitchColors.amber)
                                .withValues(alpha: 0.45),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Icon(
                        _checkedIn ? Icons.check_rounded : Icons.nfc_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _checkedIn ? 'Asistencia Registrada' : 'Validador de Puerta Listo',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  _checkedIn
                      ? 'Bienvenido al evento. Tu POAP de asistencia fue acreditado.'
                      : 'Acerca tu dispositivo o presiona para registrar asistencia instantánea',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                StitchGlowButton(
                  label: _checkedIn
                      ? 'Check-in Completado'
                      : 'Confirmar Llegada (Check-in 1-Toque)',
                  icon: _checkedIn ? Icons.verified_rounded : Icons.bolt_rounded,
                  color: _checkedIn ? StitchColors.emerald : StitchColors.amber,
                  onPressed: () => setState(() => _checkedIn = true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. High-Speed Event Wi-Fi Card
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: StitchColors.subtleBg(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.wifi_rounded, color: StitchColors.amberLight, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WI-FI DE ALTA VELOCIDAD',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: StitchColors.textMuted,
                        ),
                      ),
                      Text(
                        'ReAmino_Event_Guest',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: 'LUMA-SPARK-2026'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Clave Wi-Fi copiada: LUMA-SPARK-2026')),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('Copiar Clave', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 6. Peers at Venue
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.groups_rounded, size: 18, color: StitchColors.amber),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Colegas en el Venue',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    Text(
                      '• ${(ev.goingCount / 3).round().clamp(5, 64)} ya ingresaron',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: StitchColors.emerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StitchFacepile(
                  count: ev.goingCount,
                  avatarRadius: 15,
                  characters: const ['kitsune', 'samurai', 'mecha', 'astro'],
                  label: 'Mateo, Sofía y miembros de tu tribu',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 7. Bottom Venue Quick Buttons
          Row(
            children: [
              Expanded(
                child: PressScale(
                  onTap: () => Navigator.pop(context),
                  child: StitchCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded,
                            size: 16, color: StitchColors.amberLight),
                        SizedBox(width: 6),
                        Text('Chat del Venue',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PressScale(
                  onTap: widget.onOpenEventDetail ?? () => Navigator.pop(context),
                  child: StitchCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.schedule_rounded,
                            size: 16, color: StitchColors.indigoSoft),
                        SizedBox(width: 6),
                        Text('Cronograma',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StitchQrPainter extends CustomPainter {
  _StitchQrPainter(this.seed);
  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()..color = const Color(0xFF0F0F11);
    final amber = Paint()..color = StitchColors.amber;
    const grid = 15;
    final cell = size.width / grid;
    final hash = seed.hashCode.abs();

    void drawFinder(int ox, int oy) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(ox * cell, oy * cell, cell * 4, cell * 4),
          const Radius.circular(6),
        ),
        dark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((ox + 1) * cell, (oy + 1) * cell, cell * 2, cell * 2),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((ox + 1.45) * cell, (oy + 1.45) * cell, cell * 1.1, cell * 1.1),
          const Radius.circular(2),
        ),
        dark,
      );
    }

    drawFinder(0, 0);
    drawFinder(grid - 4, 0);
    drawFinder(0, grid - 4);

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        final inFinder = (r < 5 && c < 5) ||
            (r < 5 && c >= grid - 5) ||
            (r >= grid - 5 && c < 5);
        final inCenter = r >= 5 && r <= 9 && c >= 5 && c <= 9;
        if (inFinder || inCenter) continue;
        final bit = ((hash >> ((r * 3 + c * 7) % 24)) ^ (r * 13 + c * 5)) & 1;
        if (bit == 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cell + 1, r * cell + 1, cell - 2, cell - 2),
              const Radius.circular(2.5),
            ),
            dark,
          );
        }
      }
    }

    // Signature Stitch solar-amber QR center emblem
    final centerRect = Rect.fromLTWH(5.6 * cell, 5.6 * cell, 3.8 * cell, 3.8 * cell);
    canvas.drawRRect(
      RRect.fromRectAndRadius(centerRect, const Radius.circular(9)),
      amber,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      cell * 0.9,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      cell * 0.45,
      amber,
    );
  }

  @override
  bool shouldRepaint(covariant _StitchQrPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
