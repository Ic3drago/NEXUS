import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

/// Nexus Plus Subscription & Payment Gateway Module
/// Supports Bolivian Simple QR, Credit/Debit Card (Visa/Mastercard) & PayPal checkout flows.
class BillingModule {
  BillingModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  static const List<Map<String, dynamic>> plans = [
    {
      'id': 'monthly',
      'name': 'Nexus Plus Mensual',
      'badge': 'Flexible',
      'durationDays': 30,
      'amountBob': 29,
      'amountUsd': 3.99,
      'bonusCoins': 200,
      'perks': [
        'Todos los marcos de perfil y burbujas desbloqueados',
        '200 Monedas mensuales de regalo para Props',
        'Insignia Premium verificada en todas las comunidades',
        'Prioridad en Salas de Música y Proyección HD',
      ],
    },
    {
      'id': 'quarterly',
      'name': 'Nexus Plus Trimestral',
      'badge': 'Ahorra 15%',
      'durationDays': 90,
      'amountBob': 75,
      'amountUsd': 9.99,
      'bonusCoins': 500,
      'perks': [
        'Todo lo del plan Mensual durante 3 meses',
        '500 Monedas de bienvenida al instante',
        'Pack de reacciones Pro incluido',
        'Descuentos exclusivos en eventos y cines aliados',
      ],
    },
    {
      'id': 'annual',
      'name': 'Nexus Plus Anual',
      'badge': 'Más popular · -31%',
      'durationDays': 365,
      'amountBob': 240,
      'amountUsd': 29.99,
      'bonusCoins': 1500,
      'perks': [
        '12 meses de acceso total sin anuncios ni límites',
        '1,500 Monedas de regalo al activar',
        'Acceso anticipado a preventas de eventos y cines',
        'Todos los cosméticos actuales y futuros incluidos',
      ],
    },
  ];

  Router get router {
    final r = Router();
    r.get('/billing/plans', _getPlans);
    r.get('/billing/status', _getStatus);
    r.post('/billing/subscribe', _subscribe);
    r.post('/billing/cancel', _cancel);
    return r;
  }

  Future<Response> _getPlans(Request request) async {
    return jsonOk({
      'plans': plans,
      'paymentMethods': const [
        {
          'id': 'qr_bolivia',
          'name': 'QR Bancario Bolivia (Simple)',
          'subtitle': 'BNB · Banco Unión · Mercantil · BISA · Tigo Money',
        },
        {
          'id': 'card',
          'name': 'Tarjeta de Crédito / Débito',
          'subtitle': 'Visa · Mastercard · Internacional',
        },
        {
          'id': 'paypal',
          'name': 'PayPal / Billetera Global',
          'subtitle': 'Pago rápido en USD para cualquier país',
        },
      ],
    });
  }

  Future<Response> _getStatus(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final history =
        db.premiumSubscriptions.where((s) => s['userId'] == userId).toList()
          ..sort(
            (a, b) =>
                (b['createdAt'] as String).compareTo(a['createdAt'] as String),
          );

    return jsonOk({
      'isPremium': user['isPremium'] == true,
      'premiumPlan': user['premiumPlan'],
      'premiumExpiresAt': user['premiumExpiresAt'],
      'history': history,
    });
  }

  Future<Response> _subscribe(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);

    final planId = ((body['planId'] as String?) ?? '').trim().toLowerCase();
    final method = ((body['paymentMethod'] as String?) ?? 'qr_bolivia')
        .trim()
        .toLowerCase();
    final cardLast4 = (body['cardLast4'] as String?)?.trim();

    final plan = plans.where((p) => p['id'] == planId).firstOrNull;
    if (plan == null) {
      throw const ApiException(
        400,
        'INVALID_PLAN',
        'Plan inválido. Elige monthly, quarterly o annual.',
      );
    }
    if (!const {'qr_bolivia', 'card', 'paypal'}.contains(method)) {
      throw const ApiException(
        400,
        'INVALID_METHOD',
        'Método de pago no soportado.',
      );
    }
    if (method == 'card' && (cardLast4 == null || cardLast4.length != 4)) {
      throw const ApiException(
        400,
        'INVALID_CARD',
        'Ingresa los datos válidos de tu tarjeta.',
      );
    }

    final now = DateTime.now().toUtc();
    final durationDays = (plan['durationDays'] as num).toInt();
    final bonusCoins = (plan['bonusCoins'] as num).toInt();
    final expiresAt = now.add(Duration(days: durationDays)).toIso8601String();
    final ref = 'PAY-${_uuid.v4().substring(0, 8).toUpperCase()}';

    final receipt = await db.transaction(() {
      user['isPremium'] = true;
      user['premiumPlan'] = planId;
      user['premiumExpiresAt'] = expiresAt;
      user['coinBalance'] =
          ((user['coinBalance'] as num?)?.toInt() ?? 0) + bonusCoins;

      // Unlock all digital store cosmetics (frames, bubbles, stickers) as a Premium perk
      // (Physical merch & partner discount deals remain redeemable with x2 Rewards + 20% OFF!)
      final inv = db.userInventory.putIfAbsent(userId, () => <String>{});
      for (final entry in db.storeItems.entries) {
        final cat = entry.value['category'] as String?;
        if (cat == 'frame' || cat == 'bubble' || cat == 'sticker_pack') {
          inv.add(entry.key);
        }
      }
      user['equippedFrameId'] ??= 'frame_gold';

      final sub = {
        'id': 'psub_${_uuid.v4().substring(0, 10)}',
        'userId': userId,
        'planId': planId,
        'planName': plan['name'],
        'paymentMethod': method,
        'cardLast4': cardLast4,
        'amountBob': plan['amountBob'],
        'amountUsd': plan['amountUsd'],
        'status': 'active',
        'paymentRef': ref,
        'startsAt': now.toIso8601String(),
        'expiresAt': expiresAt,
        'createdAt': now.toIso8601String(),
      };
      db.premiumSubscriptions.add(sub);

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': null,
        'toUserId': userId,
        'amount': bonusCoins,
        'txType': 'welcome_bonus',
        'communityId': null,
        'referenceId': sub['id'],
        'note': 'Bono de monedas ${plan['name']} ($ref)',
        'createdAt': now.toIso8601String(),
      });

      return sub;
    });

    return jsonOk({
      'subscription': receipt,
      'user': db.selfGlobalUserJson(user),
    }, statusCode: 201);
  }

  Future<Response> _cancel(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    await db.transaction(() {
      user['isPremium'] = false;
      user['premiumPlan'] = null;
      for (final s in db.premiumSubscriptions) {
        if (s['userId'] == userId && s['status'] == 'active') {
          s['status'] = 'cancelled';
        }
      }
    });
    return jsonOk({'cancelled': true, 'user': db.selfGlobalUserJson(user)});
  }
}
