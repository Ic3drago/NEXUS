import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:reamino_backend/app.dart';
import 'package:reamino_backend/config/env.dart';
import 'package:reamino_backend/modules/realtime/chat_message_limiter.dart';
import 'package:reamino_backend/core/middleware.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  late HttpServer server;
  late Directory tempDir;
  late String baseUrl;
  late String wsBaseUrl;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('reamino_test_');
    final config = EnvConfig(
      host: '127.0.0.1',
      port: 0,
      jwtSecret: 'test_secret_key_for_integration',
      dataDir: tempDir.path,
      authRateLimitPerMinute: 100,
    );
    final app = await ReAminoBackendApp.bootstrap(config);
    server = await shelf_io.serve(
      app.buildHandler(enableRequestLogs: false),
      '127.0.0.1',
      0,
    );
    baseUrl = 'http://127.0.0.1:${server.port}';
    wsBaseUrl = 'ws://127.0.0.1:${server.port}';
  });

  tearDownAll(() async {
    await server.close(force: true);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> loginToken(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/login'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    expect(res.statusCode, 200);
    return (jsonDecode(res.body) as Map<String, dynamic>)['accessToken']
        as String;
  }

  test('1. Health & Auth Register + Refresh flow', () async {
    final health = await http.get(Uri.parse('$baseUrl/health'));
    expect(health.statusCode, 200);
    expect((jsonDecode(health.body) as Map)['status'], 'ok');
    expect(
      (jsonDecode(health.body) as Map)['databaseMode'],
      'local_atomic_json',
    );

    final reg = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/register'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'email': 'nuevo@reamino.test',
        'password': 'Password123!',
        'globalName': 'Tester Senior',
      }),
    );
    expect(reg.statusCode, 201);
    final regJson = jsonDecode(reg.body) as Map<String, dynamic>;
    expect(regJson['accessToken'], isNotEmpty);
    expect(regJson['refreshToken'], isNotEmpty);
    expect((regJson['user'] as Map)['coinBalance'], 150);

    final ref = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/refresh'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'refreshToken': regJson['refreshToken']}),
    );
    expect(ref.statusCode, 200);
  });

  test('2. Strict Multi-Tenant Profile Isolation & No Email Leak', () async {
    final leaderToken = await loginToken('lider@reamino.app', 'ReAmino2026!');

    // Akira is owner in comm_anime_es, regular member with different nickname in comm_arte_oc
    final animeMe = await http.get(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/members/me'),
      headers: {'authorization': 'Bearer $leaderToken'},
    );
    final artMe = await http.get(
      Uri.parse('$baseUrl/api/v1/communities/comm_arte_oc/members/me'),
      headers: {'authorization': 'Bearer $leaderToken'},
    );
    expect(animeMe.statusCode, 200);
    expect(artMe.statusCode, 200);

    final pAnime =
        (jsonDecode(animeMe.body) as Map)['profile'] as Map<String, dynamic>;
    final pArt =
        (jsonDecode(artMe.body) as Map)['profile'] as Map<String, dynamic>;

    expect(pAnime['role'], 'owner');
    expect(pArt['role'], 'member');
    expect(pAnime['nickname'], isNot(equals(pArt['nickname'])));
    // Non-negotiable security rule: NEVER leak email or global balance in community member profiles!
    expect(pAnime.containsKey('email'), isFalse);
    expect(pAnime.containsKey('coinBalance'), isFalse);
    expect(pAnime.containsKey('passwordHash'), isFalse);

    // Non-member accessing comm_rol_fantasia feed must get 403
    final forbidden = await http.get(
      Uri.parse('$baseUrl/api/v1/communities/comm_rol_fantasia/feed'),
      headers: {'authorization': 'Bearer $leaderToken'},
    );
    expect(forbidden.statusCode, 403);
  });

  test(
    '3. [BCUIS] Anti-XSS Sanitization, Cursor Pagination & .md Export',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      final create = await http.post(
        Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/posts'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'postType': 'blog',
          'title': 'Blog de Prueba <script>alert(1)</script>',
          'bodyBcuis':
              '[BC] Título Seguro\n<script>evil()</script>Texto limpio',
          'tags': ['Test'],
        }),
      );
      expect(create.statusCode, 201);
      final post =
          (jsonDecode(create.body) as Map)['post'] as Map<String, dynamic>;
      expect(post['title'].toString().contains('<script>'), isFalse);
      expect(post['bodyBcuis'].toString().contains('<script>'), isFalse);
      expect(post['bodyBcuis'].toString().contains('[BC]'), isTrue);

      // Export .md
      final exportRes = await http.get(
        Uri.parse(
          '$baseUrl/api/v1/communities/comm_anime_es/posts/${post['id']}/export.md',
        ),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(exportRes.statusCode, 200);
      final md = (jsonDecode(exportRes.body) as Map)['markdown'] as String;
      expect(md, contains('# Blog de Prueba'));
      expect(md, contains('**Título Seguro**'));

      // Cursor pagination with limit=2 across pages with zero duplicates
      final page1Res = await http.get(
        Uri.parse(
          '$baseUrl/api/v1/communities/comm_anime_es/feed?tab=latest&limit=2',
        ),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(page1Res.statusCode, 200);
      final page1 = jsonDecode(page1Res.body) as Map<String, dynamic>;
      final ids1 = (page1['items'] as List)
          .map((e) => (e as Map)['id'])
          .toSet();
      expect(ids1.length, 2);
      expect(page1['hasMore'], isTrue);
      expect(page1['nextCursor'], isNotNull);

      final page2Res = await http.get(
        Uri.parse(
          '$baseUrl/api/v1/communities/comm_anime_es/feed?tab=latest&limit=2&cursor=${page1['nextCursor']}',
        ),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(page2Res.statusCode, 200);
      final page2 = jsonDecode(page2Res.body) as Map<String, dynamic>;
      final ids2 = (page2['items'] as List)
          .map((e) => (e as Map)['id'])
          .toSet();
      expect(ids1.intersection(ids2), isEmpty);
    },
  );

  test('4. Idempotent Daily Check-In & ACID Wallet Props Transfer', () async {
    final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

    // First Check-In succeeds
    final ci1 = await http.post(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/checkin'),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(ci1.statusCode, 200);
    final d1 = jsonDecode(ci1.body) as Map<String, dynamic>;
    expect(d1['alreadyCheckedIn'], isFalse);
    expect((d1['repAwarded'] as int) > 0, isTrue);

    // Second Check-In same day is idempotent
    final ci2 = await http.post(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/checkin'),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(ci2.statusCode, 200);
    final d2 = jsonDecode(ci2.body) as Map<String, dynamic>;
    expect(d2['alreadyCheckedIn'], isTrue);
    expect(d2['repAwarded'], 0);

    // ACID Props transfer
    final beforeBal = d2['coinBalance'] as int;
    final propsOk = await http.post(
      Uri.parse(
        '$baseUrl/api/v1/communities/comm_anime_es/posts/post_blog_frieren/props',
      ),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode({'amount': 15}),
    );
    expect(propsOk.statusCode, 200);
    final propsData = jsonDecode(propsOk.body) as Map<String, dynamic>;
    expect(propsData['coinBalance'], beforeBal - 15);

    // Reject insufficient funds with 402
    final propsFail = await http.post(
      Uri.parse(
        '$baseUrl/api/v1/communities/comm_anime_es/posts/post_blog_frieren/props',
      ),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode({'amount': 500}),
    );
    expect(propsFail.statusCode, 402);
  });

  test('5. Real-Time WebSocket Chat ACK + Screening Room Sync', () async {
    final token = await loginToken('lider@reamino.app', 'ReAmino2026!');
    final avatarUpdate = await http.patch(
      Uri.parse('$baseUrl/api/v1/auth/preferences'),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode({'avatarCharacter': 'lunar_guardian'}),
    );
    expect(avatarUpdate.statusCode, 200);
    final channel = WebSocketChannel.connect(
      Uri.parse('$wsBaseUrl/ws?token=$token'),
    );

    final events = <Map<String, dynamic>>[];
    final ackCompleter = Completer<Map<String, dynamic>>();
    final messageCompleter = Completer<Map<String, dynamic>>();
    final screenCompleter = Completer<Map<String, dynamic>>();

    final sub = channel.stream.listen((raw) {
      final ev = jsonDecode(raw as String) as Map<String, dynamic>;
      events.add(ev);
      if (ev['type'] == 'chat.ack' && !ackCompleter.isCompleted) {
        ackCompleter.complete(ev);
      }
      if (ev['type'] == 'chat.message' && !messageCompleter.isCompleted) {
        messageCompleter.complete(ev);
      }
      if (ev['type'] == 'screening.state' && !screenCompleter.isCompleted) {
        screenCompleter.complete(ev);
      }
    });

    channel.sink.add(
      jsonEncode({'type': 'room.join', 'threadId': 'thread_anime_screening'}),
    );

    channel.sink.add(
      jsonEncode({
        'type': 'chat.send',
        'threadId': 'thread_anime_screening',
        'clientMsgId': 'local_999',
        'content': 'Hola desde WebSocket en tiempo real!',
      }),
    );

    final ack = await ackCompleter.future.timeout(const Duration(seconds: 5));
    expect(ack['clientMsgId'], 'local_999');
    expect(ack['messageId'], isNotEmpty);
    final chatEvent = await messageCompleter.future.timeout(
      const Duration(seconds: 5),
    );
    expect(
      (chatEvent['message'] as Map)['senderAvatarCharacter'],
      'lunar_guardian',
    );

    channel.sink.add(
      jsonEncode({
        'type': 'screening.control',
        'threadId': 'thread_anime_screening',
        'action': 'pause',
        'positionSec': 123.5,
      }),
    );

    final screen = await screenCompleter.future.timeout(
      const Duration(seconds: 5),
    );
    expect((screen['screening'] as Map)['isPlaying'], isFalse);
    expect((screen['screening'] as Map)['positionSec'], 123.5);

    await sub.cancel();
    await channel.sink.close();
  });

  test('6. ACM RBAC Authorization & Immutable Mod Logs', () async {
    final memberToken = await loginToken('usuario@reamino.app', 'ReAmino2026!');
    final leaderToken = await loginToken('lider@reamino.app', 'ReAmino2026!');

    // Member cannot execute ACM actions
    final denied = await http.post(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/acm/actions'),
      headers: {
        'authorization': 'Bearer $memberToken',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'actionType': 'approve_wiki',
        'targetType': 'post',
        'targetId': 'post_wiki_pending',
      }),
    );
    expect(denied.statusCode, 403);

    // Leader approves pending wiki into Golden Catalog
    final ok = await http.post(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/acm/actions'),
      headers: {
        'authorization': 'Bearer $leaderToken',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'actionType': 'approve_wiki',
        'targetType': 'post',
        'targetId': 'post_wiki_pending',
        'reason': 'Ficha completa aprobada para el Catálogo Dorado',
      }),
    );
    expect(ok.statusCode, 200);

    // Verify audit log persisted
    final logsRes = await http.get(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/acm/logs'),
      headers: {'authorization': 'Bearer $leaderToken'},
    );
    expect(logsRes.statusCode, 200);
    final logs = (jsonDecode(logsRes.body) as Map)['logs'] as List;
    expect(logs.any((l) => (l as Map)['actionType'] == 'approve_wiki'), isTrue);
  });

  test(
    '7. Quizzes: Anti-cheat Play Projection, Server Scoring & Leaderboard',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      // Fetch quiz to play: MUST NOT expose correctIndex!
      final playRes = await http.get(
        Uri.parse(
          '$baseUrl/api/v1/communities/comm_anime_es/quizzes/quiz_frieren_01',
        ),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(playRes.statusCode, 200);
      final quiz =
          (jsonDecode(playRes.body) as Map)['quiz'] as Map<String, dynamic>;
      final questions = quiz['questions'] as List;
      expect(questions.length, 3);
      expect((questions.first as Map).containsKey('correctIndex'), isFalse);

      // Submit all correct answers
      final subRes = await http.post(
        Uri.parse(
          '$baseUrl/api/v1/communities/comm_anime_es/quizzes/quiz_frieren_01/submit',
        ),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'answers': [0, 1, 1],
          'elapsedMs': 6000,
        }),
      );
      expect(subRes.statusCode, 200);
      final subJson = jsonDecode(subRes.body) as Map<String, dynamic>;
      expect((subJson['attempt'] as Map)['correctCount'], 3);
      expect(((subJson['attempt'] as Map)['score'] as int) >= 300, isTrue);
      expect((subJson['leaderboard'] as List).isNotEmpty, isTrue);
    },
  );

  test('8. Shared Folder: Create Album, Upload Media & Like', () async {
    final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

    final albRes = await http.post(
      Uri.parse(
        '$baseUrl/api/v1/communities/comm_anime_es/shared-folder/albums',
      ),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'title': 'Capturas Test',
        'description': 'Álbum de prueba',
      }),
    );
    expect(albRes.statusCode, 201);
    final albumId =
        ((jsonDecode(albRes.body) as Map)['album'] as Map)['id'] as String;

    final itemRes = await http.post(
      Uri.parse(
        '$baseUrl/api/v1/communities/comm_anime_es/shared-folder/items',
      ),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'albumId': albumId,
        'title': 'Foto de Prueba',
        'imageUrl': '/media/sample.png',
      }),
    );
    expect(itemRes.statusCode, 201);
    final itemId =
        ((jsonDecode(itemRes.body) as Map)['item'] as Map)['id'] as String;

    final likeRes = await http.post(
      Uri.parse(
        '$baseUrl/api/v1/communities/comm_anime_es/shared-folder/items/$itemId/like',
      ),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(likeRes.statusCode, 200);
    expect((jsonDecode(likeRes.body) as Map)['likesCount'], 1);
  });

  test(
    '9. Private Chats 1-on-1 Invitations, Access Control & Voice Note',
    () async {
      final leaderToken = await loginToken('lider@reamino.app', 'ReAmino2026!');
      final memberToken = await loginToken(
        'usuario@reamino.app',
        'ReAmino2026!',
      );

      // Member is invited to dm_seed_invite_01 -> reading messages BEFORE accepting must return 403!
      final blocked = await http.get(
        Uri.parse('$baseUrl/api/v1/chats/dm_seed_invite_01/messages'),
        headers: {'authorization': 'Bearer $memberToken'},
      );
      expect(blocked.statusCode, 403);

      // Accept invitation
      final accept = await http.post(
        Uri.parse('$baseUrl/api/v1/chats/dm_seed_invite_01/invitation/respond'),
        headers: {
          'authorization': 'Bearer $memberToken',
          'content-type': 'application/json',
        },
        body: jsonEncode({'action': 'accept'}),
      );
      expect(accept.statusCode, 200);
      expect((jsonDecode(accept.body) as Map)['status'], 'accepted');

      // Now member can send a voice_note!
      final voiceRes = await http.post(
        Uri.parse('$baseUrl/api/v1/chats/dm_seed_invite_01/messages'),
        headers: {
          'authorization': 'Bearer $memberToken',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'messageType': 'voice_note',
          'content': '🎤 Audio de prueba',
          'durationSec': 9,
        }),
      );
      expect(voiceRes.statusCode, 201);
      expect(
        ((jsonDecode(voiceRes.body) as Map)['message'] as Map)['durationSec'],
        9,
      );

      // Leader starts a brand new DM with Kaito
      final newDm = await http.post(
        Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/chats/private'),
        headers: {
          'authorization': 'Bearer $leaderToken',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'participantMemberIds': ['mem_kaito_anime'],
        }),
      );
      expect(newDm.statusCode, 201);
    },
  );

  test(
    '10. Cosmetics Store ACID Purchase, Equip & VIP Fan Club Subscription',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      final buyRes = await http.post(
        Uri.parse('$baseUrl/api/v1/store/purchase'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'itemId': 'frame_neon'}),
      );
      expect(buyRes.statusCode, 200);
      final buyData = jsonDecode(buyRes.body) as Map<String, dynamic>;
      expect(buyData['equippedFrameId'], 'frame_neon');

      // Subscribe to Akira's VIP Fan Club
      final vipRes = await http.post(
        Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/vip/subscribe'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'clubId': 'club_akira_vip'}),
      );
      expect(vipRes.statusCode, 201);
      final vipData = jsonDecode(vipRes.body) as Map<String, dynamic>;
      final titles = ((vipData['profile'] as Map)['titles'] as List);
      expect(titles.any((t) => (t as Map)['label'] == '⭐ VIP Fan'), isTrue);
    },
  );

  test(
    '11. Refresh Token Rotation & Session Revocation (logout-all)',
    () async {
      final loginRes = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/login'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'email': 'usuario@reamino.app',
          'password': 'ReAmino2026!',
        }),
      );
      expect(loginRes.statusCode, 200);
      final loginJson = jsonDecode(loginRes.body) as Map<String, dynamic>;
      final access1 = loginJson['accessToken'] as String;
      final refresh1 = loginJson['refreshToken'] as String;

      // Rotate refresh token once -> succeeds
      final rotRes = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'refreshToken': refresh1}),
      );
      expect(rotRes.statusCode, 200);
      final refresh2 =
          (jsonDecode(rotRes.body) as Map)['refreshToken'] as String;

      // Reusing old rotated refresh1 must fail with 401 SESSION_REVOKED
      final reuseFail = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'refreshToken': refresh1}),
      );
      expect(reuseFail.statusCode, 401);

      // Revoke all sessions -> refresh2 must now fail too
      final logoutAll = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/logout-all'),
        headers: {'authorization': 'Bearer $access1'},
      );
      expect(logoutAll.statusCode, 200);

      final afterLogout = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'refreshToken': refresh2}),
      );
      expect(afterLogout.statusCode, 401);
    },
  );

  test(
    '12. Rate-Limiting Middleware emits X-RateLimit headers & enforces 429',
    () async {
      final rlTemp = await Directory.systemTemp.createTemp('reamino_rl_');
      final rlApp = await ReAminoBackendApp.bootstrap(
        EnvConfig(
          host: '127.0.0.1',
          port: 0,
          jwtSecret: 'rl_secret',
          dataDir: rlTemp.path,
          rateLimitPerMinute: 3,
          authRateLimitPerMinute: 2,
        ),
      );
      final rlServer = await shelf_io.serve(
        rlApp.buildHandler(enableRequestLogs: false, enableRateLimit: true),
        '127.0.0.1',
        0,
      );
      final rlBase = 'http://127.0.0.1:${rlServer.port}';

      try {
        final r1 = await http.get(Uri.parse('$rlBase/api/v1/communities'));
        expect(r1.statusCode, 200);
        expect(r1.headers['x-ratelimit-limit'], '3');
        expect(r1.headers['content-type'], contains('application/json'));

        await http.get(Uri.parse('$rlBase/api/v1/communities'));
        await http.get(Uri.parse('$rlBase/api/v1/communities'));
        final r4 = await http.get(Uri.parse('$rlBase/api/v1/communities'));
        expect(r4.statusCode, 429);
        expect(r4.headers['retry-after'], isNotNull);
      } finally {
        await rlServer.close(force: true);
        await rlTemp.delete(recursive: true);
      }
    },
  );

  test(
    '13. Cochabamba Events, Cinema Showtimes RSVP & Official Sponsors',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      final allRes = await http.get(
        Uri.parse('$baseUrl/api/v1/events'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(allRes.statusCode, 200);
      final allJson = jsonDecode(allRes.body) as Map<String, dynamic>;
      expect(allJson['city'], 'Cochabamba, Bolivia');
      expect((allJson['events'] as List).length, greaterThanOrEqualTo(8));
      expect((allJson['sponsors'] as List).length, greaterThanOrEqualTo(4));

      final sponsorRes = await http.get(
        Uri.parse('$baseUrl/api/v1/sponsors'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(sponsorRes.statusCode, 200);
      final localOffers =
          (jsonDecode(sponsorRes.body) as Map)['sponsors'] as List;
      expect(localOffers.length, greaterThanOrEqualTo(4));
      expect(
        localOffers.every(
          (offer) =>
              (offer as Map)['isDemo'] == true && offer['redeemable'] == false,
        ),
        isTrue,
      );

      // Filter cinema halls only
      final cineRes = await http.get(
        Uri.parse('$baseUrl/api/v1/events?category=cine'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(cineRes.statusCode, 200);
      final cineEvents = (jsonDecode(cineRes.body) as Map)['events'] as List;
      expect(cineEvents.every((e) => (e as Map)['category'] == 'cine'), isTrue);

      // RSVP to Prime Cinemas with specific showtime 19:15
      final rsvpRes = await http.post(
        Uri.parse('$baseUrl/api/v1/events/evt_cine_prime_hupermall/rsvp'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'showtime': '19:15'}),
      );
      expect(rsvpRes.statusCode, 200);
      final rsvpJson = jsonDecode(rsvpRes.body) as Map<String, dynamic>;
      expect(rsvpJson['isGoing'], isTrue);
      expect((rsvpJson['event'] as Map)['myShowtime'], '19:15');
    },
  );

  test('14. Global/Latam Anime Events & Community Live Music Rooms', () async {
    final token = await loginToken('lider@reamino.app', 'ReAmino2026!');

    final globalAnime = await http.get(
      Uri.parse('$baseUrl/api/v1/events?region=global&category=anime'),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(globalAnime.statusCode, 200);
    final globalList = (jsonDecode(globalAnime.body) as Map)['events'] as List;
    expect(globalList.length, greaterThanOrEqualTo(3));

    final latamAnime = await http.get(
      Uri.parse('$baseUrl/api/v1/events?region=latam'),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(latamAnime.statusCode, 200);
    expect(
      ((jsonDecode(latamAnime.body) as Map)['events'] as List).length,
      greaterThanOrEqualTo(2),
    );

    // Verify Music Room with playlist inside Anime community
    final chatsRes = await http.get(
      Uri.parse('$baseUrl/api/v1/communities/comm_anime_es/chats'),
      headers: {'authorization': 'Bearer $token'},
    );
    expect(chatsRes.statusCode, 200);
    final threads = (jsonDecode(chatsRes.body) as Map)['threads'] as List;
    final musicRoom =
        threads.firstWhere((t) => (t as Map)['roomMode'] == 'music') as Map;
    expect((musicRoom['playlist'] as List).length, greaterThanOrEqualTo(3));
    expect((musicRoom['screening'] as Map)['active'], isTrue);
  });

  test('Chat message throttling and production configuration guard', () {
    final limiter = ChatMessageLimiter(
      maxMessages: 2,
      window: const Duration(seconds: 10),
    );
    final now = DateTime.utc(2026, 11, 24);
    expect(limiter.allows('user-a', now: now), isTrue);
    expect(limiter.allows('user-a', now: now), isTrue);
    expect(limiter.allows('user-a', now: now), isFalse);
    expect(limiter.allows('user-b', now: now), isTrue);
    expect(
      limiter.allows('user-a', now: now.add(const Duration(seconds: 11))),
      isTrue,
    );

    final unsafeProduction = EnvConfig(
      host: '127.0.0.1',
      port: 8080,
      jwtSecret: 'development_secret',
      dataDir: 'unused',
      environment: 'production',
      allowedOrigins: const ['https://nexus.example'],
    );
    expect(unsafeProduction.validate, throwsStateError);
  });

  test('CORS only accepts configured production origins', () async {
    final handler = corsMiddleware(
      allowedOrigins: const ['https://nexus.example'],
    )((_) async => Response.ok('ok'));
    final allowed = await handler(
      Request(
        'GET',
        Uri.parse('https://api.nexus.example/health'),
        headers: const {'origin': 'https://nexus.example'},
      ),
    );
    expect(allowed.statusCode, 200);
    expect(
      allowed.headers['access-control-allow-origin'],
      'https://nexus.example',
    );
    expect(allowed.headers['x-content-type-options'], 'nosniff');

    final denied = await handler(
      Request(
        'GET',
        Uri.parse('https://api.nexus.example/health'),
        headers: const {'origin': 'https://attacker.example'},
      ),
    );
    expect(denied.statusCode, 403);
    expect(denied.headers['access-control-allow-origin'], isNull);
  });

  test(
    '15. Onboarding Preferences (Character, Interests, Location) & Smart Recommendations',
    () async {
      final reg = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/register'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'email': 'onboard@reamino.test',
          'password': 'Password123!',
          'globalName': 'Mika Tester',
        }),
      );
      expect(reg.statusCode, 201);
      final regJson = jsonDecode(reg.body) as Map<String, dynamic>;
      expect((regJson['user'] as Map)['onboardingCompleted'], isFalse);
      final token = regJson['accessToken'] as String;

      final prefRes = await http.patch(
        Uri.parse('$baseUrl/api/v1/auth/preferences'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'avatarCharacter': 'lunar_guardian',
          'interests': ['Anime & Manga', 'Tecnología & Dev'],
          'city': 'Buenos Aires',
          'country': 'Argentina',
          'region': 'latam',
          'onboardingCompleted': true,
        }),
      );
      expect(prefRes.statusCode, 200);
      final updatedUser =
          (jsonDecode(prefRes.body) as Map)['user'] as Map<String, dynamic>;
      expect(updatedUser['avatarCharacter'], 'lunar_guardian');
      expect(updatedUser['onboardingCompleted'], isTrue);
      expect(updatedUser['city'], 'Buenos Aires');

      final evRes = await http.get(
        Uri.parse('$baseUrl/api/v1/events'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(evRes.statusCode, 200);
      final evJson = jsonDecode(evRes.body) as Map<String, dynamic>;
      expect((evJson['userLocation'] as Map)['city'], 'Buenos Aires');
      expect((evJson['nearbyEvents'] as List).isNotEmpty, isTrue);
      expect((evJson['recommendedGlobalEvents'] as List).isNotEmpty, isTrue);

      final localOffers = await http.get(
        Uri.parse('$baseUrl/api/v1/sponsors'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(localOffers.statusCode, 200);
      expect(
        ((jsonDecode(localOffers.body) as Map)['sponsors'] as List),
        isEmpty,
      );
    },
  );

  test(
    '16. Premium Subscription Payment Gateway (QR Bolivia / Card) & Perks Unlock',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      final plansRes = await http.get(
        Uri.parse('$baseUrl/api/v1/billing/plans'),
      );
      expect(plansRes.statusCode, 200);
      expect(((jsonDecode(plansRes.body) as Map)['plans'] as List).length, 3);

      final subRes = await http.post(
        Uri.parse('$baseUrl/api/v1/billing/subscribe'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'planId': 'annual', 'paymentMethod': 'qr_bolivia'}),
      );
      expect(subRes.statusCode, 201);
      final subJson = jsonDecode(subRes.body) as Map<String, dynamic>;
      final user = subJson['user'] as Map<String, dynamic>;
      expect(user['isPremium'], isTrue);
      expect(user['premiumPlan'], 'annual');
      expect((user['ownedItemIds'] as List).contains('frame_gold'), isTrue);
      expect(
        (subJson['subscription'] as Map)['paymentRef'].toString().startsWith(
          'PAY-',
        ),
        isTrue,
      );
    },
  );

  test(
    '17. Re:Amino Rewards Daily Missions, Partner Deals (Rebajas) & Official Merch Redemption',
    () async {
      final token = await loginToken('usuario@reamino.app', 'ReAmino2026!');

      // 1. Check Rewards status (usuario is Premium from test 16 -> x2 multiplier & 20% off deals/merch)
      final rewRes = await http.get(
        Uri.parse('$baseUrl/api/v1/store/rewards'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(rewRes.statusCode, 200);
      final rewJson = jsonDecode(rewRes.body) as Map<String, dynamic>;
      expect(rewJson['multiplier'], 2);
      expect(rewJson['premiumDiscountPercent'], 20);
      expect((rewJson['missions'] as List).length, 4);

      // 2. Claim a daily mission (base 15 * x2 = 30 pts)
      final claimRes = await http.post(
        Uri.parse('$baseUrl/api/v1/store/rewards/claim'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'missionId': 'mission_daily_open'}),
      );
      expect(claimRes.statusCode, 200);
      final claimJson = jsonDecode(claimRes.body) as Map<String, dynamic>;
      expect(claimJson['alreadyClaimed'], isFalse);
      expect(claimJson['pointsAwarded'], 30);

      // Claiming same mission twice on same day must be idempotent
      final claimAgain = await http.post(
        Uri.parse('$baseUrl/api/v1/store/rewards/claim'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'missionId': 'mission_daily_open'}),
      );
      expect((jsonDecode(claimAgain.body) as Map)['alreadyClaimed'], isTrue);

      // 3. Redeem Partner Store Deal (deal_prime_20: 120 pts -> 96 pts with 20% Premium OFF)
      final dealRes = await http.post(
        Uri.parse('$baseUrl/api/v1/store/redeem'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'itemId': 'deal_prime_20'}),
      );
      expect(dealRes.statusCode, 201);
      final dealJson = jsonDecode(dealRes.body) as Map<String, dynamic>;
      final dealRedemption = dealJson['redemption'] as Map<String, dynamic>;
      expect(dealRedemption['pointsSpent'], 96);
      expect(
        dealRedemption['voucherCode'].toString().startsWith('PRIME20-'),
        isTrue,
      );

      // 4. Redeem Official Merch (merch_lanyard_vip: 160 pts -> 128 pts with 20% Premium OFF)
      final merchRes = await http.post(
        Uri.parse('$baseUrl/api/v1/store/redeem'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'itemId': 'merch_lanyard_vip'}),
      );
      expect(merchRes.statusCode, 201);
      final merchRedemption =
          (jsonDecode(merchRes.body) as Map)['redemption'] as Map<String, dynamic>;
      expect(merchRedemption['pointsSpent'], 128);
      expect(
        merchRedemption['voucherCode'].toString().startsWith('MERCH-LAN-'),
        isTrue,
      );

      // Verify both redemptions appear in rewards history
      final afterRew = await http.get(
        Uri.parse('$baseUrl/api/v1/store/rewards'),
        headers: {'authorization': 'Bearer $token'},
      );
      expect(
        ((jsonDecode(afterRew.body) as Map)['redemptions'] as List).length >= 2,
        isTrue,
      );
    },
  );

  test(
    '18. Events include OpenStreetMap coordinates & RFC 5545 .ics Calendar Sync',
    () async {
      final evRes = await http.get(Uri.parse('$baseUrl/api/v1/events'));
      expect(evRes.statusCode, 200);
      final events = (jsonDecode(evRes.body) as Map)['events'] as List;
      final devfest = events
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['id'] == 'evt_devfest_cbba_2026');
      expect(devfest['latitude'], isA<num>());
      expect(devfest['longitude'], isA<num>());
      expect(devfest['osmUrl'].toString().contains('openstreetmap.org'), isTrue);
      expect(
        devfest['googleCalendarUrl'].toString().contains('calendar.google.com'),
        isTrue,
      );

      final icsRes = await http.get(
        Uri.parse('$baseUrl/api/v1/events/evt_devfest_cbba_2026/calendar.ics'),
      );
      expect(icsRes.statusCode, 200);
      expect(icsRes.body.contains('BEGIN:VCALENDAR'), isTrue);
      expect(icsRes.body.contains('BEGIN:VEVENT'), isTrue);
      expect(icsRes.body.contains('GEO:'), isTrue);
    },
  );
}
