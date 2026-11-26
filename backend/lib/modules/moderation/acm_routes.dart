import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';
import '../realtime/ws_hub.dart';

class AcmModerationModule {
  AcmModerationModule(this.db, this.wsHub);

  final AppDatabase db;
  final WsHub wsHub;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.post('/communities/<cid>/reports', _createReport);
    r.get('/communities/<cid>/broadcasts', _listBroadcasts);
    r.get('/communities/<cid>/acm/reports', _listReports);
    r.post('/communities/<cid>/acm/actions', _executeModAction);
    r.get('/communities/<cid>/acm/logs', _listModLogs);
    r.patch('/communities/<cid>/acm/theme', _updateTheme);
    r.post('/communities/<cid>/acm/broadcasts', _sendBroadcast);
    return r;
  }

  Future<Response> _createReport(Request request, String cid) async {
    final userId = requireUserId(request);
    final reporter = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final targetType = ((body['targetType'] as String?) ?? 'post').toLowerCase();
    final targetId = (body['targetId'] as String?) ?? '';
    final reason = BcuisSanitizer.sanitizePlainText((body['reason'] as String?) ?? '', maxLength: 300);

    if (!const {'post', 'member', 'message'}.contains(targetType) || targetId.isEmpty) {
      throw const ApiException(400, 'INVALID_REPORT', 'Objetivo del reporte inválido.');
    }
    if (reason.length < 3) {
      throw const ApiException(400, 'INVALID_REASON', 'Indica el motivo del reporte.');
    }

    final report = await db.transaction(() {
      final rid = 'rep_${_uuid.v4().substring(0, 10)}';
      final created = {
        'id': rid,
        'communityId': cid,
        'reporterMemberId': reporter['id'],
        'targetType': targetType,
        'targetId': targetId,
        'reason': reason,
        'status': 'open',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.moderationReports[rid] = created;
      return created;
    });

    return jsonOk({'report': report}, statusCode: 201);
  }

  Future<Response> _listReports(Request request, String cid) async {
    final userId = requireUserId(request);
    db.requireCommunityStaff(cid, userId);

    final items = db.moderationReports.values
        .where((r) => r['communityId'] == cid)
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    final enriched = items.map((r) {
      final reporter = db.communityMembers[r['reporterMemberId']];
      String? targetTitle;
      if (r['targetType'] == 'post') {
        targetTitle = db.posts[r['targetId']]?['title'] as String?;
      } else if (r['targetType'] == 'member') {
        targetTitle = db.communityMembers[r['targetId']]?['nickname'] as String?;
      }
      return {
        ...r,
        'reporterNickname': reporter?['nickname'] ?? 'Miembro',
        'targetTitle': targetTitle ?? r['targetId'],
      };
    }).toList();

    return jsonOk({'reports': enriched});
  }

  /// Executes audited moderation actions (feature post, approve wiki, hide/warn/strike/ban member, resolve report).
  Future<Response> _executeModAction(Request request, String cid) async {
    final userId = requireUserId(request);
    final staff = db.requireCommunityStaff(cid, userId);
    final body = await readJsonBody(request);

    final actionType = (body['actionType'] as String?) ?? '';
    final targetType = (body['targetType'] as String?) ?? 'post';
    final targetId = (body['targetId'] as String?) ?? '';
    final reason = BcuisSanitizer.sanitizePlainText((body['reason'] as String?) ?? '', maxLength: 300);
    final reportId = body['reportId'] as String?;

    if (actionType.isEmpty || targetId.isEmpty) {
      throw const ApiException(400, 'INVALID_ACTION', 'Se requiere actionType y targetId.');
    }

    final now = DateTime.now().toUtc().toIso8601String();

    final logEntry = await db.transaction(() {
      switch (actionType) {
        case 'feature_post':
        case 'unfeature_post':
          final post = db.posts[targetId];
          if (post == null || post['communityId'] != cid) {
            throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
          }
          final feat = actionType == 'feature_post';
          post['isFeatured'] = feat;
          post['featuredAt'] = feat ? now : null;
          if (feat) {
            final author = db.communityMembers[post['authorMemberId']];
            if (author != null) db.awardRep(author, 20);
          }
          break;

        case 'approve_wiki':
        case 'reject_wiki':
          final post = db.posts[targetId];
          if (post == null || post['communityId'] != cid || post['postType'] != 'wiki') {
            throw const ApiException(404, 'WIKI_NOT_FOUND', 'Wiki no encontrada.');
          }
          post['wikiStatus'] = actionType == 'approve_wiki' ? 'approved' : 'none';
          if (actionType == 'approve_wiki') {
            final author = db.communityMembers[post['authorMemberId']];
            if (author != null) db.awardRep(author, 30);
          }
          break;

        case 'hide_profile':
        case 'unhide_profile':
        case 'warn_member':
        case 'strike_member':
        case 'ban_member':
          final member = db.communityMembers[targetId];
          if (member == null || member['communityId'] != cid) {
            throw const ApiException(404, 'MEMBER_NOT_FOUND', 'Miembro no encontrado.');
          }
          if (member['role'] == 'owner') {
            throw const ApiException(403, 'CANNOT_MOD_OWNER', 'No puedes moderar al Líder Agente propietario.');
          }
          if (actionType == 'ban_member' && !isLeaderRole(staff['role'] as String)) {
            throw const ApiException(403, 'LEADER_ONLY', 'Solo un Líder puede expulsar miembros.');
          }
          if (actionType == 'hide_profile') member['isHidden'] = true;
          if (actionType == 'unhide_profile') member['isHidden'] = false;
          if (actionType == 'warn_member') {
            member['warningsCount'] = ((member['warningsCount'] as num?)?.toInt() ?? 0) + 1;
          }
          if (actionType == 'strike_member') {
            member['strikesCount'] = ((member['strikesCount'] as num?)?.toInt() ?? 0) + 1;
          }
          if (actionType == 'ban_member') member['isBanned'] = true;
          break;

        case 'resolve_report':
        case 'dismiss_report':
          final rep = db.moderationReports[targetId];
          if (rep == null || rep['communityId'] != cid) {
            throw const ApiException(404, 'REPORT_NOT_FOUND', 'Reporte no encontrado.');
          }
          rep['status'] = actionType == 'resolve_report' ? 'resolved' : 'dismissed';
          break;

        default:
          throw ApiException(400, 'UNKNOWN_ACTION', 'Acción de moderación no reconocida: $actionType');
      }

      if (reportId != null && db.moderationReports[reportId]?['communityId'] == cid) {
        db.moderationReports[reportId]!['status'] = 'resolved';
      }

      final log = {
        'id': 'log_${_uuid.v4().substring(0, 10)}',
        'communityId': cid,
        'actorMemberId': staff['id'],
        'actionType': actionType,
        'targetType': targetType,
        'targetId': targetId,
        'reason': reason.isEmpty ? 'Acción desde Panel ACM' : reason,
        'createdAt': now,
      };
      db.modLogs.add(log);
      return log;
    });

    return jsonOk({'modLog': logEntry});
  }

  Future<Response> _listModLogs(Request request, String cid) async {
    final userId = requireUserId(request);
    db.requireCommunityStaff(cid, userId);

    final logs = db.modLogs
        .where((l) => l['communityId'] == cid)
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    final enriched = logs.take(50).map((l) {
      final actor = db.communityMembers[l['actorMemberId']];
      return {
        ...l,
        'actorNickname': actor?['nickname'] ?? 'Staff',
      };
    }).toList();

    return jsonOk({'logs': enriched});
  }

  Future<Response> _updateTheme(Request request, String cid) async {
    final userId = requireUserId(request);
    final staff = db.requireCommunityStaff(cid, userId);
    if (!isLeaderRole(staff['role'] as String)) {
      throw const ApiException(403, 'LEADER_ONLY', 'Solo los Líderes pueden personalizar la estética de la comunidad.');
    }

    final comm = db.requireCommunity(cid);
    final body = await readJsonBody(request);
    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction(() {
      if (body['primaryColor'] is String && (body['primaryColor'] as String).startsWith('#')) {
        comm['primaryColor'] = (body['primaryColor'] as String).trim();
      }
      if (body['accentColor'] is String && (body['accentColor'] as String).startsWith('#')) {
        comm['accentColor'] = (body['accentColor'] as String).trim();
      }
      if (body['tagline'] is String) {
        final tl = BcuisSanitizer.sanitizePlainText(body['tagline'] as String, maxLength: 120);
        if (tl.isNotEmpty) comm['tagline'] = tl;
      }
      if (body['description'] is String) {
        comm['description'] = BcuisSanitizer.sanitizePlainText(body['description'] as String, maxLength: 600);
      }
      if (body.containsKey('bannerUrl')) {
        comm['bannerUrl'] = body['bannerUrl'];
      }
      if (body['iconEmoji'] is String && (body['iconEmoji'] as String).trim().isNotEmpty) {
        comm['iconEmoji'] = (body['iconEmoji'] as String).trim();
      }

      db.modLogs.add({
        'id': 'log_${_uuid.v4().substring(0, 10)}',
        'communityId': cid,
        'actorMemberId': staff['id'],
        'actionType': 'update_theme',
        'targetType': 'community',
        'targetId': cid,
        'reason': 'Actualización de tema/banner ACM',
        'createdAt': now,
      });
    });

    return jsonOk({'community': comm});
  }

  Future<Response> _sendBroadcast(Request request, String cid) async {
    final userId = requireUserId(request);
    final staff = db.requireCommunityStaff(cid, userId);
    final body = await readJsonBody(request);

    final title = BcuisSanitizer.sanitizePlainText((body['title'] as String?) ?? '', maxLength: 80);
    final message = BcuisSanitizer.sanitizePlainText((body['message'] as String?) ?? '', maxLength: 240);
    if (title.isEmpty || message.isEmpty) {
      throw const ApiException(400, 'INVALID_BROADCAST', 'Indica título y mensaje para el Broadcast.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final bc = await db.transaction(() {
      final created = {
        'id': 'bc_${_uuid.v4().substring(0, 10)}',
        'communityId': cid,
        'senderMemberId': staff['id'],
        'senderNickname': staff['nickname'],
        'title': title,
        'message': message,
        'targetPostId': body['targetPostId'],
        'createdAt': now,
      };
      db.broadcasts.add(created);
      db.modLogs.add({
        'id': 'log_${_uuid.v4().substring(0, 10)}',
        'communityId': cid,
        'actorMemberId': staff['id'],
        'actionType': 'send_broadcast',
        'targetType': 'community',
        'targetId': cid,
        'reason': title,
        'createdAt': now,
      });
      return created;
    });

    // Real-time push via WebSocket to all connected members of this community
    wsHub.broadcastToCommunity(cid, {
      'type': 'community.broadcast',
      'broadcast': bc,
    });

    return jsonOk({'broadcast': bc}, statusCode: 201);
  }

  Future<Response> _listBroadcasts(Request request, String cid) async {
    final userId = requireUserId(request);
    db.requireCommunityMember(cid, userId);

    final list = db.broadcasts
        .where((b) => b['communityId'] == cid)
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    return jsonOk({'broadcasts': list.take(20).toList()});
  }
}
