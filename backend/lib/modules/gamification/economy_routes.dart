import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

class EconomyModule {
  EconomyModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.post('/communities/<cid>/checkin', _dailyCheckIn);
    r.get('/wallet', _getWallet);
    r.post('/communities/<cid>/posts/<pid>/props', _giveProps);
    return r;
  }

  String _utcDayString(DateTime dt) {
    final u = dt.toUtc();
    return '${u.year.toString().padLeft(4, '0')}-${u.month.toString().padLeft(2, '0')}-${u.day.toString().padLeft(2, '0')}';
  }

  /// Idempotent Daily Check-In per community: increases streak, grants REP + Coins, recalculates Level 1–20.
  Future<Response> _dailyCheckIn(Request request, String cid) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final member = db.requireCommunityMember(cid, userId);

    final now = DateTime.now().toUtc();
    final today = _utcDayString(now);
    final yesterday = _utcDayString(now.subtract(const Duration(days: 1)));

    if (member['lastCheckinDay'] == today) {
      return jsonOk({
        'alreadyCheckedIn': true,
        'repAwarded': 0,
        'coinsAwarded': 0,
        'profile': db.publicMemberJson(member),
        'coinBalance': user['coinBalance'],
      });
    }

    final result = await db.transaction(() {
      final prevDay = member['lastCheckinDay'] as String?;
      final currentStreak = (member['checkinStreak'] as num?)?.toInt() ?? 0;
      final nextStreak = (prevDay == yesterday || prevDay == null) ? currentStreak + 1 : 1;

      final repBonus = (10 + nextStreak * 2).clamp(10, 40);
      final coinBonus = nextStreak >= 7 ? 10 : 5;

      member['checkinStreak'] = nextStreak;
      member['lastCheckinDay'] = today;
      db.awardRep(member, repBonus);

      final nextCoins = ((user['coinBalance'] as num?)?.toInt() ?? 0) + coinBonus;
      user['coinBalance'] = nextCoins;

      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': null,
        'toUserId': userId,
        'amount': coinBonus,
        'txType': 'checkin_reward',
        'communityId': cid,
        'referenceId': member['id'],
        'note': 'Check-In diario (Racha #$nextStreak)',
        'createdAt': now.toIso8601String(),
      });

      return {
        'alreadyCheckedIn': false,
        'repAwarded': repBonus,
        'coinsAwarded': coinBonus,
        'profile': db.publicMemberJson(member),
        'coinBalance': nextCoins,
      };
    });

    return jsonOk(result);
  }

  Future<Response> _getWallet(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);

    final txs = db.walletTransactions
        .where((tx) => tx['fromUserId'] == userId || tx['toUserId'] == userId)
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    final mapped = txs.take(40).map((tx) {
      final isIncoming = tx['toUserId'] == userId;
      return {
        'id': tx['id'],
        'direction': isIncoming ? 'in' : 'out',
        'amount': tx['amount'],
        'txType': tx['txType'],
        'communityId': tx['communityId'],
        'referenceId': tx['referenceId'],
        'note': tx['note'],
        'createdAt': tx['createdAt'],
      };
    }).toList();

    return jsonOk({
      'coinBalance': (user['coinBalance'] as num?)?.toInt() ?? 0,
      'transactions': mapped,
    });
  }

  /// ACID transactional transfer of global coins (Props/Bonos) from viewer to post author.
  Future<Response> _giveProps(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final senderUser = db.requireActiveUser(userId);
    final senderMember = db.requireCommunityMember(cid, userId);

    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }

    final authorMember = db.communityMembers[post['authorMemberId']];
    if (authorMember == null) {
      throw const ApiException(404, 'AUTHOR_NOT_FOUND', 'Autor no disponible.');
    }
    if (authorMember['id'] == senderMember['id']) {
      throw const ApiException(400, 'SELF_PROPS_FORBIDDEN', 'No puedes darte Props a tu propia publicación.');
    }

    final body = await readJsonBody(request);
    final amount = (body['amount'] as num?)?.toInt() ?? 0;
    if (amount < 1 || amount > 500) {
      throw const ApiException(400, 'INVALID_AMOUNT', 'Los Props deben estar entre 1 y 500 Monedas.');
    }

    final authorGlobalUser = db.users[authorMember['globalUserId']];
    if (authorGlobalUser == null) {
      throw const ApiException(404, 'RECIPIENT_NOT_FOUND', 'Cuenta receptora no disponible.');
    }

    final result = await db.transaction(() {
      final currentBalance = (senderUser['coinBalance'] as num?)?.toInt() ?? 0;
      if (currentBalance < amount) {
        throw const ApiException(
          402,
          'INSUFFICIENT_COINS',
          'Saldo insuficiente de Monedas para enviar estos Props.',
        );
      }

      senderUser['coinBalance'] = currentBalance - amount;
      authorGlobalUser['coinBalance'] =
          ((authorGlobalUser['coinBalance'] as num?)?.toInt() ?? 0) + amount;
      post['propsTotal'] = ((post['propsTotal'] as num?)?.toInt() ?? 0) + amount;

      db.awardRep(authorMember, (amount ~/ 5).clamp(2, 25));
      db.awardRep(senderMember, 2);

      final tx = {
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': userId,
        'toUserId': authorGlobalUser['id'],
        'amount': amount,
        'txType': 'post_props',
        'communityId': cid,
        'referenceId': pid,
        'note': 'Props en "${post['title']}"',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.walletTransactions.add(tx);

      return {
        'coinBalance': senderUser['coinBalance'],
        'propsTotal': post['propsTotal'],
        'transaction': tx,
      };
    });

    return jsonOk(result);
  }
}
