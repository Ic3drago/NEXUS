import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/http_utils.dart';
import '../core/middleware.dart';
import 'postgres_adapter.dart';

/// Atomic persistent relational-style store with ACID write serialization.
/// Syncs directly to Supabase PostgreSQL 17 when `PostgresAdapter` is attached,
/// or falls back seamlessly to atomic local disk storage for offline dev/tests.
class AppDatabase {
  AppDatabase({required this.dataDir, this.postgres});

  final String dataDir;
  PostgresAdapter? postgres;

  bool get usesPostgres => postgres != null && postgres!.isConnected;

  // Tables (in-memory indexed maps persisted atomically to Supabase Postgres & disk)
  final Map<String, Map<String, dynamic>> users = {};
  final Map<String, Map<String, dynamic>> userSessions = {}; // sessionId -> {userId, refreshHash, revokedAt}
  final Map<String, Set<String>> userBlocks = {}; // blockerId -> Set<blockedId>
  final Map<String, Map<String, dynamic>> communities = {};
  final Map<String, Map<String, dynamic>> communityMembers = {}; // memberId -> record
  final Map<String, Set<String>> memberFollows = {}; // followerMemberId -> Set<targetMemberId>
  final Map<String, List<Map<String, dynamic>>> memberWallComments = {}; // targetMemberId -> comments
  final Map<String, Map<String, dynamic>> posts = {};
  final Map<String, Set<String>> postLikes = {}; // postId -> Set<memberId>
  final Map<String, Map<String, String>> pollVotes = {}; // postId -> {memberId: optionId}
  final Map<String, List<Map<String, dynamic>>> postComments = {}; // postId -> comments
  final List<Map<String, dynamic>> walletTransactions = [];
  final Map<String, Map<String, dynamic>> chatThreads = {};
  final Map<String, List<Map<String, dynamic>>> chatMessages = {}; // threadId -> messages
  final Map<String, Map<String, dynamic>> moderationReports = {};
  final List<Map<String, dynamic>> modLogs = [];
  final List<Map<String, dynamic>> broadcasts = [];

  // Extended Modules Tables (Quizzes, Shared Folder, Store Cosmetics, VIP Fan Clubs)
  final Map<String, Map<String, dynamic>> quizzes = {};
  final Map<String, List<Map<String, dynamic>>> quizAttempts = {}; // quizId -> attempts
  final Map<String, Map<String, dynamic>> sharedAlbums = {};
  final Map<String, Map<String, dynamic>> sharedMedia = {};
  final Map<String, Set<String>> sharedMediaLikes = {}; // itemId -> Set<memberId>
  final Map<String, Map<String, dynamic>> storeItems = {};
  final Map<String, Set<String>> userInventory = {}; // globalUserId -> Set<itemId>
  final Map<String, Map<String, dynamic>> vipClubs = {}; // clubId -> record
  final List<Map<String, dynamic>> vipSubscriptions = [];
  final Map<String, Map<String, dynamic>> localEvents = {}; // eventId -> record
  final Map<String, Map<String, String>> eventRsvps = {}; // eventId -> {userId: showtime}
  final Map<String, Map<String, dynamic>> sponsors = {}; // sponsorId -> record
  final List<Map<String, dynamic>> premiumSubscriptions = [];
  final Map<String, Map<String, String>> rewardMissionClaims = {}; // userId -> {missionId: YYYY-MM-DD}
  final List<Map<String, dynamic>> rewardRedemptions = [];

  Future<void> _writeChain = Future<void>.value();

  File get _dbFile => File('$dataDir${Platform.pathSeparator}reamino_db.json');
  Directory get mediaDir => Directory('$dataDir${Platform.pathSeparator}media');

  Future<void> init() async {
    final dir = Directory(dataDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    if (!mediaDir.existsSync()) mediaDir.createSync(recursive: true);

    if (usesPostgres) {
      final pgSnapshot = await postgres!.loadSnapshot();
      if (pgSnapshot != null) {
        _hydrate(pgSnapshot);
        return;
      }
    }

    if (_dbFile.existsSync()) {
      final raw = await _dbFile.readAsString();
      if (raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _hydrate(decoded);
      }
    }
  }

  /// Serialized ACID transaction wrapper: runs mutation, then flushes atomically.
  Future<T> transaction<T>(FutureOr<T> Function() action) {
    final completer = Completer<T>();
    _writeChain = _writeChain.then((_) async {
      try {
        final result = await action();
        await _persistAtomic();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> _persistAtomic() async {
    final payload = {
      'schemaVersion': 2,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'users': users,
      'userSessions': userSessions,
      'userBlocks': userBlocks.map((k, v) => MapEntry(k, v.toList())),
      'communities': communities,
      'communityMembers': communityMembers,
      'memberFollows': memberFollows.map((k, v) => MapEntry(k, v.toList())),
      'memberWallComments': memberWallComments,
      'posts': posts,
      'postLikes': postLikes.map((k, v) => MapEntry(k, v.toList())),
      'pollVotes': pollVotes,
      'postComments': postComments,
      'walletTransactions': walletTransactions,
      'chatThreads': chatThreads,
      'chatMessages': chatMessages,
      'moderationReports': moderationReports,
      'modLogs': modLogs,
      'broadcasts': broadcasts,
      'quizzes': quizzes,
      'quizAttempts': quizAttempts,
      'sharedAlbums': sharedAlbums,
      'sharedMedia': sharedMedia,
      'sharedMediaLikes': sharedMediaLikes.map((k, v) => MapEntry(k, v.toList())),
      'storeItems': storeItems,
      'userInventory': userInventory.map((k, v) => MapEntry(k, v.toList())),
      'vipClubs': vipClubs,
      'vipSubscriptions': vipSubscriptions,
      'localEvents': localEvents,
      'eventRsvps': eventRsvps,
      'sponsors': sponsors,
      'premiumSubscriptions': premiumSubscriptions,
      'rewardMissionClaims': rewardMissionClaims,
      'rewardRedemptions': rewardRedemptions,
    };

    final tmpFile = File('${_dbFile.path}.tmp');
    await tmpFile.writeAsString(jsonEncode(payload));
    if (_dbFile.existsSync()) {
      await _dbFile.delete();
    }
    await tmpFile.rename(_dbFile.path);

    if (usesPostgres) {
      await postgres!.syncState(payload);
    }
  }

  void _hydrate(Map<String, dynamic> d) {
    void loadMap(String key, Map<String, Map<String, dynamic>> target) {
      final src = d[key] as Map<String, dynamic>?;
      if (src == null) return;
      for (final e in src.entries) {
        target[e.key] = Map<String, dynamic>.from(e.value as Map);
      }
    }

    void loadSetMap(String key, Map<String, Set<String>> target) {
      final src = d[key] as Map<String, dynamic>?;
      if (src == null) return;
      for (final e in src.entries) {
        target[e.key] = Set<String>.from((e.value as List).cast<String>());
      }
    }

    void loadListMap(String key, Map<String, List<Map<String, dynamic>>> target) {
      final src = d[key] as Map<String, dynamic>?;
      if (src == null) return;
      for (final e in src.entries) {
        target[e.key] = (e.value as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      }
    }

    loadMap('users', users);
    loadMap('userSessions', userSessions);
    loadSetMap('userBlocks', userBlocks);
    loadMap('communities', communities);
    loadMap('communityMembers', communityMembers);
    loadSetMap('memberFollows', memberFollows);
    loadListMap('memberWallComments', memberWallComments);
    loadMap('posts', posts);
    loadSetMap('postLikes', postLikes);

    final rawVotes = d['pollVotes'] as Map<String, dynamic>?;
    if (rawVotes != null) {
      for (final e in rawVotes.entries) {
        pollVotes[e.key] = Map<String, String>.from(e.value as Map);
      }
    }

    loadListMap('postComments', postComments);

    final rawTx = d['walletTransactions'] as List?;
    if (rawTx != null) {
      walletTransactions.addAll(
        rawTx.map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }

    loadMap('chatThreads', chatThreads);
    loadListMap('chatMessages', chatMessages);
    loadMap('moderationReports', moderationReports);

    final rawLogs = d['modLogs'] as List?;
    if (rawLogs != null) {
      modLogs.addAll(rawLogs.map((e) => Map<String, dynamic>.from(e as Map)));
    }

    final rawBroadcasts = d['broadcasts'] as List?;
    if (rawBroadcasts != null) {
      broadcasts.addAll(rawBroadcasts.map((e) => Map<String, dynamic>.from(e as Map)));
    }

    loadMap('quizzes', quizzes);
    loadListMap('quizAttempts', quizAttempts);
    loadMap('sharedAlbums', sharedAlbums);
    loadMap('sharedMedia', sharedMedia);
    loadSetMap('sharedMediaLikes', sharedMediaLikes);
    loadMap('storeItems', storeItems);
    loadSetMap('userInventory', userInventory);
    loadMap('vipClubs', vipClubs);

    final rawVipSubs = d['vipSubscriptions'] as List?;
    if (rawVipSubs != null) {
      vipSubscriptions.addAll(rawVipSubs.map((e) => Map<String, dynamic>.from(e as Map)));
    }

    loadMap('localEvents', localEvents);
    loadMap('sponsors', sponsors);
    final rawEventRsvps = d['eventRsvps'] as Map<String, dynamic>?;
    if (rawEventRsvps != null) {
      for (final e in rawEventRsvps.entries) {
        eventRsvps[e.key] = Map<String, String>.from(e.value as Map);
      }
    }

    final rawPremium = d['premiumSubscriptions'] as List?;
    if (rawPremium != null) {
      premiumSubscriptions.addAll(
        rawPremium.map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }

    final rawClaims = d['rewardMissionClaims'] as Map<String, dynamic>?;
    if (rawClaims != null) {
      for (final e in rawClaims.entries) {
        rewardMissionClaims[e.key] = Map<String, String>.from(e.value as Map);
      }
    }

    final rawRedemptions = d['rewardRedemptions'] as List?;
    if (rawRedemptions != null) {
      rewardRedemptions.addAll(
        rawRedemptions.map((e) => Map<String, dynamic>.from(e as Map)),
      );
    }
  }

  // --- Tenant & Identity Helpers (STRICT ISOLATION) ---

  Map<String, dynamic> requireActiveUser(String userId) {
    final user = users[userId];
    if (user == null || user['isDeleted'] == true) {
      throw const ApiException(401, 'ACCOUNT_NOT_FOUND', 'Cuenta no encontrada o eliminada.');
    }
    return user;
  }

  Map<String, dynamic>? findUserByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final u in users.values) {
      if ((u['email'] as String).toLowerCase() == normalized && u['isDeleted'] != true) {
        return u;
      }
    }
    return null;
  }

  Map<String, dynamic> requireCommunity(String communityId) {
    final c = communities[communityId];
    if (c == null) {
      throw const ApiException(404, 'COMMUNITY_NOT_FOUND', 'Comunidad no encontrada.');
    }
    return c;
  }

  Map<String, dynamic>? findMemberByUser(String communityId, String globalUserId) {
    for (final m in communityMembers.values) {
      if (m['communityId'] == communityId &&
          m['globalUserId'] == globalUserId &&
          m['leftAt'] == null) {
        return m;
      }
    }
    return null;
  }

  /// Enforces strict multi-tenant `(community_id, member_id)` isolation!
  Map<String, dynamic> requireCommunityMember(String communityId, String globalUserId) {
    requireCommunity(communityId);
    requireActiveUser(globalUserId);
    final member = findMemberByUser(communityId, globalUserId);
    if (member == null) {
      throw const ApiException(
        403,
        'NOT_A_MEMBER',
        'Debes unirte a esta comunidad para acceder a este recurso.',
      );
    }
    if (member['isBanned'] == true) {
      throw const ApiException(
        403,
        'MEMBER_BANNED',
        'Tu perfil fue expulsado de esta comunidad.',
      );
    }
    return member;
  }

  Map<String, dynamic> requireCommunityStaff(String communityId, String globalUserId) {
    final member = requireCommunityMember(communityId, globalUserId);
    if (!isStaffRole(member['role'] as String)) {
      throw const ApiException(
        403,
        'FORBIDDEN_STAFF_ONLY',
        'Esta acción requiere permisos de Líder o Curador en esta comunidad.',
      );
    }
    return member;
  }

  int countMembers(String communityId) {
    return communityMembers.values
        .where((m) =>
            m['communityId'] == communityId &&
            m['leftAt'] == null &&
            m['isBanned'] != true)
        .length;
  }

  int countFollowers(String targetMemberId) {
    var total = 0;
    for (final set in memberFollows.values) {
      if (set.contains(targetMemberId)) total++;
    }
    return total;
  }

  int countFollowing(String followerMemberId) {
    return memberFollows[followerMemberId]?.length ?? 0;
  }

  bool isBlockedEitherWay(String userA, String userB) {
    return (userBlocks[userA]?.contains(userB) ?? false) ||
        (userBlocks[userB]?.contains(userA) ?? false);
  }

  /// Safe public projection of an isolated community member.
  /// NEVER exposes email, passwordHash, coinBalance, or cross-community IDs!
  Map<String, dynamic> publicMemberJson(
    Map<String, dynamic> member, {
    String? viewerMemberId,
  }) {
    final mid = member['id'] as String;
    final rep = (member['rep'] as num?)?.toInt() ?? 0;
    final level = calculateLevelFromRep(rep);
    final globalUser = users[member['globalUserId']];
    return {
      'id': mid,
      'communityId': member['communityId'],
      'role': member['role'],
      'nickname': member['nickname'],
      'bio': member['bio'] ?? '',
      'avatarColor': member['avatarColor'] ?? '#6C5CE7',
      'avatarUrl': member['avatarUrl'],
      'avatarCharacter': member['avatarCharacter'] ?? globalUser?['avatarCharacter'] ?? 'kitsune',
      'isPremium': globalUser?['isPremium'] == true,
      'equippedFrameId': globalUser?['equippedFrameId'],
      'equippedBubbleId': globalUser?['equippedBubbleId'],
      'rep': rep,
      'level': level,
      'nextLevelRep': nextLevelRepThreshold(level),
      'checkinStreak': (member['checkinStreak'] as num?)?.toInt() ?? 0,
      'lastCheckinDay': member['lastCheckinDay'],
      'titles': List<Map<String, dynamic>>.from(
        ((member['titles'] as List?) ?? const []).map(
          (t) => Map<String, dynamic>.from(t as Map),
        ),
      ),
      'isHidden': member['isHidden'] == true,
      'isBanned': member['isBanned'] == true,
      'followersCount': countFollowers(mid),
      'followingCount': countFollowing(mid),
      'isFollowing': viewerMemberId != null &&
          (memberFollows[viewerMemberId]?.contains(mid) ?? false),
      'joinedAt': member['joinedAt'],
    };
  }

  /// Safe private projection of the authenticated user's own global account.
  Map<String, dynamic> selfGlobalUserJson(Map<String, dynamic> user) {
    final uid = user['id'] as String;
    return {
      'id': uid,
      'email': user['email'],
      'globalName': user['globalName'],
      'avatarColor': user['avatarColor'] ?? '#6C5CE7',
      'avatarUrl': user['avatarUrl'],
      'avatarCharacter': user['avatarCharacter'] ?? 'kitsune',
      'interests': List<String>.from((user['interests'] as List?) ?? const []),
      'city': user['city'] ?? 'Cochabamba',
      'country': user['country'] ?? 'Bolivia',
      'region': user['region'] ?? 'bolivia',
      'onboardingCompleted': user['onboardingCompleted'] == true,
      'isPremium': user['isPremium'] == true,
      'premiumPlan': user['premiumPlan'],
      'premiumExpiresAt': user['premiumExpiresAt'],
      'coinBalance': (user['coinBalance'] as num?)?.toInt() ?? 0,
      'equippedFrameId': user['equippedFrameId'],
      'equippedBubbleId': user['equippedBubbleId'],
      'ownedItemIds': (userInventory[uid] ?? const <String>{}).toList(),
      'blockedUserIds': (userBlocks[uid] ?? const <String>{}).toList(),
      'createdAt': user['createdAt'],
    };
  }

  void awardRep(Map<String, dynamic> member, int delta) {
    final nextRep = ((member['rep'] as num?)?.toInt() ?? 0) + delta;
    member['rep'] = nextRep < 0 ? 0 : nextRep;
    member['level'] = calculateLevelFromRep(member['rep'] as int);
  }
}
