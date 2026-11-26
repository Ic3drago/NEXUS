import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

class CommunitiesModule {
  CommunitiesModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/communities', _exploreCommunities);
    r.get('/communities/mine', _myCommunities);
    r.post('/communities', _createCommunity);
    r.get('/communities/<cid>', _getCommunity);
    r.post('/communities/<cid>/join', _joinCommunity);
    r.post('/communities/<cid>/leave', _leaveCommunity);
    r.get('/communities/<cid>/members', _listMembers);
    r.get('/communities/<cid>/members/me', _getMyIsolatedProfile);
    r.patch('/communities/<cid>/members/me', _updateMyIsolatedProfile);
    r.get('/communities/<cid>/members/<mid>', _getIsolatedMemberProfile);
    r.post('/communities/<cid>/members/<mid>/follow', _toggleFollow);
    r.post('/communities/<cid>/members/<mid>/wall', _postWallComment);
    r.post('/communities/<cid>/members/<mid>/titles', _setMemberTitles);
    return r;
  }

  Map<String, dynamic> _communityJson(
    Map<String, dynamic> c, {
    String? userId,
  }) {
    final cid = c['id'] as String;
    final membership = userId != null ? db.findMemberByUser(cid, userId) : null;
    final postsCount = db.posts.values
        .where((p) => p['communityId'] == cid)
        .length;
    return {
      'id': cid,
      'slug': c['slug'],
      'name': c['name'],
      'tagline': c['tagline'],
      'description': c['description'],
      'category': c['category'],
      'primaryColor': c['primaryColor'],
      'accentColor': c['accentColor'],
      'bannerUrl': c['bannerUrl'],
      'iconEmoji': c['iconEmoji'] ?? '✨',
      'memberCount': db.countMembers(cid),
      'postsCount': postsCount,
      'isJoined': membership != null && membership['isBanned'] != true,
      'myProfile': membership != null ? db.publicMemberJson(membership) : null,
      'createdAt': c['createdAt'],
    };
  }

  Future<Response> _exploreCommunities(Request request) async {
    final userId = request.context[ctxUserIdKey] as String?;
    final q = (request.url.queryParameters['q'] ?? '').trim().toLowerCase();
    final category = (request.url.queryParameters['category'] ?? '')
        .trim()
        .toLowerCase();

    final list =
        db.communities.values.where((c) {
          if (q.isNotEmpty) {
            final haystack =
                '${c['name']} ${c['tagline']} ${c['description']} ${c['category']}'
                    .toLowerCase();
            if (!haystack.contains(q)) return false;
          }
          if (category.isNotEmpty &&
              (c['category'] as String).toLowerCase() != category) {
            return false;
          }
          return true;
        }).toList()..sort(
          (a, b) => db
              .countMembers(b['id'] as String)
              .compareTo(db.countMembers(a['id'] as String)),
        );

    return jsonOk({
      'communities': list
          .map((c) => _communityJson(c, userId: userId))
          .toList(),
    });
  }

  Future<Response> _myCommunities(Request request) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);

    final joinedIds = db.communityMembers.values
        .where(
          (m) =>
              m['globalUserId'] == userId &&
              m['leftAt'] == null &&
              m['isBanned'] != true,
        )
        .map((m) => m['communityId'] as String)
        .toSet();

    final items = joinedIds
        .map((cid) => db.communities[cid])
        .whereType<Map<String, dynamic>>()
        .map((c) => _communityJson(c, userId: userId))
        .toList();

    return jsonOk({'communities': items});
  }

  Future<Response> _createCommunity(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);

    final name = BcuisSanitizer.sanitizePlainText(
      (body['name'] as String?) ?? '',
      maxLength: 60,
    );
    final tagline = BcuisSanitizer.sanitizePlainText(
      (body['tagline'] as String?) ?? '',
      maxLength: 120,
    );
    final description = BcuisSanitizer.sanitizePlainText(
      (body['description'] as String?) ?? '',
      maxLength: 600,
    );
    final category = BcuisSanitizer.sanitizePlainText(
      (body['category'] as String?) ?? 'General',
      maxLength: 32,
    );
    final primaryColor = (body['primaryColor'] as String?)?.trim() ?? '#6C5CE7';
    final accentColor = (body['accentColor'] as String?)?.trim() ?? '#00CEC9';
    final iconEmoji = (body['iconEmoji'] as String?)?.trim();

    if (name.length < 3) {
      throw const ApiException(
        400,
        'INVALID_NAME',
        'El nombre de la comunidad requiere al menos 3 caracteres.',
      );
    }

    final cid = 'comm_${_uuid.v4().substring(0, 10)}';
    final slug =
        '${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-${cid.substring(5, 9)}';
    final mid = 'mem_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();

    final created = await db.transaction(() {
      final comm = {
        'id': cid,
        'slug': slug,
        'name': name,
        'tagline': tagline.isEmpty ? 'Comunidad creada en Nexus' : tagline,
        'description': description.isEmpty
            ? 'Espacio temático para compartir blogs, wikis y chats.'
            : description,
        'category': category.isEmpty ? 'General' : category,
        'primaryColor': primaryColor,
        'accentColor': accentColor,
        'bannerUrl': body['bannerUrl'],
        'iconEmoji': (iconEmoji == null || iconEmoji.isEmpty) ? '✨' : iconEmoji,
        'ownerUserId': userId,
        'createdAt': now,
      };
      db.communities[cid] = comm;

      db.communityMembers[mid] = {
        'id': mid,
        'communityId': cid,
        'globalUserId': userId,
        'role': 'owner',
        'nickname': user['globalName'],
        'bio': 'Fundador de $name',
        'avatarColor': user['avatarColor'] ?? primaryColor,
        'avatarUrl': user['avatarUrl'],
        'rep': 100,
        'level': calculateLevelFromRep(100),
        'checkinStreak': 1,
        'lastCheckinDay': null,
        'titles': [
          {'label': 'Líder Agente', 'color': primaryColor},
        ],
        'isHidden': false,
        'isBanned': false,
        'warningsCount': 0,
        'strikesCount': 0,
        'joinedAt': now,
        'leftAt': null,
      };

      // Automatically provision a default Public Chat for the new community
      final tid = 'thread_${_uuid.v4().substring(0, 10)}';
      db.chatThreads[tid] = {
        'id': tid,
        'communityId': cid,
        'title': '💬 Chat de Bienvenida',
        'description': 'Preséntate con la comunidad de $name.',
        'threadType': 'public',
        'hostMemberId': mid,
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
      db.chatMessages[tid] = [];

      return comm;
    });

    return jsonOk({
      'community': _communityJson(created, userId: userId),
    }, statusCode: 201);
  }

  Future<Response> _getCommunity(Request request, String cid) async {
    final userId = request.context[ctxUserIdKey] as String?;
    final comm = db.requireCommunity(cid);
    return jsonOk({'community': _communityJson(comm, userId: userId)});
  }

  Future<Response> _joinCommunity(Request request, String cid) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final comm = db.requireCommunity(cid);
    final body = await readJsonBody(request);

    final existing = db.findMemberByUser(cid, userId);
    if (existing != null) {
      if (existing['isBanned'] == true) {
        throw const ApiException(
          403,
          'MEMBER_BANNED',
          'No puedes unirte: fuiste expulsado de esta comunidad.',
        );
      }
      return jsonOk({
        'community': _communityJson(comm, userId: userId),
        'profile': db.publicMemberJson(existing),
      });
    }

    final customNickname = BcuisSanitizer.sanitizePlainText(
      (body['nickname'] as String?) ?? (user['globalName'] as String),
      maxLength: 36,
    );
    final mid = 'mem_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();

    final member = await db.transaction(() {
      final created = {
        'id': mid,
        'communityId': cid,
        'globalUserId': userId,
        'role': 'member',
        'nickname': customNickname.isEmpty
            ? user['globalName']
            : customNickname,
        'bio': 'Nuevo miembro en ${comm['name']}',
        'avatarColor': user['avatarColor'] ?? comm['primaryColor'],
        'avatarUrl': user['avatarUrl'],
        'rep': 15,
        'level': 1,
        'checkinStreak': 0,
        'lastCheckinDay': null,
        'titles': <Map<String, dynamic>>[],
        'isHidden': false,
        'isBanned': false,
        'warningsCount': 0,
        'strikesCount': 0,
        'joinedAt': now,
        'leftAt': null,
      };
      db.communityMembers[mid] = created;
      return created;
    });

    return jsonOk({
      'community': _communityJson(comm, userId: userId),
      'profile': db.publicMemberJson(member),
    }, statusCode: 201);
  }

  Future<Response> _leaveCommunity(Request request, String cid) async {
    final userId = requireUserId(request);
    final member = db.requireCommunityMember(cid, userId);
    if (member['role'] == 'owner') {
      throw const ApiException(
        400,
        'OWNER_CANNOT_LEAVE',
        'El Líder Agente propietario no puede abandonar su propia comunidad.',
      );
    }
    await db.transaction(() {
      member['leftAt'] = DateTime.now().toUtc().toIso8601String();
    });
    return jsonOk({'left': true});
  }

  Future<Response> _listMembers(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;

    final members =
        db.communityMembers.values
            .where(
              (m) =>
                  m['communityId'] == cid &&
                  m['leftAt'] == null &&
                  m['isBanned'] != true &&
                  !db.isBlockedEitherWay(userId, m['globalUserId'] as String),
            )
            .toList()
          ..sort(
            (a, b) =>
                ((b['rep'] as num?) ?? 0).compareTo((a['rep'] as num?) ?? 0),
          );

    return jsonOk({
      'members': members
          .map((m) => db.publicMemberJson(m, viewerMemberId: viewerId))
          .toList(),
    });
  }

  Future<Response> _getMyIsolatedProfile(Request request, String cid) async {
    final userId = requireUserId(request);
    final me = db.requireCommunityMember(cid, userId);
    return jsonOk({'profile': db.publicMemberJson(me)});
  }

  Future<Response> _updateMyIsolatedProfile(Request request, String cid) async {
    final userId = requireUserId(request);
    final me = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    await db.transaction(() {
      if (body['nickname'] is String) {
        final nick = BcuisSanitizer.sanitizePlainText(
          body['nickname'] as String,
          maxLength: 36,
        );
        if (nick.length >= 2) me['nickname'] = nick;
      }
      if (body['bio'] is String) {
        me['bio'] = BcuisSanitizer.sanitizePlainText(
          body['bio'] as String,
          maxLength: 300,
        );
      }
      if (body['avatarColor'] is String) {
        me['avatarColor'] = (body['avatarColor'] as String).trim();
      }
      if (body['avatarCharacter'] is String) {
        me['avatarCharacter'] = (body['avatarCharacter'] as String)
            .trim()
            .toLowerCase();
      }
      if (body.containsKey('avatarUrl')) {
        me['avatarUrl'] = body['avatarUrl'];
      }
    });

    return jsonOk({'profile': db.publicMemberJson(me)});
  }

  Future<Response> _getIsolatedMemberProfile(
    Request request,
    String cid,
    String mid,
  ) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final target = db.communityMembers[mid];

    // Strict tenant check: target MUST belong to this exact communityId!
    if (target == null ||
        target['communityId'] != cid ||
        target['leftAt'] != null) {
      throw const ApiException(
        404,
        'MEMBER_NOT_FOUND',
        'Perfil no encontrado en esta comunidad.',
      );
    }

    final posts =
        db.posts.values
            .where((p) => p['communityId'] == cid && p['authorMemberId'] == mid)
            .toList()
          ..sort(
            (a, b) =>
                (b['createdAt'] as String).compareTo(a['createdAt'] as String),
          );

    final wallRaw = db.memberWallComments[mid] ?? const [];
    final wall = wallRaw.reversed.map((c) {
      final author = db.communityMembers[c['authorMemberId']];
      return {
        'id': c['id'],
        'body': c['body'],
        'createdAt': c['createdAt'],
        'author': author != null ? db.publicMemberJson(author) : null,
      };
    }).toList();

    return jsonOk({
      'profile': db.publicMemberJson(
        target,
        viewerMemberId: viewer['id'] as String,
      ),
      'posts': posts.map((p) => _compactPost(p)).toList(),
      'wall': wall,
      'isSelf': target['id'] == viewer['id'],
      'isBlocked': db.isBlockedEitherWay(
        userId,
        target['globalUserId'] as String,
      ),
    });
  }

  Map<String, dynamic> _compactPost(Map<String, dynamic> p) {
    final pid = p['id'] as String;
    return {
      'id': pid,
      'communityId': p['communityId'],
      'postType': p['postType'],
      'title': p['title'],
      'coverImageUrl': p['coverImageUrl'],
      'wikiStatus': p['wikiStatus'],
      'isFeatured': p['isFeatured'] == true,
      'likesCount': db.postLikes[pid]?.length ?? 0,
      'commentsCount': db.postComments[pid]?.length ?? 0,
      'propsTotal': (p['propsTotal'] as num?)?.toInt() ?? 0,
      'createdAt': p['createdAt'],
    };
  }

  Future<Response> _toggleFollow(
    Request request,
    String cid,
    String mid,
  ) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final target = db.communityMembers[mid];
    if (target == null || target['communityId'] != cid) {
      throw const ApiException(
        404,
        'MEMBER_NOT_FOUND',
        'Miembro no encontrado en esta comunidad.',
      );
    }
    if (viewer['id'] == mid) {
      throw const ApiException(
        400,
        'CANNOT_FOLLOW_SELF',
        'No puedes seguirte a ti mismo.',
      );
    }

    final viewerId = viewer['id'] as String;
    final following = await db.transaction(() {
      final set = db.memberFollows.putIfAbsent(viewerId, () => <String>{});
      if (set.contains(mid)) {
        set.remove(mid);
        return false;
      } else {
        set.add(mid);
        db.awardRep(target, 3);
        return true;
      }
    });

    return jsonOk({
      'isFollowing': following,
      'followersCount': db.countFollowers(mid),
    });
  }

  Future<Response> _postWallComment(
    Request request,
    String cid,
    String mid,
  ) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final target = db.communityMembers[mid];
    if (target == null || target['communityId'] != cid) {
      throw const ApiException(
        404,
        'MEMBER_NOT_FOUND',
        'Perfil no encontrado.',
      );
    }

    final body = await readJsonBody(request);
    final text = BcuisSanitizer.sanitizePlainText(
      (body['body'] as String?) ?? '',
      maxLength: 400,
    );
    if (text.isEmpty) {
      throw const ApiException(
        400,
        'EMPTY_COMMENT',
        'El comentario no puede estar vacío.',
      );
    }

    final entry = await db.transaction(() {
      final created = {
        'id': 'wall_${_uuid.v4().substring(0, 10)}',
        'authorMemberId': viewer['id'],
        'body': text,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.memberWallComments.putIfAbsent(mid, () => []).add(created);
      return created;
    });

    return jsonOk({
      'comment': {...entry, 'author': db.publicMemberJson(viewer)},
    }, statusCode: 201);
  }

  Future<Response> _setMemberTitles(
    Request request,
    String cid,
    String mid,
  ) async {
    final userId = requireUserId(request);
    final staff = db.requireCommunityStaff(cid, userId);
    if (!isLeaderRole(staff['role'] as String)) {
      throw const ApiException(
        403,
        'LEADER_ONLY',
        'Solo los Líderes pueden otorgar títulos personalizados.',
      );
    }
    final target = db.communityMembers[mid];
    if (target == null || target['communityId'] != cid) {
      throw const ApiException(
        404,
        'MEMBER_NOT_FOUND',
        'Miembro no encontrado.',
      );
    }

    final body = await readJsonBody(request);
    final rawTitles = (body['titles'] as List?) ?? const [];
    final cleaned = rawTitles
        .take(10)
        .map((t) {
          final m = t as Map;
          return {
            'label': BcuisSanitizer.sanitizePlainText(
              (m['label'] as String?) ?? '',
              maxLength: 24,
            ),
            'color': (m['color'] as String?)?.trim() ?? '#6C5CE7',
          };
        })
        .where((t) => (t['label'] as String).isNotEmpty)
        .toList();

    await db.transaction(() {
      target['titles'] = cleaned;
    });

    return jsonOk({'profile': db.publicMemberJson(target)});
  }
}
