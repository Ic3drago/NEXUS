import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/models.dart';
import 'integrations_config_service.dart';

/// Direct Supabase cloud backend for NEXUS.
/// Connects the mobile APK directly over HTTPS/WSS to Supabase Auth, Postgres & Realtime
/// with zero local PC IP required.
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static const String defaultUrl = 'https://afzscnuqtkhdrpuutbtm.supabase.co';
  static const String defaultPublishableKey =
      'sb_publishable_Tvmn-So54dLXCo8VnAmeAw_MkIla1kT';

  bool _ready = false;
  bool get isReady => _ready;

  SupabaseClient get client => Supabase.instance.client;
  User? get authUser => _ready ? client.auth.currentUser : null;

  Future<void> init() async {
    if (_ready) return;
    final url = _envUrl.trim().isNotEmpty ? _envUrl.trim() : defaultUrl;
    final key =
        _envKey.trim().isNotEmpty ? _envKey.trim() : defaultPublishableKey;
    try {
      await Supabase.initialize(
        url: url,
        publishableKey: key,
      ).timeout(const Duration(seconds: 5));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  // ---------------------------------------------------------------------------
  // AUTH & PROFILE
  // ---------------------------------------------------------------------------

  Future<GlobalUser> signIn({
    required String email,
    required String password,
  }) async {
    final res = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw Exception('No se pudo iniciar sesión en Supabase.');
    }
    return ensureProfile(user);
  }

  Future<GlobalUser?> signUp({
    required String email,
    required String password,
    required String globalName,
  }) async {
    final cleanName =
        globalName.trim().isNotEmpty ? globalName.trim() : email.split('@').first;
    final res = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'global_name': cleanName},
    );
    final user = res.user;
    if (user == null) {
      throw Exception('No se pudo crear la cuenta.');
    }
    if (res.session == null) {
      // Email confirmation enabled on project
      return null;
    }
    return ensureProfile(user, fallbackName: cleanName);
  }

  Future<GlobalUser?> signInWithGoogle() async {
    if (!_ready) {
      throw Exception('Supabase no está inicializado en este momento.');
    }
    final webClientId =
        await IntegrationsConfigService.instance.getGoogleWebClientId();

    // Native Google Sign-In when Web Client ID is configured on mobile
    if (!kIsWeb && webClientId.isNotEmpty) {
      await GoogleSignIn.instance.initialize(serverClientId: webClientId);
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw Exception('No se recibió el token de identidad de Google.');
      }
      final res = await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
      final user = res.user;
      if (user == null) {
        throw Exception('No se pudo completar el inicio de sesión con Google.');
      }
      return ensureProfile(user, fallbackName: account.displayName);
    }

    // Standard Supabase OAuth flow (returns via deep-link nexus://callback on mobile)
    final launched = await client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : 'nexus://callback',
    );
    if (!launched) {
      throw Exception('No se pudo abrir la autenticación de Google.');
    }
    // Session completes asynchronously via onAuthStateChange
    return null;
  }

  Future<void> signOut() async {
    if (!_ready) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    try {
      await client.auth.signOut();
    } catch (_) {}
  }

  Future<GlobalUser> ensureProfile(
    User user, {
    String? fallbackName,
  }) async {
    final existing = await client
        .from('nexus_profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (existing != null) {
      return _profileToGlobalUser(existing);
    }

    final name = fallbackName ??
        (user.userMetadata?['global_name'] as String?) ??
        (user.email?.split('@').first ?? 'Explorador Nexus');
    final inserted = await client
        .from('nexus_profiles')
        .insert({
          'id': user.id,
          'email': user.email ?? '',
          'global_name': name,
          'onboarding_completed': true,
        })
        .select()
        .single();
    return _profileToGlobalUser(inserted);
  }

  Future<GlobalUser?> fetchCurrentProfile() async {
    final user = authUser;
    if (user == null) return null;
    return ensureProfile(user);
  }

  Future<GlobalUser?> updateProfile({
    String? globalName,
    String? avatarCharacter,
    String? avatarColor,
    List<String>? interests,
    String? city,
    String? country,
    String? region,
    bool? onboardingCompleted,
  }) async {
    final user = authUser;
    if (user == null) return null;
    final payload = <String, dynamic>{};
    if (globalName != null) payload['global_name'] = globalName;
    if (avatarCharacter != null) payload['avatar_character'] = avatarCharacter;
    if (avatarColor != null) payload['avatar_color'] = avatarColor;
    if (interests != null) payload['interests'] = interests;
    if (city != null) payload['city'] = city;
    if (country != null) payload['country'] = country;
    if (region != null) payload['region'] = region;
    if (onboardingCompleted != null) {
      payload['onboarding_completed'] = onboardingCompleted;
    }
    if (payload.isEmpty) return fetchCurrentProfile();
    final updated = await client
        .from('nexus_profiles')
        .update(payload)
        .eq('id', user.id)
        .select()
        .single();
    return _profileToGlobalUser(updated);
  }

  GlobalUser _profileToGlobalUser(Map<String, dynamic> row) {
    return GlobalUser(
      id: row['id'] as String,
      email: (row['email'] as String?) ?? '',
      globalName: (row['global_name'] as String?) ?? 'Explorador Nexus',
      avatarColor: (row['avatar_color'] as String?) ?? '#F97316',
      avatarCharacter: (row['avatar_character'] as String?) ?? 'kitsune',
      interests: List<String>.from((row['interests'] as List?) ?? const []),
      city: (row['city'] as String?) ?? 'Cochabamba',
      country: (row['country'] as String?) ?? 'Bolivia',
      region: (row['region'] as String?) ?? 'bolivia',
      onboardingCompleted: row['onboarding_completed'] != false,
      isPremium: row['is_premium'] == true,
      coinBalance: (row['coin_balance'] as num?)?.toInt() ?? 350,
      ownedItemIds: const ['stickers_anime_pro'],
      blockedUserIds: const [],
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // COMMUNITIES
  // ---------------------------------------------------------------------------

  Future<List<Community>> fetchCommunities({String query = ''}) async {
    final rows = await client
        .from('nexus_communities')
        .select()
        .order('member_count', ascending: false);
    final q = query.trim().toLowerCase();
    return rows
        .map<Community>(
          (r) => Community(
            id: r['id'] as String,
            slug: (r['slug'] as String?) ?? (r['id'] as String),
            name: (r['name'] as String?) ?? 'Comunidad',
            tagline: (r['tagline'] as String?) ?? '',
            description: (r['description'] as String?) ?? '',
            category: (r['category'] as String?) ?? 'Comunidad',
            primaryColor: (r['primary_color'] as String?) ?? '#5B5BD6',
            accentColor: (r['accent_color'] as String?) ?? '#D9A441',
            iconEmoji: (r['icon_emoji'] as String?) ?? 'sparkles',
            bannerUrl: r['banner_url'] as String?,
            memberCount: (r['member_count'] as num?)?.toInt() ?? 1,
            postsCount: (r['posts_count'] as num?)?.toInt() ?? 0,
            isJoined: true,
          ),
        )
        .where((c) {
          if (q.isEmpty) return true;
          return c.name.toLowerCase().contains(q) ||
              c.category.toLowerCase().contains(q);
        })
        .toList();
  }

  Future<Community> createCommunity({
    required String name,
    required String tagline,
    required String description,
    required String category,
    required String primaryColor,
    required String accentColor,
    required String iconEmoji,
  }) async {
    final id = 'comm_${DateTime.now().millisecondsSinceEpoch}';
    final slug =
        '${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-$id';
    final row = await client
        .from('nexus_communities')
        .insert({
          'id': id,
          'slug': slug,
          'name': name,
          'tagline': tagline,
          'description': description,
          'category': category,
          'primary_color': primaryColor,
          'accent_color': accentColor,
          'icon_emoji': iconEmoji,
          'created_by': authUser?.id,
        })
        .select()
        .single();

    // Auto-create a WhatsApp-style default chat group for the new community
    if (authUser != null) {
      try {
        await client.from('nexus_chat_threads').insert({
          'id': 'wa_$id',
          'community_id': id,
          'community_name': name,
          'accent_color': primaryColor,
          'title': 'Chat General • $name',
          'description': tagline.isNotEmpty ? tagline : description,
          'thread_type': 'public',
          'last_message_preview': 'Comunidad creada · ¡Saluda al grupo!',
          'last_sender_name': 'Nexus',
          'created_by': authUser!.id,
        });
      } catch (_) {}
    }

    return Community(
      id: row['id'] as String,
      slug: (row['slug'] as String?) ?? id,
      name: (row['name'] as String?) ?? name,
      tagline: (row['tagline'] as String?) ?? tagline,
      description: (row['description'] as String?) ?? description,
      category: (row['category'] as String?) ?? category,
      primaryColor: (row['primary_color'] as String?) ?? primaryColor,
      accentColor: (row['accent_color'] as String?) ?? accentColor,
      iconEmoji: (row['icon_emoji'] as String?) ?? iconEmoji,
      bannerUrl: row['banner_url'] as String?,
      memberCount: (row['member_count'] as num?)?.toInt() ?? 1,
      postsCount: (row['posts_count'] as num?)?.toInt() ?? 0,
      isJoined: true,
    );
  }

  // ---------------------------------------------------------------------------
  // EVENTS & RSVPS
  // ---------------------------------------------------------------------------

  Future<List<LocalEvent>> fetchEvents({
    String category = 'all',
    String region = 'all',
    String query = '',
  }) async {
    final rows = await client
        .from('nexus_events')
        .select()
        .order('starts_at', ascending: true);

    final myRsvps = <String, String?>{};
    final uid = authUser?.id;
    if (uid != null) {
      try {
        final rsvpRows = await client
            .from('nexus_event_rsvps')
            .select('event_id, showtime')
            .eq('user_id', uid);
        for (final r in rsvpRows) {
          myRsvps[r['event_id'] as String] = r['showtime'] as String?;
        }
      } catch (_) {}
    }

    final q = query.trim().toLowerCase();
    return rows
        .map<LocalEvent>((r) {
          final id = r['id'] as String;
          final isGoing = myRsvps.containsKey(id);
          return LocalEvent(
            id: id,
            city: (r['city'] as String?) ?? 'Cochabamba',
            country: (r['country'] as String?) ?? 'Bolivia',
            region: (r['region'] as String?) ?? 'bolivia',
            category: (r['category'] as String?) ?? 'evento',
            title: (r['title'] as String?) ?? '',
            subtitle: (r['subtitle'] as String?) ?? '',
            description: (r['description'] as String?) ?? '',
            venue: (r['venue'] as String?) ?? '',
            zone: (r['zone'] as String?) ?? '',
            address: (r['address'] as String?) ?? '',
            hostName: (r['host_name'] as String?) ?? 'Comunidad Nexus',
            latitude: (r['latitude'] as num?)?.toDouble() ?? -17.3895,
            longitude: (r['longitude'] as num?)?.toDouble() ?? -66.1568,
            startsAt: DateTime.tryParse((r['starts_at'] as String?) ?? ''),
            dateDay: (r['date_day'] as String?) ?? '28',
            dateMonth: (r['date_month'] as String?) ?? 'NOV',
            timeLabel: (r['time_label'] as String?) ?? '19:30',
            priceLabel: (r['price_label'] as String?) ?? 'Gratuito',
            coverImageUrl: r['cover_image_url'] as String?,
            cinemaFormat: r['cinema_format'] as String?,
            showtimes: List<String>.from((r['showtimes'] as List?) ?? const []),
            goingCount: (r['going_count'] as num?)?.toInt() ?? 1,
            isGoing: isGoing,
            myShowtime: myRsvps[id],
            isFeatured: r['is_featured'] == true,
          );
        })
        .where((e) {
          if (category != 'all' && e.category != category) return false;
          if (region != 'all' && e.region != region) return false;
          if (q.isNotEmpty &&
              !e.title.toLowerCase().contains(q) &&
              !e.venue.toLowerCase().contains(q) &&
              !e.city.toLowerCase().contains(q)) {
            return false;
          }
          return true;
        })
        .toList();
  }

  Future<String?> uploadEventCover(Uint8List bytes, String fileName) async {
    if (!_ready) return null;
    try {
      final ext = fileName.contains('.') ? fileName.split('.').last : 'jpg';
      final path =
          'events/cover_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await client.storage.from('reamino-media').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: ext.toLowerCase() == 'png'
                  ? 'image/png'
                  : 'image/jpeg',
            ),
          );
      return client.storage.from('reamino-media').getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }

  Future<void> createEvent({
    required String title,
    required String subtitle,
    required String description,
    required String category,
    required String region,
    required String city,
    required String country,
    required String venue,
    required String zone,
    required String dateDay,
    required String dateMonth,
    required String timeLabel,
    required String priceLabel,
    String? coverImageUrl,
    List<String> showtimes = const [],
  }) async {
    final id = 'ev_${DateTime.now().millisecondsSinceEpoch}';
    final user = authUser;
    await client.from('nexus_events').insert({
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'category': category,
      'region': region,
      'city': city,
      'country': country,
      'venue': venue,
      'zone': zone,
      'address': zone,
      'host_name': (user?.userMetadata?['global_name'] as String?) ?? 'NEXUS',
      'date_day': dateDay,
      'date_month': dateMonth,
      'time_label': timeLabel,
      'price_label': priceLabel,
      'cover_image_url': coverImageUrl,
      'showtimes': showtimes.isNotEmpty ? showtimes : [timeLabel],
      'going_count': 1,
      'is_featured': false,
      'created_by': user?.id,
    });
  }

  Future<LocalEvent> toggleEventRsvp(
    LocalEvent ev, {
    String? showtime,
  }) async {
    final uid = authUser?.id;
    final nextGoing = !ev.isGoing;
    if (uid != null) {
      if (nextGoing) {
        await client.from('nexus_event_rsvps').upsert({
          'event_id': ev.id,
          'user_id': uid,
          'showtime': showtime ??
              (ev.showtimes.isNotEmpty ? ev.showtimes.first : ev.timeLabel),
        });
      } else {
        await client
            .from('nexus_event_rsvps')
            .delete()
            .eq('event_id', ev.id)
            .eq('user_id', uid);
      }
    }
    return LocalEvent(
      id: ev.id,
      city: ev.city,
      country: ev.country,
      region: ev.region,
      category: ev.category,
      title: ev.title,
      subtitle: ev.subtitle,
      description: ev.description,
      venue: ev.venue,
      zone: ev.zone,
      address: ev.address,
      hostName: ev.hostName,
      latitude: ev.latitude,
      longitude: ev.longitude,
      startsAt: ev.startsAt,
      dateDay: ev.dateDay,
      dateMonth: ev.dateMonth,
      timeLabel: ev.timeLabel,
      priceLabel: ev.priceLabel,
      coverImageUrl: ev.coverImageUrl,
      cinemaFormat: ev.cinemaFormat,
      showtimes: ev.showtimes,
      goingCount: (ev.goingCount + (nextGoing ? 1 : -1)).clamp(0, 99999),
      isGoing: nextGoing,
      myShowtime: nextGoing ? (showtime ?? ev.timeLabel) : null,
      sponsor: ev.sponsor,
      isFeatured: ev.isFeatured,
    );
  }

  // ---------------------------------------------------------------------------
  // WHATSAPP-STYLE COMMUNITY CHATS + SUPABASE REALTIME
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchChatThreads() async {
    final rows = await client
        .from('nexus_chat_threads')
        .select()
        .order('last_message_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> createChatThread({
    String? communityId,
    required String communityName,
    required String accentColor,
    required String title,
    required String description,
    String threadType = 'public',
  }) async {
    final id = 'wa_${DateTime.now().millisecondsSinceEpoch}';
    final row = await client
        .from('nexus_chat_threads')
        .insert({
          'id': id,
          'community_id': communityId,
          'community_name': communityName,
          'accent_color': accentColor,
          'title': title,
          'description': description,
          'thread_type': threadType,
          'last_message_preview':
              description.isNotEmpty ? description : 'Grupo creado',
          'last_sender_name': 'Nexus',
          'created_by': authUser?.id,
        })
        .select()
        .single();
    return Map<String, dynamic>.from(row);
  }

  Future<List<ChatMessage>> fetchChatMessages(String threadId) async {
    final rows = await client
        .from('nexus_chat_messages')
        .select()
        .eq('thread_id', threadId)
        .order('created_at', ascending: true)
        .limit(120);
    return rows.map<ChatMessage>(_rowToChatMessage).toList();
  }

  Future<ChatMessage> sendChatMessage({
    required String threadId,
    required String senderName,
    required String senderAvatarColor,
    required String senderAvatarCharacter,
    required String content,
    String messageType = 'text',
    String? mediaUrl,
    int? durationSec,
    String? replyToMessageId,
  }) async {
    final uid = authUser?.id;
    final row = await client
        .from('nexus_chat_messages')
        .insert({
          'thread_id': threadId,
          'sender_user_id': uid,
          'sender_name': senderName,
          'sender_avatar_color': senderAvatarColor,
          'sender_avatar_character': senderAvatarCharacter,
          'message_type': messageType,
          'content': content,
          'media_url': mediaUrl,
          'duration_sec': durationSec,
          'reply_to_message_id': replyToMessageId,
        })
        .select()
        .single();

    // Update thread preview in cloud
    try {
      await client
          .from('nexus_chat_threads')
          .update({
            'last_message_preview': content,
            'last_sender_name': senderName,
            'last_message_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', threadId);
    } catch (_) {}

    return _rowToChatMessage(row);
  }

  RealtimeChannel subscribeToThreadMessages(
    String threadId,
    void Function(ChatMessage message) onMessage,
  ) {
    final channel = client.channel('nexus_chat:$threadId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'nexus_chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'thread_id',
            value: threadId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isNotEmpty) {
              onMessage(_rowToChatMessage(record));
            }
          },
        )
        .subscribe();
    return channel;
  }

  RealtimeChannel subscribeToThreads(void Function() onChange) {
    final channel = client.channel('nexus_threads_hub');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'nexus_chat_threads',
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  ChatMessage _rowToChatMessage(Map<String, dynamic> r) {
    return ChatMessage(
      id: (r['id'] ?? '').toString(),
      threadId: (r['thread_id'] as String?) ?? '',
      senderUserId: (r['sender_user_id'] ?? '').toString(),
      senderName: (r['sender_name'] as String?) ?? 'Usuario',
      senderAvatarColor: (r['sender_avatar_color'] as String?) ?? '#5B5BD6',
      senderAvatarCharacter:
          (r['sender_avatar_character'] as String?) ?? 'kitsune',
      messageType: (r['message_type'] as String?) ?? 'text',
      content: (r['content'] as String?) ?? '',
      mediaUrl: r['media_url'] as String?,
      durationSec: (r['duration_sec'] as num?)?.toInt(),
      replyToMessageId: r['reply_to_message_id'] as String?,
      createdAt: DateTime.tryParse((r['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
