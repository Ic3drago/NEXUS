import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/cursor.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';
import 'chat_message_limiter.dart';
import 'ws_hub.dart';

class ChatModule {
  ChatModule(this.db, this.wsHub, this.messageLimiter);

  final AppDatabase db;
  final WsHub wsHub;
  final ChatMessageLimiter messageLimiter;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/chats/global', _listGlobalChats);
    r.get('/communities/<cid>/chats', _listCommunityChats);
    r.post('/communities/<cid>/chats', _createCommunityChat);
    r.post('/communities/<cid>/chats/private', _createPrivateChat);
    r.get('/communities/<cid>/chats/invitations', _listInvitations);
    r.post('/chats/<tid>/invitation/respond', _respondInvitation);
    r.get('/chats/<tid>/messages', _listMessages);
    r.post('/chats/<tid>/messages', _sendMessageRest);
    return r;
  }

  Map<String, dynamic> _threadJson(
    Map<String, dynamic> t, {
    String? viewerMemberId,
  }) {
    final tid = t['id'] as String;
    final msgs = db.chatMessages[tid] ?? const [];
    final lastMsg = msgs.isNotEmpty ? msgs.last : null;
    final participantsMap = Map<String, String>.from(
      (t['participants'] as Map?) ?? const {},
    );
    final participantProfiles = participantsMap.keys
        .map((mid) => db.communityMembers[mid])
        .whereType<Map<String, dynamic>>()
        .map((m) => db.publicMemberJson(m, viewerMemberId: viewerMemberId))
        .toList();

    return {
      'id': tid,
      'communityId': t['communityId'],
      'title': t['title'],
      'description': t['description'] ?? '',
      'threadType': t['threadType'],
      'roomMode': t['roomMode'] ?? 'chat',
      'playlist': List<Map<String, dynamic>>.from(
        ((t['playlist'] as List?) ?? const []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      ),
      'hostMemberId': t['hostMemberId'],
      'myParticipantStatus': viewerMemberId != null
          ? participantsMap[viewerMemberId]
          : null,
      'participants': participantProfiles,
      'screening': wsHub.liveScreeningState(t),
      'voiceRoster': wsHub.getVoiceRoster(tid),
      'lastMessage': lastMsg,
      'messageCount': msgs.length,
      'createdAt': t['createdAt'],
    };
  }

  Future<Response> _listGlobalChats(Request request) async {
    requireUserId(request);
    final list = db.chatThreads.values
        .where((t) => t['communityId'] == null)
        .map((t) => _threadJson(t))
        .toList();
    return jsonOk({'threads': list});
  }

  Future<Response> _listCommunityChats(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;
    final filterType = (request.url.queryParameters['type'] ?? 'all')
        .toLowerCase();

    final list =
        db.chatThreads.values
            .where((t) {
              if (t['communityId'] != cid) return false;
              final type = t['threadType'] as String;
              if (type == 'private') {
                final participants = (t['participants'] as Map?) ?? const {};
                if (participants[viewerId] != 'accepted') return false;
              }
              if (filterType == 'public' && type != 'public') return false;
              if (filterType == 'private' && type != 'private') return false;
              return true;
            })
            .map((t) => _threadJson(t, viewerMemberId: viewerId))
            .toList()
          ..sort((a, b) {
            final aLive = (a['screening'] as Map)['active'] == true ? 1 : 0;
            final bLive = (b['screening'] as Map)['active'] == true ? 1 : 0;
            if (aLive != bLive) return bLive.compareTo(aLive);
            return (b['createdAt'] as String).compareTo(
              a['createdAt'] as String,
            );
          });

    final pendingInvitesCount = db.chatThreads.values.where((t) {
      if (t['communityId'] != cid || t['threadType'] != 'private') return false;
      final participants = (t['participants'] as Map?) ?? const {};
      return participants[viewerId] == 'invited';
    }).length;

    return jsonOk({
      'threads': list,
      'pendingInvitationsCount': pendingInvitesCount,
    });
  }

  Future<Response> _createCommunityChat(Request request, String cid) async {
    final userId = requireUserId(request);
    final host = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final title = BcuisSanitizer.sanitizePlainText(
      (body['title'] as String?) ?? '',
      maxLength: 60,
    );
    final desc = BcuisSanitizer.sanitizePlainText(
      (body['description'] as String?) ?? '',
      maxLength: 200,
    );
    final startScreening = body['startScreening'] == true;
    final videoTitle = BcuisSanitizer.sanitizePlainText(
      (body['videoTitle'] as String?) ?? '',
      maxLength: 100,
    );
    final videoUrl = (body['videoUrl'] as String?)?.trim();

    if (title.length < 3) {
      throw const ApiException(
        400,
        'INVALID_TITLE',
        'El nombre del chat requiere al menos 3 caracteres.',
      );
    }

    final tid = 'thread_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();

    final created = await db.transaction(() {
      final thread = {
        'id': tid,
        'communityId': cid,
        'title': title,
        'description': desc,
        'threadType': 'public',
        'hostMemberId': host['id'],
        'participants': <String, String>{},
        'screening': {
          'active': startScreening,
          'videoTitle': startScreening
              ? (videoTitle.isEmpty ? 'Sala de Proyección en Vivo' : videoTitle)
              : null,
          'videoUrl': startScreening
              ? (videoUrl ?? 'https://www.youtube.com/watch?v=dQw4w9WgXcQ')
              : null,
          'isPlaying': startScreening,
          'positionSec': 0.0,
          'updatedAt': now,
        },
        'createdAt': now,
      };
      db.chatThreads[tid] = thread;
      db.chatMessages[tid] = [
        {
          'id': 'msg_${_uuid.v4().substring(0, 10)}',
          'threadId': tid,
          'senderUserId': userId,
          'senderMemberId': host['id'],
          'senderName': host['nickname'],
          'senderAvatarColor': host['avatarColor'] ?? '#6C5CE7',
          'senderAvatarCharacter':
              host['avatarCharacter'] ??
              db.users[host['globalUserId']]?['avatarCharacter'] ??
              'kitsune',
          'messageType': 'system',
          'content': '${host['nickname']} creó la sala "$title".',
          'replyToMessageId': null,
          'createdAt': now,
        },
      ];
      return thread;
    });

    return jsonOk({
      'thread': _threadJson(created, viewerMemberId: host['id'] as String),
    }, statusCode: 201);
  }

  /// Creates a 1-on-1 DM or Private Group Chat inside the community with invitations.
  Future<Response> _createPrivateChat(Request request, String cid) async {
    final userId = requireUserId(request);
    final creator = db.requireCommunityMember(cid, userId);
    final creatorId = creator['id'] as String;
    final body = await readJsonBody(request);

    final rawIds = ((body['participantMemberIds'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((id) => id.isNotEmpty && id != creatorId)
        .toSet()
        .toList();

    if (rawIds.isEmpty) {
      throw const ApiException(
        400,
        'NO_PARTICIPANTS',
        'Selecciona al menos un miembro para chatear.',
      );
    }

    final targets = <Map<String, dynamic>>[];
    for (final mid in rawIds.take(10)) {
      final m = db.communityMembers[mid];
      if (m == null || m['communityId'] != cid || m['leftAt'] != null) {
        throw ApiException(
          404,
          'MEMBER_NOT_FOUND',
          'Miembro $mid no existe en esta comunidad.',
        );
      }
      if (db.isBlockedEitherWay(userId, m['globalUserId'] as String)) {
        throw const ApiException(
          403,
          'USER_BLOCKED',
          'No puedes iniciar chat privado con un usuario bloqueado.',
        );
      }
      targets.add(m);
    }

    // Reuse existing 1-to-1 DM if already present
    if (targets.length == 1) {
      final otherId = targets.first['id'] as String;
      for (final existing in db.chatThreads.values) {
        if (existing['communityId'] == cid &&
            existing['threadType'] == 'private') {
          final parts = (existing['participants'] as Map?) ?? const {};
          if (parts.length == 2 &&
              parts.containsKey(creatorId) &&
              parts.containsKey(otherId)) {
            return jsonOk({
              'thread': _threadJson(existing, viewerMemberId: creatorId),
            });
          }
        }
      }
    }

    final customTitle = BcuisSanitizer.sanitizePlainText(
      (body['title'] as String?) ?? '',
      maxLength: 60,
    );
    final defaultTitle = targets.length == 1
        ? 'DM • ${creator['nickname']} & ${targets.first['nickname']}'
        : 'Grupo Privado (${targets.length + 1})';

    final tid = 'dm_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();
    final participants = <String, String>{creatorId: 'accepted'};
    for (final t in targets) {
      participants[t['id'] as String] = 'invited';
    }

    final created = await db.transaction(() {
      final thread = {
        'id': tid,
        'communityId': cid,
        'title': customTitle.isEmpty ? defaultTitle : customTitle,
        'description': targets.length == 1
            ? 'Chat privado 1-a-1'
            : 'Chat privado grupal',
        'threadType': 'private',
        'hostMemberId': creatorId,
        'participants': participants,
        'screening': {
          'active': false,
          'videoTitle': null,
          'videoUrl': null,
          'isPlaying': false,
          'positionSec': 0.0,
          'updatedAt': now,
        },
        'createdAt': now,
      };
      db.chatThreads[tid] = thread;
      db.chatMessages[tid] = [
        {
          'id': 'msg_${_uuid.v4().substring(0, 10)}',
          'threadId': tid,
          'senderUserId': userId,
          'senderMemberId': creatorId,
          'senderName': creator['nickname'],
          'senderAvatarColor': creator['avatarColor'] ?? '#6C5CE7',
          'senderAvatarCharacter':
              creator['avatarCharacter'] ??
              db.users[creator['globalUserId']]?['avatarCharacter'] ??
              'kitsune',
          'messageType': 'system',
          'content':
              '${creator['nickname']} envió una invitación de chat privado.',
          'replyToMessageId': null,
          'createdAt': now,
        },
      ];
      return thread;
    });

    return jsonOk({
      'thread': _threadJson(created, viewerMemberId: creatorId),
    }, statusCode: 201);
  }

  Future<Response> _listInvitations(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;

    final invites = db.chatThreads.values
        .where((t) {
          if (t['communityId'] != cid || t['threadType'] != 'private')
            return false;
          final participants = (t['participants'] as Map?) ?? const {};
          return participants[viewerId] == 'invited';
        })
        .map((t) => _threadJson(t, viewerMemberId: viewerId))
        .toList();

    return jsonOk({'invitations': invites});
  }

  Future<Response> _respondInvitation(Request request, String tid) async {
    final userId = requireUserId(request);
    final thread = db.chatThreads[tid];
    if (thread == null || thread['threadType'] != 'private') {
      throw const ApiException(
        404,
        'THREAD_NOT_FOUND',
        'Invitación de chat privado no encontrada.',
      );
    }
    final cid = thread['communityId'] as String;
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;

    final participants = Map<String, String>.from(
      (thread['participants'] as Map?) ?? const {},
    );
    if (!participants.containsKey(viewerId)) {
      throw const ApiException(
        403,
        'NOT_INVITED',
        'No estás invitado a este chat.',
      );
    }

    final body = await readJsonBody(request);
    final action = ((body['action'] as String?) ?? '').toLowerCase();
    if (action != 'accept' && action != 'decline') {
      throw const ApiException(
        400,
        'INVALID_ACTION',
        'Usa action: accept o decline.',
      );
    }

    await db.transaction(() {
      participants[viewerId] = action == 'accept' ? 'accepted' : 'declined';
      thread['participants'] = participants;
      if (action == 'accept') {
        db.chatMessages.putIfAbsent(tid, () => []).add({
          'id': 'msg_${_uuid.v4().substring(0, 10)}',
          'threadId': tid,
          'senderUserId': userId,
          'senderMemberId': viewerId,
          'senderName': viewer['nickname'],
          'senderAvatarColor': viewer['avatarColor'] ?? '#6C5CE7',
          'senderAvatarCharacter':
              viewer['avatarCharacter'] ??
              db.users[userId]?['avatarCharacter'] ??
              'kitsune',
          'messageType': 'system',
          'content':
              '${viewer['nickname']} aceptó la invitación al chat privado.',
          'replyToMessageId': null,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        });
      }
    });

    return jsonOk({
      'status': participants[viewerId],
      'thread': _threadJson(thread, viewerMemberId: viewerId),
    });
  }

  Map<String, dynamic> _requireAuthorizedThread(String tid, String userId) {
    final thread = db.chatThreads[tid];
    if (thread == null) {
      throw const ApiException(
        404,
        'THREAD_NOT_FOUND',
        'Sala de chat no encontrada.',
      );
    }
    final cid = thread['communityId'] as String?;
    if (cid != null) {
      final member = db.requireCommunityMember(cid, userId);
      if (thread['threadType'] == 'private') {
        final participants = (thread['participants'] as Map?) ?? const {};
        if (participants[member['id']] != 'accepted') {
          throw const ApiException(
            403,
            'PRIVATE_CHAT_FORBIDDEN',
            'Debes aceptar la invitación para entrar a este chat privado.',
          );
        }
      }
    } else {
      db.requireActiveUser(userId);
    }
    return thread;
  }

  Future<Response> _listMessages(Request request, String tid) async {
    final userId = requireUserId(request);
    final thread = _requireAuthorizedThread(tid, userId);
    final cid = thread['communityId'] as String?;
    final viewer = cid != null ? db.findMemberByUser(cid, userId) : null;

    final cursor = request.url.queryParameters['cursor'];
    final limit =
        int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 30;

    final all =
        List<Map<String, dynamic>>.from(db.chatMessages[tid] ?? const [])
            .where(
              (m) => !db.isBlockedEitherWay(
                userId,
                (m['senderUserId'] as String?) ?? '',
              ),
            )
            .toList()
          ..sort((a, b) {
            final cmp = (b['createdAt'] as String).compareTo(
              a['createdAt'] as String,
            );
            if (cmp != 0) return cmp;
            return (b['id'] as String).compareTo(a['id'] as String);
          });

    final page = paginateByCursor<Map<String, dynamic>>(
      sortedDescItems: all,
      createdAtOf: (m) => DateTime.parse(m['createdAt'] as String),
      idOf: (m) => m['id'] as String,
      cursor: cursor,
      limit: limit,
    );

    return jsonOk({
      'thread': _threadJson(thread, viewerMemberId: viewer?['id'] as String?),
      'items': page.items.reversed.toList(),
      'nextCursor': page.nextCursor,
      'hasMore': page.hasMore,
    });
  }

  Future<Response> _sendMessageRest(Request request, String tid) async {
    final userId = requireUserId(request);
    final thread = _requireAuthorizedThread(tid, userId);
    final body = await readJsonBody(request);

    final msgType = (body['messageType'] as String?) ?? 'text';
    final mediaUrl = (body['mediaUrl'] as String?)?.trim();
    final durationSec = (body['durationSec'] as num?)?.toInt();
    final content = BcuisSanitizer.sanitizePlainText(
      (body['content'] as String?) ?? '',
      maxLength: 1000,
    );
    if (content.isEmpty && (mediaUrl == null || mediaUrl.isEmpty)) {
      throw const ApiException(
        400,
        'EMPTY_MESSAGE',
        'El mensaje no puede estar vacío.',
      );
    }
    if (!messageLimiter.allows(userId)) {
      throw const ApiException(
        429,
        'CHAT_RATE_LIMITED',
        'Envías mensajes muy rápido. Espera un momento.',
      );
    }

    final cid = thread['communityId'] as String?;
    final member = cid != null ? db.findMemberByUser(cid, userId) : null;
    final user = db.requireActiveUser(userId);

    final saved = await db.transaction(() {
      final entry = {
        'id': 'msg_${_uuid.v4().substring(0, 12)}',
        'threadId': tid,
        'senderUserId': userId,
        'senderMemberId': member?['id'],
        'senderName': member != null ? member['nickname'] : user['globalName'],
        'senderAvatarColor': member != null
            ? (member['avatarColor'] ?? '#6C5CE7')
            : (user['avatarColor'] ?? '#6C5CE7'),
        'senderAvatarCharacter': member != null
            ? (member['avatarCharacter'] ??
                  user['avatarCharacter'] ??
                  'kitsune')
            : (user['avatarCharacter'] ?? 'kitsune'),
        'senderFrameId': user['equippedFrameId'],
        'bubbleId': user['equippedBubbleId'],
        'messageType':
            const {'text', 'sticker', 'image', 'voice_note'}.contains(msgType)
            ? msgType
            : 'text',
        'content': content.isEmpty
            ? (msgType == 'voice_note' ? '🎤 Nota de voz' : '📷 Imagen')
            : content,
        'mediaUrl': mediaUrl,
        'durationSec': durationSec,
        'replyToMessageId': body['replyToMessageId'],
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.chatMessages.putIfAbsent(tid, () => []).add(entry);
      if (member != null) db.awardRep(member, 1);
      return entry;
    });

    wsHub.broadcastToThread(tid, {
      'type': 'chat.message',
      'threadId': tid,
      'message': saved,
    });

    return jsonOk({'message': saved}, statusCode: 201);
  }
}
