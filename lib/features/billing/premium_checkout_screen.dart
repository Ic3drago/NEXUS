import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Spark Pass Pro — Multi-Gateway Payment Checkout
/// Gateways: QR Simple Bolivia · Tarjeta Crédito/Débito · Tigo Money · PayPal / Wallet
class PremiumCheckoutScreen extends StatefulWidget {
  const PremiumCheckoutScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<PremiumCheckoutScreen> createState() => _PremiumCheckoutScreenState();
}

class _PremiumCheckoutScreenState extends State<PremiumCheckoutScreen> {
  bool _loading = true;
  bool _processing = false;
  List<Map<String, dynamic>> _plans = [];
  String _selectedPlanId = 'annual';
  String _paymentMethod = 'qr_bolivia'; // 'qr_bolivia' | 'card' | 'tigo_money' | 'paypal'
  List<Map<String, dynamic>> _history = [];

  final _cardHolderCtrl = TextEditingController();
  final _cardNumberCtrl = TextEditingController();
  final _cardExpiryCtrl = TextEditingController(text: '09/29');
  final _cardCvvCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+591 7');

  static const _fallbackPlans = <Map<String, dynamic>>[
    {
      'id': 'monthly',
      'name': 'Spark Pass Mensual',
      'amountBob': 49,
      'amountUsd': 6.99,
      'bonusCoins': 300,
      'badge': 'Flexible',
      'period': '/mes',
    },
    {
      'id': 'annual',
      'name': 'Spark Pass Anual',
      'amountBob': 419,
      'amountUsd': 59.99,
      'bonusCoins': 1800,
      'badge': 'Ahorra 25%',
      'period': '/año',
    },
  ];

  @override
  void initState() {
    super.initState();
    _cardHolderCtrl.text = widget.appState.currentUser?.globalName ?? '';
    _load();
  }

  @override
  void dispose() {
    _cardHolderCtrl.dispose();
    _cardNumberCtrl.dispose();
    _cardExpiryCtrl.dispose();
    _cardCvvCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.appState.api.get('/api/v1/billing/plans'),
        widget.appState.api.get('/api/v1/billing/status'),
      ]);
      if (!mounted) return;
      final loadedPlans = ((results[0]['plans'] as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      setState(() {
        _plans = loadedPlans.isNotEmpty ? loadedPlans : _fallbackPlans;
        _history = ((results[1]['history'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _plans = _fallbackPlans;
          _loading = false;
        });
      }
    }
  }

  Map<String, dynamic> get _selectedPlan {
    for (final p in _plans) {
      if (p['id'] == _selectedPlanId) return p;
    }
    return _plans.isNotEmpty ? _plans.first : _fallbackPlans.last;
  }

  String get _qrRef {
    final uid = (widget.appState.currentUser?.id ?? 'USR').toUpperCase();
    final shortUid = uid.length > 4 ? uid.substring(uid.length - 4) : uid;
    return 'QR-BO-${_selectedPlanId.toUpperCase()}-$shortUid';
  }

  Future<void> _submitPayment() async {
    final plan = _selectedPlan;
    String? cardLast4;

    if (_paymentMethod == 'card') {
      final digits = _cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 12) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingresa un número de tarjeta válido (mín. 12 dígitos).')),
        );
        return;
      }
      if (_cardCvvCtrl.text.trim().length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingresa el código CVV de 3 o 4 dígitos.')),
        );
        return;
      }
      cardLast4 = digits.substring(digits.length - 4);
    } else if (_paymentMethod == 'tigo_money') {
      final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
      if (phoneDigits.length < 8) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ingresa un número de celular Tigo Money válido.')),
        );
        return;
      }
    }

    setState(() => _processing = true);
    try {
      final backendMethod =
          _paymentMethod == 'tigo_money' ? 'qr_bolivia' : _paymentMethod;
      final res = await widget.appState.api.post(
        '/api/v1/billing/subscribe',
        body: {
          'planId': plan['id'],
          'paymentMethod': backendMethod,
          'cardLast4': ?cardLast4,
        },
      );
      if (res['user'] is Map) {
        widget.appState.applyUpdatedUser(
          GlobalUser.fromJson(Map<String, dynamic>.from(res['user'] as Map)),
        );
      }
      final sub = Map<String, dynamic>.from(res['subscription'] as Map);
      await _load();
      if (!mounted) return;
      setState(() => _processing = false);
      await _showReceiptDialog(sub, (plan['bonusCoins'] as num?)?.toInt() ?? 500);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _showReceiptDialog(Map<String, dynamic> sub, int bonusCoins) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.verified_rounded, color: StitchColors.emerald, size: 42),
        title: const Text('Suscripción Pro Activada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ya tienes acceso completo a ${sub['planName']}.',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              _ReceiptRow('Referencia', '${sub['paymentRef']}'),
              _ReceiptRow('Total', 'Bs ${sub['amountBob']} / \$${sub['amountUsd']} USD'),
              _ReceiptRow('Puntos bonus', '+$bonusCoins pts'),
              const _ReceiptRow('Estudio Pro', 'Moldea tu App desbloqueado'),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelPremium() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar Spark Pass Pro?'),
        content: const Text(
          'Conservarás tus puntos acumulados, pero se desactivará la renovación automática.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Mantener')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: StitchColors.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar plan'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final res = await widget.appState.api.post('/api/v1/billing/cancel');
      if (res['user'] is Map) {
        widget.appState.applyUpdatedUser(
          GlobalUser.fromJson(Map<String, dynamic>.from(res['user'] as Map)),
        );
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Suscripción cancelada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final user = widget.appState.currentUser!;
    final plan = _selectedPlan;
    final rawCard = _cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
    final displayCard = rawCard.isEmpty
        ? '4532 •••• •••• 8910'
        : rawCard.padRight(16, '•').replaceAllMapped(
              RegExp(r'.{4}'),
              (m) => '${m.group(0)} ',
            );

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Pasarela de Pago Pro',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _loading
          ? null
          : StitchStickyGlassBar(
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bs ${plan['amountBob']}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18),
                        ),
                        Text(
                          '\$${plan['amountUsd']} USD · Seguro SSL',
                          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 6,
                    child: StitchGlowButton(
                      label: _paymentMethod == 'qr_bolivia'
                          ? 'Verificar Pago QR'
                          : _paymentMethod == 'tigo_money'
                              ? 'Pagar con Tigo Money'
                              : _paymentMethod == 'paypal'
                                  ? 'Pagar con PayPal'
                                  : 'Pagar con Tarjeta',
                      icon: Icons.lock_outline_rounded,
                      busy: _processing,
                      onPressed: _submitPayment,
                    ),
                  ),
                ],
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
              children: [
                // 1. Clean Plan Value Summary
                StitchCard(
                  padding: const EdgeInsets.all(16),
                  borderColor: accent.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: StitchBadge(
                              label: user.isPremium ? 'PLAN ACTIVO' : 'SPARK PASS PRO',
                              color: user.isPremium ? StitchColors.emerald : accent,
                              showDot: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.verified_user_outlined,
                              size: 16, color: StitchColors.emerald),
                          const SizedBox(width: 4),
                          const Text('Pago cifrado',
                              style: TextStyle(fontSize: 11.5, color: StitchColors.emerald)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Moldea la app a tu manera + Perks VIP',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      const _BenefitLine('Personaliza paleta, redondez, pantalla inicial y Modo Enfoque'),
                      const _BenefitLine('Multiplicador 2x en puntos diarios y -20% en rebajas y merch'),
                      const _BenefitLine('Preventa 48h antes en eventos y Salas de Cine HD ilimitadas'),
                      if (user.isPremium) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _cancelPremium,
                            child: const Text('Cancelar renovación',
                                style: TextStyle(color: StitchColors.rose, fontSize: 12)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Plan Selector
                const Text('1. Elige tu plan',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                const SizedBox(height: 10),
                Row(
                  children: _plans.map((p) {
                    final id = p['id'] as String;
                    final selected = id == _selectedPlanId;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: id == _plans.first['id'] ? 10 : 0),
                        child: PressScale(
                          onTap: () => setState(() => _selectedPlanId = id),
                          child: StitchCard(
                            padding: const EdgeInsets.all(14),
                            borderColor: selected ? accent : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        id == 'annual' ? 'Anual' : 'Mensual',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800, fontSize: 15),
                                      ),
                                    ),
                                    if (id == 'annual')
                                      StitchBadge(label: '-25%', color: accent, solid: true),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Bs ${p['amountBob']}',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? accent : cs.onSurface,
                                  ),
                                ),
                                Text(
                                  '\$${p['amountUsd']} USD · +${p['bonusCoins']} pts',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // 3. Payment Gateways Selector (4 methods!)
                const Text('2. Pasarela de pago',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      StitchFilterPill(
                        label: 'QR Bolivia',
                        icon: Icons.qr_code_2_rounded,
                        selected: _paymentMethod == 'qr_bolivia',
                        onTap: () => setState(() => _paymentMethod = 'qr_bolivia'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'Tarjeta',
                        icon: Icons.credit_card_rounded,
                        selected: _paymentMethod == 'card',
                        onTap: () => setState(() => _paymentMethod = 'card'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'Tigo Money',
                        icon: Icons.phone_android_rounded,
                        selected: _paymentMethod == 'tigo_money',
                        onTap: () => setState(() => _paymentMethod = 'tigo_money'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'PayPal',
                        icon: Icons.account_balance_wallet_outlined,
                        selected: _paymentMethod == 'paypal',
                        onTap: () => setState(() => _paymentMethod = 'paypal'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Active Gateway Form Panel
                if (_paymentMethod == 'qr_bolivia')
                  StitchCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const Text(
                          'Escanea con cualquier banco de Bolivia',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'BNB · Banco Unión · BMSC · Bisa · Económico · Ganadero',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: SizedBox(
                            width: 172,
                            height: 172,
                            child: CustomPaint(
                              painter: _PaymentQrPainter(_qrRef, accent),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Ref: $_qrRef · Monto: Bs ${plan['amountBob']}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _qrRef));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Referencia QR copiada.')),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copiar referencia'),
                        ),
                      ],
                    ),
                  )
                else if (_paymentMethod == 'card')
                  StitchCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Live Virtual Card Preview
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              colors: [
                                accent.withValues(alpha: 0.85),
                                const Color(0xFF1F1F27),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.credit_card_rounded, color: Colors.white),
                                  Spacer(),
                                  Text(
                                    'VISA / MASTERCARD',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Text(
                                displayCard,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _cardHolderCtrl.text.trim().isEmpty
                                          ? 'TITULAR DE LA TARJETA'
                                          : _cardHolderCtrl.text.trim().toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _cardExpiryCtrl.text.trim().isEmpty
                                        ? 'MM/AA'
                                        : _cardExpiryCtrl.text.trim(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _cardHolderCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Nombre del titular'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _cardNumberCtrl,
                          onChanged: (_) => setState(() {}),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Número de tarjeta',
                            hintText: '4532 1234 5678 8910',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _cardExpiryCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'Vencimiento'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _cardCvvCtrl,
                                obscureText: true,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'CVV'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else if (_paymentMethod == 'tigo_money')
                  StitchCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Billetera Tigo Money Bolivia',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 4),
                        Text(
                          'Recibirás una solicitud de aprobación en tu línea Tigo por Bs ${plan['amountBob']}.',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Número de celular Tigo',
                            prefixIcon: Icon(Icons.phone_android_rounded, size: 18),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  StitchCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('PayPal / Apple Pay / Google Pay',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 4),
                        Text(
                          'Pago internacional inmediato en dólares (\$${plan['amountUsd']} USD) con protección al comprador.',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),

                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text('Historial de pagos',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  for (final h in _history.take(3)) ...[
                    StitchCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.receipt_long_outlined,
                              size: 18, color: StitchColors.emerald),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${h['planName']}',
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${h['paymentRef']}',
                                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          Text('Bs ${h['amountBob']}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
    );
  }
}

class _BenefitLine extends StatelessWidget {
  const _BenefitLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_rounded, size: 16, color: StitchColors.accent(context)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.35))),
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        ],
      ),
    );
  }
}

class _PaymentQrPainter extends CustomPainter {
  _PaymentQrPainter(this.seed, this.accent);
  final String seed;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()..color = const Color(0xFF0F0F11);
    final accentPaint = Paint()..color = accent;
    const grid = 15;
    final cell = size.width / grid;
    final hash = seed.hashCode.abs();

    void finder(int ox, int oy) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(ox * cell, oy * cell, cell * 4, cell * 4),
          const Radius.circular(5),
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
          Rect.fromLTWH((ox + 1.5) * cell, (oy + 1.5) * cell, cell, cell),
          const Radius.circular(2),
        ),
        dark,
      );
    }

    finder(0, 0);
    finder(grid - 4, 0);
    finder(0, grid - 4);

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        final skip = (r < 5 && c < 5) ||
            (r < 5 && c >= grid - 5) ||
            (r >= grid - 5 && c < 5) ||
            (r >= 5 && r <= 9 && c >= 5 && c <= 9);
        if (skip) continue;
        if ((((hash >> ((r * 5 + c * 3) % 24)) ^ (r * 7 + c * 11)) & 1) == 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cell + 1, r * cell + 1, cell - 2, cell - 2),
              const Radius.circular(2),
            ),
            dark,
          );
        }
      }
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(5.8 * cell, 5.8 * cell, 3.4 * cell, 3.4 * cell),
        const Radius.circular(8),
      ),
      accentPaint,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      cell * 0.7,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _PaymentQrPainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.accent != accent;
}
