import 'dart:async';
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/security.dart';
import '../../data/database.dart';
import 'chat_message_limiter.dart';

class _ClientConn {
  _ClientConn({
    required this.connId,
    required this.userId,
    required this.channel,
  });

  final String connId;
  final String userId;
  final WebSocketChannel channel;
  final Set<String> joinedThreads = {};

  void send(Map<String, dynamic> event) {
    try {
      channel.sink.add(jsonEncode(event));
    } catch (_) {}
  }
}

class _VoiceSeat {
  _VoiceSeat({
    required this.userId,
    required this.displayName,
    required this.avatarColor,
    required this.isMuted,
  });

  final String userId;
  final String displayName;
  final String avatarColor;
  bool isMuted;

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'displayName': displayName,
    'avatarColor': avatarColor,
    'isMuted': isMuted,
  };
}

/// Native WebSocket Real-Time Gateway:
/// - Room routing by `thread_id`
/// - Message persistence + explicit `chat.ack` confirmation
/// - Typing indicators
/// - Authoritative Screening Room sync (`play`, `pause`, `seek`, `set_media`, `start`, `stop`)
/// - Live Voice Seats roster & WebRTC signaling relay (`rtc.signal`)
/// - Real-Time Community Broadcast delivery
class WsHub {
  WsHub(this.db, this.security, this.messageLimiter);

  final AppDatabase db;
  final SecurityService security;
  final ChatMessageLimiter messageLimiter;
  final Uuid _uuid = const Uuid();

  final Map<String, _ClientConn> _connections = {};
  final Map<String, Set<String>> _threadRooms = {}; // threadId -> Set<connId>
  final Map<String, Map<String, _VoiceSeat>> _voiceSeats =
      {}; // threadId -> {userId: seat}

  Handler get handler {
    return (Request request) {
      final token =
          request.url.queryParameters['token'] ??
          (request.headers['authorization']?.replaceFirst('Bearer ', '') ?? '');
      final payload = security.verifyToken(token, expectedType: 'access');
      if (payload == null || payload['sub'] is! String) {
        return Response(401, body: 'Unauthorized WebSocket token');
      }
      final userId = payload['sub'] as String;
      if (db.users[userId] == null || db.users[userId]!['isDeleted'] == true) {
        return Response(401, body: 'Account not found');
      }

      return webSocketHandler((WebSocketChannel channel, String? protocol) {
        final connId = 'ws_${_uuid.v4().substring(0, 10)}';
        final conn = _ClientConn(
          connId: connId,
          userId: userId,
          channel: channel,
        );
        _connections[connId] = conn;

        conn.send({
          'type': 'connected',
          'connId': connId,
          'serverTime': DateTime.now().toUtc().toIso8601String(),
        });

        channel.stream.listen(
          (raw) => _onMessage(conn, raw),
          onDone: () => _onDisconnect(conn),
          onError: (_) => _onDisconnect(conn),
        );
      })(request);
    };
  }

  List<Map<String, dynamic>> getVoiceRoster(String threadId) {
    final map = _voiceSeats[threadId];
    if (map == null) return const [];
    return map.values.map((s) => s.toJson()).toList();
  }

  /// Computes live synchronized playback position using server authoritative timestamp.
  Map<String, dynamic> liveScreeningState(Map<String, dynamic> thread) {
    final sc = Map<String, dynamic>.from(
      (thread['screening'] as Map?) ?? const {},
    );
    final active = sc['active'] == true;
    final isPlaying = sc['isPlaying'] == true;
    var pos = (sc['positionSec'] as num?)?.toDouble() ?? 0.0;
    final updatedStr = sc['updatedAt'] as String?;
    if (active && isPlaying && updatedStr != null) {
      final updatedAt = DateTime.tryParse(updatedStr);
      if (updatedAt != null) {
        final elapsed =
            DateTime.now().toUtc().difference(updatedAt).inMilliseconds /
            1000.0;
        if (elapsed > 0) pos += elapsed;
      }
    }
    return {
      'active': active,
      'videoTitle': sc['videoTitle'],
      'videoUrl': sc['videoUrl'],
      'isPlaying': isPlaying,
      'positionSec': double.parse(pos.toStringAsFixed(2)),
      'serverTime': DateTime.now().toUtc().toIso8601String(),
    };
  }

  void broadcastToThread(
    String threadId,
    Map<String, dynamic> event, {
    String? excludeConnId,
  }) {
    final members = _threadRooms[threadId];
    if (members == null) return;
    for (final cid in members.toList()) {
      if (cid == excludeConnId) continue;
      _connections[cid]?.send(event);
    }
  }

  void broadcastToCommunity(String communityId, Map<String, dynamic> event) {
    final memberUserIds = db.communityMembers.values
        .where(
          (m) =>
              m['communityId'] == communityId &&
              m['leftAt'] == null &&
              m['isBanned'] != true,
        )
        .map((m) => m['globalUserId'] as String)
        .toSet();

    for (final conn in _connections.values) {
      if (memberUserIds.contains(conn.userId)) {
        conn.send(event);
      }
    }
  }

  Future<void> _onMessage(_ClientConn conn, dynamic raw) async {
    if (raw is! String) return;
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      conn.send({
        'type': 'error',
        'code': 'BAD_JSON',
        'message': 'Frame JSON inválido',
      });
      return;
    }

    final type = msg['type'] as String? ?? '';
    switch (type) {
      case 'ping':
        conn.send({
          'type': 'pong',
          'serverTime': DateTime.now().toUtc().toIso8601String(),
        });
        break;
      case 'room.join':
        _handleRoomJoin(conn, msg);
        break;
      case 'room.leave':
        _handleRoomLeave(conn, msg);
        break;
      case 'chat.send':
        await _handleChatSend(conn, msg);
        break;
      case 'chat.typing':
        _handleTyping(conn, msg);
        break;
      case 'screening.control':
        await _handleScreeningControl(conn, msg);
        break;
      case 'voice.join':
        _handleVoiceJoin(conn, msg);
        break;
      case 'voice.leave':
        _handleVoiceLeave(conn, msg);
        break;
      case 'voice.mute':
        _handleVoiceMute(conn, msg);
        break;
      case 'rtc.signal':
        _handleRtcSignal(conn, msg);
        break;
      default:
        conn.send({
          'type': 'error',
          'code': 'UNKNOWN_EVENT',
          'message': 'Evento no soportado: $type',
        });
    }
  }

  Map<String, dynamic>? _authorizeThread(_ClientConn conn, String threadId) {
    final thread = db.chatThreads[threadId];
    if (thread == null) {
      conn.send({
        'type': 'error',
        'code': 'THREAD_NOT_FOUND',
        'message': 'Chat no encontrado',
      });
      return null;
    }
    final cid = thread['communityId'] as String?;
    if (cid != null) {
      final member = db.findMemberByUser(cid, conn.userId);
      if (member == null || member['isBanned'] == true) {
        conn.send({
          'type': 'error',
          'code': 'FORBIDDEN',
          'message': 'Sin acceso a esta comunidad',
        });
        return null;
      }
      if (thread['threadType'] == 'private') {
        final participants = (thread['participants'] as Map?) ?? const {};
        final status = participants[member['id']];
        if (status != 'accepted') {
          conn.send({
            'type': 'error',
            'code': 'PRIVATE_CHAT_FORBIDDEN',
            'message': 'No eres participante aceptado de este chat privado.',
          });
          return null;
        }
      }
    }
    return thread;
  }

  void _handleRoomJoin(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    final thread = _authorizeThread(conn, threadId);
    if (thread == null) return;

    conn.joinedThreads.add(threadId);
    _threadRooms.putIfAbsent(threadId, () => <String>{}).add(conn.connId);

    conn.send({
      'type': 'room.joined',
      'threadId': threadId,
      'onlineCount': _threadRooms[threadId]?.length ?? 1,
      'screening': liveScreeningState(thread),
      'voiceRoster': getVoiceRoster(threadId),
    });
  }

  void _handleRoomLeave(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    conn.joinedThreads.remove(threadId);
    _threadRooms[threadId]?.remove(conn.connId);
    _removeVoiceSeat(threadId, conn.userId);
  }

  Future<void> _handleChatSend(
    _ClientConn conn,
    Map<String, dynamic> msg,
  ) async {
    final threadId = msg['threadId'] as String? ?? '';
    final clientMsgId = msg['clientMsgId'] as String? ?? '';
    final thread = _authorizeThread(conn, threadId);
    if (thread == null) return;

    final msgType = (msg['messageType'] as String?) ?? 'text';
    final mediaUrl = (msg['mediaUrl'] as String?)?.trim();
    final durationSec = (msg['durationSec'] as num?)?.toInt();
    final content = BcuisSanitizer.sanitizePlainText(
      (msg['content'] as String?) ?? '',
      maxLength: 1000,
    );
    if (content.isEmpty && (mediaUrl == null || mediaUrl.isEmpty)) return;
    if (!conn.joinedThreads.contains(threadId)) {
      conn.send({
        'type': 'error',
        'code': 'ROOM_NOT_JOINED',
        'message': 'Entra en la sala antes de enviar mensajes.',
      });
      return;
    }
    if (!messageLimiter.allows(conn.userId)) {
      conn.send({
        'type': 'error',
        'code': 'CHAT_RATE_LIMITED',
        'message': 'Envías mensajes muy rápido. Espera un momento.',
      });
      return;
    }

    final cid = thread['communityId'] as String?;
    final member = cid != null ? db.findMemberByUser(cid, conn.userId) : null;
    final user = db.users[conn.userId]!;

    final saved = await db.transaction(() {
      final entry = {
        'id': 'msg_${_uuid.v4().substring(0, 12)}',
        'threadId': threadId,
        'senderUserId': conn.userId,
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
        'replyToMessageId': msg['replyToMessageId'],
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.chatMessages.putIfAbsent(threadId, () => []).add(entry);
      if (member != null) {
        db.awardRep(member, 1);
      }
      return entry;
    });

    // Explicit delivery ACK to sender
    conn.send({
      'type': 'chat.ack',
      'clientMsgId': clientMsgId,
      'messageId': saved['id'],
      'threadId': threadId,
      'createdAt': saved['createdAt'],
    });

    // Broadcast to entire thread room
    broadcastToThread(threadId, {
      'type': 'chat.message',
      'threadId': threadId,
      'message': saved,
    });
  }

  void _handleTyping(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    final thread = _authorizeThread(conn, threadId);
    if (thread == null) return;
    final cid = thread['communityId'] as String?;
    final member = cid != null ? db.findMemberByUser(cid, conn.userId) : null;
    final user = db.users[conn.userId]!;

    broadcastToThread(threadId, {
      'type': 'chat.typing',
      'threadId': threadId,
      'displayName': member != null ? member['nickname'] : user['globalName'],
      'isTyping': msg['isTyping'] == true,
    }, excludeConnId: conn.connId);
  }

  Future<void> _handleScreeningControl(
    _ClientConn conn,
    Map<String, dynamic> msg,
  ) async {
    final threadId = msg['threadId'] as String? ?? '';
    final thread = _authorizeThread(conn, threadId);
    if (thread == null) return;

    final action = (msg['action'] as String?) ?? '';
    final now = DateTime.now().toUtc();

    await db.transaction(() {
      final sc = Map<String, dynamic>.from(
        (thread['screening'] as Map?) ?? const {},
      );
      final live = liveScreeningState(thread);
      final currentPos = (live['positionSec'] as num).toDouble();

      switch (action) {
        case 'start':
          sc['active'] = true;
          sc['videoTitle'] = BcuisSanitizer.sanitizePlainText(
            (msg['videoTitle'] as String?) ??
                (sc['videoTitle'] as String?) ??
                'Sala de Proyección en Vivo',
            maxLength: 100,
          );
          sc['videoUrl'] =
              (msg['videoUrl'] as String?) ??
              sc['videoUrl'] ??
              'https://www.youtube.com/watch?v=dQw4w9WgXcQ';
          sc['isPlaying'] = true;
          sc['positionSec'] = (msg['positionSec'] as num?)?.toDouble() ?? 0.0;
          break;
        case 'play':
          sc['active'] = true;
          sc['isPlaying'] = true;
          sc['positionSec'] =
              (msg['positionSec'] as num?)?.toDouble() ?? currentPos;
          break;
        case 'pause':
          sc['isPlaying'] = false;
          sc['positionSec'] =
              (msg['positionSec'] as num?)?.toDouble() ?? currentPos;
          break;
        case 'seek':
          sc['positionSec'] = ((msg['positionSec'] as num?)?.toDouble() ?? 0.0)
              .clamp(0.0, 36000.0);
          break;
        case 'set_media':
          sc['active'] = true;
          sc['videoTitle'] = BcuisSanitizer.sanitizePlainText(
            (msg['videoTitle'] as String?) ?? 'Video sincronizado',
            maxLength: 100,
          );
          sc['videoUrl'] = (msg['videoUrl'] as String?) ?? '';
          sc['isPlaying'] = true;
          sc['positionSec'] = 0.0;
          break;
        case 'stop':
          sc['active'] = false;
          sc['isPlaying'] = false;
          sc['positionSec'] = 0.0;
          break;
      }
      sc['updatedAt'] = now.toIso8601String();
      thread['screening'] = sc;
    });

    broadcastToThread(threadId, {
      'type': 'screening.state',
      'threadId': threadId,
      'screening': liveScreeningState(thread),
    });
  }

  void _handleVoiceJoin(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    final thread = _authorizeThread(conn, threadId);
    if (thread == null) return;

    final cid = thread['communityId'] as String?;
    final member = cid != null ? db.findMemberByUser(cid, conn.userId) : null;
    final user = db.users[conn.userId]!;

    final seat = _VoiceSeat(
      userId: conn.userId,
      displayName:
          (member != null ? member['nickname'] : user['globalName']) as String,
      avatarColor:
          (member != null
                  ? (member['avatarColor'] ?? '#6C5CE7')
                  : (user['avatarColor'] ?? '#6C5CE7'))
              as String,
      isMuted: msg['isMuted'] == true,
    );

    _voiceSeats.putIfAbsent(threadId, () => {})[conn.userId] = seat;
    broadcastToThread(threadId, {
      'type': 'voice.roster',
      'threadId': threadId,
      'voiceRoster': getVoiceRoster(threadId),
    });
  }

  void _handleVoiceLeave(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    _removeVoiceSeat(threadId, conn.userId);
  }

  void _handleVoiceMute(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    final seat = _voiceSeats[threadId]?[conn.userId];
    if (seat == null) return;
    seat.isMuted = msg['isMuted'] == true;
    broadcastToThread(threadId, {
      'type': 'voice.roster',
      'threadId': threadId,
      'voiceRoster': getVoiceRoster(threadId),
    });
  }

  void _handleRtcSignal(_ClientConn conn, Map<String, dynamic> msg) {
    final threadId = msg['threadId'] as String? ?? '';
    if (_authorizeThread(conn, threadId) == null) return;
    broadcastToThread(threadId, {
      'type': 'rtc.signal',
      'threadId': threadId,
      'fromUserId': conn.userId,
      'targetUserId': msg['targetUserId'],
      'signal': msg['signal'],
    }, excludeConnId: conn.connId);
  }

  void _removeVoiceSeat(String threadId, String userId) {
    final map = _voiceSeats[threadId];
    if (map == null || !map.containsKey(userId)) return;
    map.remove(userId);
    broadcastToThread(threadId, {
      'type': 'voice.roster',
      'threadId': threadId,
      'voiceRoster': getVoiceRoster(threadId),
    });
  }

  void _onDisconnect(_ClientConn conn) {
    _connections.remove(conn.connId);
    for (final tid in conn.joinedThreads.toList()) {
      _threadRooms[tid]?.remove(conn.connId);
      _removeVoiceSeat(tid, conn.userId);
    }
  }
}
