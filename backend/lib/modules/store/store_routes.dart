import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

/// Cosmetics Store + Re:Amino Rewards (Microsoft Rewards-style daily points)
/// + Partner Store Deals (Rebajas) + Official Merch + Community VIP Fan Clubs.
class StoreModule {
  StoreModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  static const List<Map<String, dynamic>> dailyMissions = [
    {
      'id': 'mission_daily_open',
      'title': 'Check-in diario Re:Amino',
      'subtitle': 'Abre la app hoy y mantén activa tu racha de puntos Rewards.',
      'basePoints': 15,
      'iconKey': 'bolt',
    },
    {
      'id': 'mission_explore_feed',
      'title': 'Explora blogs y comunidades',
      'subtitle': 'Lee publicaciones o descubre nuevos espacios de tus intereses.',
      'basePoints': 20,
      'iconKey': 'explore',
    },
    {
      'id': 'mission_events_check',
      'title': 'Revisa la Agenda y Cines',
      'subtitle': 'Consulta eventos en tu ciudad o el calendario anime mundial.',
      'basePoints': 25,
      'iconKey': 'event',
    },
    {
      'id': 'mission_music_chat',
      'title': 'Participa en Salas de Música o Chat',
      'subtitle': 'Interactúa en salas en vivo o comparte un track con tu comunidad.',
      'basePoints': 20,
      'iconKey': 'music',
    },
  ];

  Router get router {
    final r = Router();
    r.get('/store/catalog', _getCatalog);
    r.get('/store/rewards', _getRewards);
    r.post('/store/rewards/claim', _claimMission);
    r.post('/store/redeem', _redeemRewardItem);
    r.post('/store/purchase', _purchaseItem);
    r.post('/store/equip', _equipItem);
    r.get('/communities/<cid>/vip', _listVipClubs);
    r.post('/communities/<cid>/vip/subscribe', _subscribeVip);
    return r;
  }

  String _todayUtcDate() => DateTime.now().toUtc().toIso8601String().substring(0, 10);

  int _effectivePrice(Map<String, dynamic> item, {required bool isPremium}) {
    final base = (item['priceCoins'] as num).toInt();
    final cat = item['category'] as String?;
    if (isPremium && (cat == 'deal' || cat == 'merch')) {
      return (base * 0.8).round(); // 20% OFF in points for Re:Amino Plus members
    }
    return base;
  }

  Future<Response> _getCatalog(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final owned = db.userInventory[userId] ?? const <String>{};
    final isPremium = user['isPremium'] == true;

    final items = db.storeItems.values.map((item) {
      final id = item['id'] as String;
      final isEquipped =
          user['equippedFrameId'] == id || user['equippedBubbleId'] == id;
      return {
        ...item,
        'effectivePriceCoins': _effectivePrice(item, isPremium: isPremium),
        'owned': owned.contains(id),
        'equipped': isEquipped,
      };
    }).toList();

    return jsonOk({
      'coinBalance': (user['coinBalance'] as num?)?.toInt() ?? 0,
      'isPremium': isPremium,
      'premiumDiscountPercent': isPremium ? 20 : 0,
      'equippedFrameId': user['equippedFrameId'],
      'equippedBubbleId': user['equippedBubbleId'],
      'items': items,
    });
  }

  Future<Response> _getRewards(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final isPremium = user['isPremium'] == true;
    final multiplier = isPremium ? 2 : 1;
    final today = _todayUtcDate();
    final userClaims = db.rewardMissionClaims[userId] ?? const <String, String>{};

    var earnedToday = 0;
    final missions = dailyMissions.map((m) {
      final id = m['id'] as String;
      final base = (m['basePoints'] as num).toInt();
      final reward = base * multiplier;
      final claimed = userClaims[id] == today;
      if (claimed) earnedToday += reward;
      return {
        ...m,
        'rewardPoints': reward,
        'multiplier': multiplier,
        'claimedToday': claimed,
      };
    }).toList();

    final maxDaily = dailyMissions.fold<int>(
      0,
      (sum, m) => sum + ((m['basePoints'] as num).toInt() * multiplier),
    );

    final redemptions = db.rewardRedemptions
        .where((r) => r['userId'] == userId)
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    return jsonOk({
      'coinBalance': (user['coinBalance'] as num?)?.toInt() ?? 0,
      'isPremium': isPremium,
      'multiplier': multiplier,
      'premiumDiscountPercent': isPremium ? 20 : 0,
      'earnedToday': earnedToday,
      'maxDailyPoints': maxDaily,
      'completedCount': missions.where((m) => m['claimedToday'] == true).length,
      'totalMissions': missions.length,
      'missions': missions,
      'redemptions': redemptions,
    });
  }

  Future<Response> _claimMission(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);
    final missionId = ((body['missionId'] as String?) ?? '').trim();

    final mission = dailyMissions.where((m) => m['id'] == missionId).firstOrNull;
    if (mission == null) {
      throw const ApiException(404, 'MISSION_NOT_FOUND', 'Misión Rewards no encontrada.');
    }

    final today = _todayUtcDate();
    final claims = db.rewardMissionClaims[userId] ?? const <String, String>{};
    if (claims[missionId] == today) {
      return jsonOk({
        'alreadyClaimed': true,
        'pointsAwarded': 0,
        'coinBalance': (user['coinBalance'] as num?)?.toInt() ?? 0,
      });
    }

    final isPremium = user['isPremium'] == true;
    final multiplier = isPremium ? 2 : 1;
    final awarded = (mission['basePoints'] as num).toInt() * multiplier;

    final newBalance = await db.transaction(() {
      db.rewardMissionClaims.putIfAbsent(userId, () => <String, String>{})[missionId] = today;
      final nextBal = ((user['coinBalance'] as num?)?.toInt() ?? 0) + awarded;
      user['coinBalance'] = nextBal;

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': null,
        'toUserId': userId,
        'amount': awarded,
        'txType': 'welcome_bonus',
        'communityId': null,
        'referenceId': missionId,
        'note': 'Rewards: ${mission['title']}${isPremium ? ' (x2 Plus)' : ''}',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });
      return nextBal;
    });

    return jsonOk({
      'alreadyClaimed': false,
      'missionId': missionId,
      'pointsAwarded': awarded,
      'multiplier': multiplier,
      'coinBalance': newBalance,
    });
  }

  Future<Response> _redeemRewardItem(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);
    final itemId = ((body['itemId'] as String?) ?? '').trim();

    final item = db.storeItems[itemId];
    if (item == null) {
      throw const ApiException(404, 'ITEM_NOT_FOUND', 'Recompensa o artículo no encontrado.');
    }

    final category = item['category'] as String;
    if (category != 'deal' && category != 'merch') {
      throw const ApiException(
        400,
        'NOT_REDEEMABLE',
        'Este artículo se adquiere con /store/purchase.',
      );
    }

    final isPremium = user['isPremium'] == true;
    final cost = _effectivePrice(item, isPremium: isPremium);
    final preview = Map<String, dynamic>.from((item['previewConfig'] as Map?) ?? const {});
    final prefix = (preview['codePrefix'] as String?) ?? 'REAM';
    final partner = (preview['partner'] as String?) ?? 'Re:Amino';
    final validDays = (preview['validDays'] as num?)?.toInt() ?? 30;
    final now = DateTime.now().toUtc();
    final voucherCode = '$prefix-${_uuid.v4().substring(0, 6).toUpperCase()}';

    final result = await db.transaction(() {
      final bal = (user['coinBalance'] as num?)?.toInt() ?? 0;
      if (bal < cost) {
        throw ApiException(
          402,
          'INSUFFICIENT_COINS',
          'Necesitas $cost puntos Re:Amino para canjear este beneficio (tienes $bal).',
        );
      }
      user['coinBalance'] = bal - cost;

      final redemption = {
        'id': 'red_${_uuid.v4().substring(0, 10)}',
        'userId': userId,
        'itemId': itemId,
        'itemCategory': category,
        'itemName': item['name'],
        'partnerName': partner,
        'badge': preview['badge'] ?? (category == 'deal' ? 'Cupón' : 'Merch'),
        'pointsSpent': cost,
        'voucherCode': voucherCode,
        'status': 'active',
        'expiresAt': now.add(Duration(days: validDays)).toIso8601String(),
        'createdAt': now.toIso8601String(),
      };
      db.rewardRedemptions.add(redemption);

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': userId,
        'toUserId': null,
        'amount': cost,
        'txType': 'store_purchase',
        'communityId': null,
        'referenceId': redemption['id'],
        'note': 'Canje Rewards: ${item['name']} ($voucherCode)',
        'createdAt': now.toIso8601String(),
      });

      return {
        'redemption': redemption,
        'coinBalance': user['coinBalance'],
      };
    });

    return jsonOk(result, statusCode: 201);
  }

  Future<Response> _purchaseItem(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);
    final itemId = (body['itemId'] as String?) ?? '';

    final item = db.storeItems[itemId];
    if (item == null) {
      throw const ApiException(404, 'ITEM_NOT_FOUND', 'Artículo de tienda no encontrado.');
    }

    final cat = item['category'] as String?;
    if (cat == 'deal' || cat == 'merch') {
      return _redeemRewardItem(request);
    }

    final owned = db.userInventory[userId] ?? const <String>{};
    if (owned.contains(itemId)) {
      return jsonOk({
        'alreadyOwned': true,
        'coinBalance': user['coinBalance'],
        'ownedItemIds': owned.toList(),
      });
    }

    final price = (item['priceCoins'] as num).toInt();

    final result = await db.transaction(() {
      final bal = (user['coinBalance'] as num?)?.toInt() ?? 0;
      if (bal < price) {
        throw const ApiException(
          402,
          'INSUFFICIENT_COINS',
          'No tienes suficientes Monedas para comprar este artículo.',
        );
      }
      user['coinBalance'] = bal - price;
      db.userInventory.putIfAbsent(userId, () => <String>{}).add(itemId);

      // Auto-equip frames and bubbles immediately on purchase for instant gratification
      if (item['category'] == 'frame') {
        user['equippedFrameId'] = itemId;
      } else if (item['category'] == 'bubble') {
        user['equippedBubbleId'] = itemId;
      }

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': userId,
        'toUserId': null,
        'amount': price,
        'txType': 'store_purchase',
        'communityId': null,
        'referenceId': itemId,
        'note': 'Tienda: ${item['name']}',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });

      return {
        'alreadyOwned': false,
        'coinBalance': user['coinBalance'],
        'equippedFrameId': user['equippedFrameId'],
        'equippedBubbleId': user['equippedBubbleId'],
        'ownedItemIds': db.userInventory[userId]!.toList(),
      };
    });

    return jsonOk(result);
  }

  Future<Response> _equipItem(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);
    final category = (body['category'] as String?) ?? '';
    final itemId = body['itemId'] as String?; // null = unequip

    if (category != 'frame' && category != 'bubble') {
      throw const ApiException(400, 'INVALID_CATEGORY', 'Categoría equipable: frame o bubble.');
    }

    if (itemId != null && itemId.isNotEmpty) {
      final owned = db.userInventory[userId] ?? const <String>{};
      final item = db.storeItems[itemId];
      if (item == null || item['category'] != category || !owned.contains(itemId)) {
        throw const ApiException(403, 'NOT_OWNED', 'Debes adquirir este cosmético primero.');
      }
    }

    await db.transaction(() {
      if (category == 'frame') {
        user['equippedFrameId'] = (itemId == null || itemId.isEmpty) ? null : itemId;
      } else {
        user['equippedBubbleId'] = (itemId == null || itemId.isEmpty) ? null : itemId;
      }
    });

    return jsonOk({
      'equippedFrameId': user['equippedFrameId'],
      'equippedBubbleId': user['equippedBubbleId'],
    });
  }

  Future<Response> _listVipClubs(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;
    final now = DateTime.now().toUtc();

    final clubs = db.vipClubs.values.where((c) => c['communityId'] == cid).map((c) {
      final clubId = c['id'] as String;
      final host = db.communityMembers[c['hostMemberId']];
      final activeSubs = db.vipSubscriptions.where((s) {
        if (s['clubId'] != clubId) return false;
        final exp = DateTime.tryParse(s['expiresAt'] as String);
        return exp != null && exp.isAfter(now);
      }).toList();
      final isSubscribed = activeSubs.any((s) => s['subscriberMemberId'] == viewerId);

      return {
        ...c,
        'subscribersCount': activeSubs.length,
        'isSubscribed': isSubscribed,
        'host': host != null ? db.publicMemberJson(host, viewerMemberId: viewerId) : null,
      };
    }).toList();

    return jsonOk({'clubs': clubs});
  }

  Future<Response> _subscribeVip(Request request, String cid) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final member = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);
    final clubId = (body['clubId'] as String?) ?? '';

    final club = db.vipClubs[clubId];
    if (club == null || club['communityId'] != cid) {
      throw const ApiException(404, 'CLUB_NOT_FOUND', 'Club de Fans VIP no encontrado.');
    }

    final hostMember = db.communityMembers[club['hostMemberId']];
    if (hostMember == null) {
      throw const ApiException(404, 'HOST_NOT_FOUND', 'Creador del club no encontrado.');
    }
    if (hostMember['id'] == member['id']) {
      throw const ApiException(400, 'CANNOT_SUB_OWN_CLUB', 'Ya eres el creador de este Club VIP.');
    }

    final now = DateTime.now().toUtc();
    final alreadyActive = db.vipSubscriptions.any((s) {
      if (s['clubId'] != clubId || s['subscriberMemberId'] != member['id']) return false;
      final exp = DateTime.tryParse(s['expiresAt'] as String);
      return exp != null && exp.isAfter(now);
    });
    if (alreadyActive) {
      return jsonOk({
        'alreadySubscribed': true,
        'coinBalance': user['coinBalance'],
      });
    }

    final cost = (club['monthlyCoins'] as num).toInt();
    final hostUser = db.users[hostMember['globalUserId']];

    final result = await db.transaction(() {
      final bal = (user['coinBalance'] as num?)?.toInt() ?? 0;
      if (bal < cost) {
        throw const ApiException(
          402,
          'INSUFFICIENT_COINS',
          'Saldo insuficiente para unirte a este Club VIP.',
        );
      }

      user['coinBalance'] = bal - cost;
      if (hostUser != null) {
        hostUser['coinBalance'] = ((hostUser['coinBalance'] as num?)?.toInt() ?? 0) + cost;
      }

      final expiresAt = now.add(const Duration(days: 30)).toIso8601String();
      final sub = {
        'id': 'vipsub_${_uuid.v4().substring(0, 10)}',
        'clubId': clubId,
        'communityId': cid,
        'subscriberMemberId': member['id'],
        'expiresAt': expiresAt,
        'createdAt': now.toIso8601String(),
      };
      db.vipSubscriptions.add(sub);

      final titles = List<Map<String, dynamic>>.from(
        ((member['titles'] as List?) ?? const []).map((t) => Map<String, dynamic>.from(t as Map)),
      );
      if (!titles.any((t) => t['label'] == '⭐ VIP Fan')) {
        titles.add({'label': '⭐ VIP Fan', 'color': club['badgeColor'] ?? '#D4AF37'});
        member['titles'] = titles;
      }
      db.awardRep(member, 25);

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': userId,
        'toUserId': hostUser?['id'],
        'amount': cost,
        'txType': 'store_purchase',
        'communityId': cid,
        'referenceId': clubId,
        'note': 'Suscripción Club VIP: ${club['title']}',
        'createdAt': now.toIso8601String(),
      });

      return {
        'alreadySubscribed': false,
        'subscription': sub,
        'coinBalance': user['coinBalance'],
        'profile': db.publicMemberJson(member),
      };
    });

    return jsonOk(result, statusCode: 201);
  }
}
