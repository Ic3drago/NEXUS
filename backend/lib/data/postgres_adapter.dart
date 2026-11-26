import 'dart:convert';

import 'package:postgres/postgres.dart';

/// Production PostgreSQL 17 Connection Pool Adapter for Supabase.
/// Supports both atomic JSONB snapshots (instant boot hydration) AND live normalized
/// table upserts so every entity is queryable directly in Supabase Table/SQL Editor.
class PostgresAdapter {
  PostgresAdapter._(this._pool);

  final Pool<void> _pool;
  bool _connected = true;

  bool get isConnected => _connected;

  static Future<PostgresAdapter?> connect(String? databaseUrl) async {
    if (databaseUrl == null || databaseUrl.trim().isEmpty) return null;

    final uri = Uri.parse(databaseUrl.trim());
    final userInfo = uri.userInfo.split(':');
    final username = Uri.decodeComponent(userInfo.first);
    final password = userInfo.length > 1 ? Uri.decodeComponent(userInfo.sublist(1).join(':')) : '';
    final database = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : 'postgres';
    final sslModeParam = uri.queryParameters['sslmode']?.toLowerCase();
    final sslMode = sslModeParam == 'disable' ? SslMode.disable : SslMode.require;

    final endpoint = Endpoint(
      host: uri.host,
      port: uri.hasPort ? uri.port : 5432,
      database: database,
      username: username,
      password: password,
    );

    final pool = Pool<void>.withEndpoints(
      [endpoint],
      settings: PoolSettings(
        maxConnectionCount: 8,
        sslMode: sslMode,
        connectTimeout: const Duration(seconds: 10),
        queryTimeout: const Duration(seconds: 15),
      ),
    );

    // Verify connection health immediately
    await pool.execute('SELECT 1');
    return PostgresAdapter._(pool);
  }

  /// Loads the latest persisted database state snapshot from Supabase Postgres.
  Future<Map<String, dynamic>?> loadSnapshot() async {
    final result = await _pool.execute(
      Sql.named('SELECT payload FROM public.reamino_state_snapshots WHERE id = @id LIMIT 1'),
      parameters: {'id': 'primary'},
    );
    if (result.isEmpty) return null;
    final raw = result.first.first;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String) return jsonDecode(raw) as Map<String, dynamic>;
    return null;
  }

  /// Atomically persists the snapshot AND mirrors normalized domain rows into Supabase Postgres 17 tables.
  Future<void> syncState(Map<String, dynamic> state) async {
    final jsonPayload = jsonEncode(state);

    await _pool.runTx((tx) async {
      await tx.execute(
        Sql.named('''
          INSERT INTO public.reamino_state_snapshots (id, schema_version, payload, updated_at)
          VALUES ('primary', 2, CAST(@payload AS jsonb), NOW())
          ON CONFLICT (id) DO UPDATE
          SET payload = EXCLUDED.payload, updated_at = NOW()
        '''),
        parameters: {'payload': jsonPayload},
      );

      // Sync normalized tables so Supabase Dashboard / SQL Editor reflects live rows!
      final users = (state['users'] as Map?) ?? const {};
      for (final u in users.values.cast<Map<String, dynamic>>()) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.global_users
              (id, email, password_hash, global_name, avatar_color, avatar_url, coin_balance, equipped_frame_id, equipped_bubble_id, is_deleted, created_at)
            VALUES
              (@id, @email, @passwordHash, @globalName, @avatarColor, @avatarUrl, @coinBalance, @frameId, @bubbleId, @isDeleted, CAST(@createdAt AS timestamptz))
            ON CONFLICT (id) DO UPDATE SET
              email = EXCLUDED.email,
              global_name = EXCLUDED.global_name,
              coin_balance = EXCLUDED.coin_balance,
              equipped_frame_id = EXCLUDED.equipped_frame_id,
              equipped_bubble_id = EXCLUDED.equipped_bubble_id,
              is_deleted = EXCLUDED.is_deleted
          '''),
          parameters: {
            'id': u['id'],
            'email': u['email'],
            'passwordHash': u['passwordHash'],
            'globalName': u['globalName'],
            'avatarColor': u['avatarColor'] ?? '#6C5CE7',
            'avatarUrl': u['avatarUrl'],
            'coinBalance': (u['coinBalance'] as num?)?.toInt() ?? 0,
            'frameId': u['equippedFrameId'],
            'bubbleId': u['equippedBubbleId'],
            'isDeleted': u['isDeleted'] == true,
            'createdAt': u['createdAt'],
          },
        );
      }

      final communities = (state['communities'] as Map?) ?? const {};
      for (final c in communities.values.cast<Map<String, dynamic>>()) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.communities
              (id, slug, name, tagline, description, category, primary_color, accent_color, banner_url, icon_emoji, owner_user_id, created_at)
            VALUES
              (@id, @slug, @name, @tagline, @description, @category, @primaryColor, @accentColor, @bannerUrl, @iconEmoji, @ownerUserId, CAST(@createdAt AS timestamptz))
            ON CONFLICT (id) DO UPDATE SET
              name = EXCLUDED.name,
              tagline = EXCLUDED.tagline,
              description = EXCLUDED.description,
              primary_color = EXCLUDED.primary_color,
              accent_color = EXCLUDED.accent_color,
              banner_url = EXCLUDED.banner_url,
              icon_emoji = EXCLUDED.icon_emoji
          '''),
          parameters: {
            'id': c['id'],
            'slug': c['slug'],
            'name': c['name'],
            'tagline': c['tagline'],
            'description': c['description'],
            'category': c['category'],
            'primaryColor': c['primaryColor'],
            'accentColor': c['accentColor'],
            'bannerUrl': c['bannerUrl'],
            'iconEmoji': c['iconEmoji'] ?? '✨',
            'ownerUserId': c['ownerUserId'],
            'createdAt': c['createdAt'],
          },
        );
      }

      final members = (state['communityMembers'] as Map?) ?? const {};
      for (final m in members.values.cast<Map<String, dynamic>>()) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.community_members
              (id, community_id, global_user_id, role, nickname, bio, avatar_color, avatar_url, rep, level, checkin_streak, last_checkin_day, titles, is_hidden, is_banned, warnings_count, strikes_count, joined_at, left_at)
            VALUES
              (@id, @cid, @uid, @role, @nickname, @bio, @avatarColor, @avatarUrl, @rep, @level, @streak, @lastDay, CAST(@titles AS jsonb), @isHidden, @isBanned, @warnings, @strikes, CAST(@joinedAt AS timestamptz), CAST(@leftAt AS timestamptz))
            ON CONFLICT (id) DO UPDATE SET
              role = EXCLUDED.role,
              nickname = EXCLUDED.nickname,
              bio = EXCLUDED.bio,
              avatar_color = EXCLUDED.avatar_color,
              rep = EXCLUDED.rep,
              level = EXCLUDED.level,
              checkin_streak = EXCLUDED.checkin_streak,
              last_checkin_day = EXCLUDED.last_checkin_day,
              titles = EXCLUDED.titles,
              is_hidden = EXCLUDED.is_hidden,
              is_banned = EXCLUDED.is_banned,
              left_at = EXCLUDED.left_at
          '''),
          parameters: {
            'id': m['id'],
            'cid': m['communityId'],
            'uid': m['globalUserId'],
            'role': m['role'],
            'nickname': m['nickname'],
            'bio': m['bio'] ?? '',
            'avatarColor': m['avatarColor'] ?? '#6C5CE7',
            'avatarUrl': m['avatarUrl'],
            'rep': (m['rep'] as num?)?.toInt() ?? 0,
            'level': (m['level'] as num?)?.toInt() ?? 1,
            'streak': (m['checkinStreak'] as num?)?.toInt() ?? 0,
            'lastDay': m['lastCheckinDay'],
            'titles': jsonEncode(m['titles'] ?? const []),
            'isHidden': m['isHidden'] == true,
            'isBanned': m['isBanned'] == true,
            'warnings': (m['warningsCount'] as num?)?.toInt() ?? 0,
            'strikes': (m['strikesCount'] as num?)?.toInt() ?? 0,
            'joinedAt': m['joinedAt'],
            'leftAt': m['leftAt'],
          },
        );
      }

      final posts = (state['posts'] as Map?) ?? const {};
      for (final p in posts.values.cast<Map<String, dynamic>>()) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.posts
              (id, community_id, author_member_id, post_type, title, body_bcuis, cover_image_url, tags, wiki_attributes, wiki_status, poll_options, is_featured, featured_at, props_total, created_at)
            VALUES
              (@id, @cid, @authorId, @postType, @title, @body, @cover, CAST(@tags AS jsonb), CAST(@wikiAttr AS jsonb), @wikiStatus, CAST(@pollOpts AS jsonb), @isFeatured, CAST(@featuredAt AS timestamptz), @propsTotal, CAST(@createdAt AS timestamptz))
            ON CONFLICT (id) DO UPDATE SET
              title = EXCLUDED.title,
              body_bcuis = EXCLUDED.body_bcuis,
              wiki_status = EXCLUDED.wiki_status,
              is_featured = EXCLUDED.is_featured,
              featured_at = EXCLUDED.featured_at,
              props_total = EXCLUDED.props_total
          '''),
          parameters: {
            'id': p['id'],
            'cid': p['communityId'],
            'authorId': p['authorMemberId'],
            'postType': p['postType'],
            'title': p['title'],
            'body': p['bodyBcuis'],
            'cover': p['coverImageUrl'],
            'tags': jsonEncode(p['tags'] ?? const []),
            'wikiAttr': jsonEncode(p['wikiAttributes'] ?? const {}),
            'wikiStatus': p['wikiStatus'] ?? 'none',
            'pollOpts': jsonEncode(p['pollOptions'] ?? const []),
            'isFeatured': p['isFeatured'] == true,
            'featuredAt': p['featuredAt'],
            'propsTotal': (p['propsTotal'] as num?)?.toInt() ?? 0,
            'createdAt': p['createdAt'],
          },
        );
      }

      final storeItems = (state['storeItems'] as Map?) ?? const {};
      for (final s in storeItems.values.cast<Map<String, dynamic>>()) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.store_items (id, category, name, description, price_coins, preview_config)
            VALUES (@id, @category, @name, @desc, @price, CAST(@cfg AS jsonb))
            ON CONFLICT (id) DO UPDATE SET
              name = EXCLUDED.name,
              price_coins = EXCLUDED.price_coins
          '''),
          parameters: {
            'id': s['id'],
            'category': s['category'],
            'name': s['name'],
            'desc': s['description'],
            'price': (s['priceCoins'] as num?)?.toInt() ?? 0,
            'cfg': jsonEncode(s['previewConfig'] ?? const {}),
          },
        );
      }
    });
  }

  Future<void> close() async {
    _connected = false;
    await _pool.close();
  }
}
