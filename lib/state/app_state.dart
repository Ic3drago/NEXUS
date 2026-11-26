import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/ws_client.dart';
import '../core/services/supabase_service.dart';
import '../core/theme/app_theme.dart';
import '../models/models.dart';

/// User-molded visual & behavioral configuration (unlocked via Spark Pass Pro).
class AppCustomization {
  const AppCustomization({
    this.accentHex = '#F97316',
    this.cardRadius = 20.0,
    this.density = 'balanced', // 'zen' | 'balanced' | 'compact'
    this.startupTab = 0, // 0 Explorar | 1 Mis Eventos | 2 Comunidades | 3 Perfil
    this.focusMode = false,
    this.showLiveStrip = true,
    this.showCommunitiesInExplore = false,
    this.enableGlow = true,
  });

  final String accentHex;
  final double cardRadius;
  final String density;
  final int startupTab;
  final bool focusMode;
  final bool showLiveStrip;
  final bool showCommunitiesInExplore;
  final bool enableGlow;

  Color get accentColor => parseHexColor(accentHex, fallback: AppTheme.brandAmber);

  double get verticalGap => switch (density) {
        'zen' => 22.0,
        'compact' => 10.0,
        _ => 14.0,
      };

  double get cardPadding => switch (density) {
        'zen' => 18.0,
        'compact' => 11.0,
        _ => 14.0,
      };

  AppCustomization copyWith({
    String? accentHex,
    double? cardRadius,
    String? density,
    int? startupTab,
    bool? focusMode,
    bool? showLiveStrip,
    bool? showCommunitiesInExplore,
    bool? enableGlow,
  }) {
    return AppCustomization(
      accentHex: accentHex ?? this.accentHex,
      cardRadius: cardRadius ?? this.cardRadius,
      density: density ?? this.density,
      startupTab: startupTab ?? this.startupTab,
      focusMode: focusMode ?? this.focusMode,
      showLiveStrip: showLiveStrip ?? this.showLiveStrip,
      showCommunitiesInExplore:
          showCommunitiesInExplore ?? this.showCommunitiesInExplore,
      enableGlow: enableGlow ?? this.enableGlow,
    );
  }

  Map<String, dynamic> toJson() => {
        'accentHex': accentHex,
        'cardRadius': cardRadius,
        'density': density,
        'startupTab': startupTab,
        'focusMode': focusMode,
        'showLiveStrip': showLiveStrip,
        'showCommunitiesInExplore': showCommunitiesInExplore,
        'enableGlow': enableGlow,
      };

  factory AppCustomization.fromJson(Map<String, dynamic> j) => AppCustomization(
        accentHex: (j['accentHex'] as String?) ?? '#F97316',
        cardRadius: (j['cardRadius'] as num?)?.toDouble() ?? 20.0,
        density: (j['density'] as String?) ?? 'balanced',
        startupTab: ((j['startupTab'] as num?)?.toInt() ?? 0).clamp(0, 3),
        focusMode: j['focusMode'] == true,
        showLiveStrip: j['showLiveStrip'] != false,
        showCommunitiesInExplore: j['showCommunitiesInExplore'] == true,
        enableGlow: j['enableGlow'] != false,
      );
}

class AppState extends ChangeNotifier {
  AppState()
    : api = ApiClient(baseUrl: AppConfig.defaultBaseUrl()),
      ws = WsClient();

  final ApiClient api;
  final WsClient ws;

  bool initialized = false;
  bool isOfflineDemo = false;
  bool demoPremiumEnabled = false;
  bool showWelcomeEntrance = false;
  bool coachMarksSeen = false;
  ThemeMode themeMode = ThemeMode.dark;
  AppCustomization customization = const AppCustomization();

  GlobalUser? currentUser;
  List<Community> myCommunities = [];
  List<Community> exploreCommunities = [];
  BroadcastItem? latestLiveBroadcast;

  StreamSubscription<Map<String, dynamic>>? _wsSub;
  StreamSubscription<AuthState>? _sbAuthSub;

  bool get isAuthenticated => currentUser != null && api.accessToken != null;
  bool get isPremiumActive =>
      (currentUser?.isPremium ?? false) || demoPremiumEnabled;

  Future<void> setBaseUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    api.baseUrl = trimmed;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('reamino_base_url', trimmed);
    } catch (_) {}
    notifyListeners();
  }

  /// Instant offline demo entry so anyone installing the APK can explore
  /// communities, WhatsApp chats, Cinema HD, Spotify Music & Free Library
  /// without needing a PC backend IP.
  Future<void> enterOfflineDemoMode({bool asLeader = false}) async {
    isOfflineDemo = true;
    api.accessToken = 'offline_demo_token';
    api.refreshToken = null;
    currentUser = GlobalUser(
      id: asLeader ? 'demo_leader_1' : 'demo_user_1',
      email: asLeader ? 'lider@reamino.app' : 'usuario@reamino.app',
      globalName: asLeader ? 'Alex Líder' : 'Explorador Nexus',
      avatarColor: '#F97316',
      avatarCharacter: asLeader ? 'kitsune' : 'samurai',
      interests: const ['Anime & Manga', 'Música', 'Eventos'],
      city: 'Cochabamba',
      country: 'Bolivia',
      region: 'bolivia',
      onboardingCompleted: true,
      isPremium: asLeader,
      coinBalance: asLeader ? 1250 : 320,
      ownedItemIds: const ['stickers_anime_pro'],
      blockedUserIds: const [],
      createdAt: DateTime.now(),
    );
    final demoComms = [
      Community(
        id: 'comm_anime',
        slug: 'anime-manga-es',
        name: 'Anime & Manga ES',
        tagline: 'Estrenos, manga semanal, watch parties y debates',
        description: 'Comunidad principal de anime, manga y cine nocturno.',
        category: 'Anime y Manga',
        primaryColor: '#F97316',
        accentColor: '#7C83FF',
        iconEmoji: 'sparkles',
        bannerUrl:
            'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1100&q=80',
        memberCount: 1240,
        postsCount: 86,
        isJoined: true,
      ),
      Community(
        id: 'comm_cbba',
        slug: 'comunidad-cochabamba',
        name: 'Comunidad Cochabamba',
        tagline: 'Meetups presenciales, recitales y salidas grupales',
        description: 'Encuentros locales y eventos con mapa y check-in QR.',
        category: 'Eventos',
        primaryColor: '#5B5BD6',
        accentColor: '#D9A441',
        iconEmoji: 'city',
        bannerUrl:
            'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=1100&q=80',
        memberCount: 890,
        postsCount: 54,
        isJoined: true,
      ),
      Community(
        id: 'comm_music',
        slug: 'musica-spotify-live',
        name: 'Música & DJs Live',
        tagline: 'Comparte playlists de Spotify y sesiones en vivo',
        description: 'Salas de música, soundboard y recomendaciones.',
        category: 'Música',
        primaryColor: '#1DB954',
        accentColor: '#34D399',
        iconEmoji: 'music',
        bannerUrl:
            'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?auto=format&fit=crop&w=1100&q=80',
        memberCount: 640,
        postsCount: 42,
        isJoined: true,
      ),
    ];
    if (SupabaseService.instance.isReady) {
      try {
        final cloudComms = await SupabaseService.instance.fetchCommunities();
        if (cloudComms.isNotEmpty) {
          myCommunities = cloudComms;
          exploreCommunities = cloudComms;
          showWelcomeEntrance = true;
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    myCommunities = demoComms;
    exploreCommunities = demoComms;
    showWelcomeEntrance = true;
    notifyListeners();
  }

  Future<void> init() async {
    try {
      await SupabaseService.instance.init();
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString('reamino_base_url');
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        api.baseUrl = savedUrl.trim();
      }
      final savedTheme = prefs.getString('reamino_theme_mode');
      if (savedTheme == 'light') themeMode = ThemeMode.light;
      if (savedTheme == 'dark') themeMode = ThemeMode.dark;
      coachMarksSeen = prefs.getBool('reamino_coach_marks_seen') ?? false;
      demoPremiumEnabled = prefs.getBool('nexus_demo_premium') ?? false;
      final rawCustom = prefs.getString('reamino_app_customization_v1');
      if (rawCustom != null && rawCustom.isNotEmpty) {
        try {
          customization = AppCustomization.fromJson(
            Map<String, dynamic>.from(jsonDecode(rawCustom) as Map),
          );
        } catch (_) {}
      }

      // Restore Supabase Auth session directly over HTTPS (no PC IP needed)
      if (SupabaseService.instance.isReady) {
        _sbAuthSub?.cancel();
        _sbAuthSub = SupabaseService.instance.client.auth.onAuthStateChange
            .listen((authState) async {
          if (authState.event == AuthChangeEvent.signedIn &&
              authState.session != null &&
              currentUser == null) {
            try {
              final profile =
                  await SupabaseService.instance.fetchCurrentProfile();
              if (profile != null) {
                currentUser = profile;
                api.accessToken = authState.session!.accessToken;
                isOfflineDemo = false;
                showWelcomeEntrance = true;
                await loadCommunities();
                notifyListeners();
              }
            } catch (_) {}
          } else if (authState.event == AuthChangeEvent.signedOut &&
              !isOfflineDemo &&
              currentUser != null) {
            currentUser = null;
            api.accessToken = null;
            notifyListeners();
          }
        });
      }
      if (SupabaseService.instance.isReady &&
          SupabaseService.instance.authUser != null) {
        try {
          final profile = await SupabaseService.instance
              .fetchCurrentProfile()
              .timeout(const Duration(seconds: 4));
          if (profile != null) {
            currentUser = profile;
            api.accessToken =
                SupabaseService.instance.client.auth.currentSession?.accessToken ??
                'supabase_session';
            isOfflineDemo = false;
            await loadCommunities();
          }
        } catch (_) {}
      }

      _wsSub = ws.events.listen((event) {
        if (event['type'] == 'community.broadcast' &&
            event['broadcast'] is Map) {
          latestLiveBroadcast = BroadcastItem.fromJson(
            Map<String, dynamic>.from(event['broadcast'] as Map),
          );
          notifyListeners();
        }
      });
    } catch (_) {
      // Never leave the app stuck on the splash/white screen
    } finally {
      initialized = true;
      notifyListeners();
    }
  }

  Future<void> toggleThemeMode() async {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'reamino_theme_mode',
      themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (themeMode == mode) return;
    themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'reamino_theme_mode',
      themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    notifyListeners();
  }

  Future<void> updateCustomization(AppCustomization next) async {
    customization = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'reamino_app_customization_v1',
      jsonEncode(next.toJson()),
    );
    notifyListeners();
  }

  Future<void> completeCoachMarks() async {
    if (coachMarksSeen) return;
    coachMarksSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reamino_coach_marks_seen', true);
    notifyListeners();
  }

  Future<void> replayCoachMarks() async {
    coachMarksSeen = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reamino_coach_marks_seen', false);
    notifyListeners();
  }

  Future<void> skipOnboarding() async {
    if (currentUser == null) return;
    try {
      await updatePreferences(
        onboardingCompleted: true,
        interests: currentUser!.interests.isNotEmpty
            ? currentUser!.interests
            : const ['Anime & Manga', 'Tech & Dev'],
      );
    } catch (_) {
      currentUser = currentUser!.copyWith(onboardingCompleted: true);
      notifyListeners();
    }
  }

  Future<void> loginWithGoogle() async {
    final profile = await SupabaseService.instance.signInWithGoogle();
    if (profile != null) {
      currentUser = profile;
      api.accessToken =
          SupabaseService.instance.client.auth.currentSession?.accessToken ??
          'supabase_session';
      isOfflineDemo = false;
      showWelcomeEntrance = true;
      await loadCommunities();
      notifyListeners();
    }
  }

  Future<void> login({required String email, required String password}) async {
    if (SupabaseService.instance.isReady) {
      final profile = await SupabaseService.instance.signIn(
        email: email,
        password: password,
      );
      currentUser = profile;
      api.accessToken =
          SupabaseService.instance.client.auth.currentSession?.accessToken ??
          'supabase_session';
      isOfflineDemo = false;
      showWelcomeEntrance = true;
      await loadCommunities();
      notifyListeners();
      return;
    }
    final data = await api.post(
      '/api/v1/auth/login',
      body: {'email': email, 'password': password},
      includeAuth: false,
    );
    showWelcomeEntrance = true;
    await _applyAuthResponse(data);
  }

  Future<void> register({
    required String email,
    required String password,
    required String globalName,
  }) async {
    if (SupabaseService.instance.isReady) {
      final profile = await SupabaseService.instance.signUp(
        email: email,
        password: password,
        globalName: globalName,
      );
      if (profile == null) {
        throw Exception(
          'Cuenta creada. Revisa tu correo para confirmarla y luego inicia sesión.',
        );
      }
      currentUser = profile;
      api.accessToken =
          SupabaseService.instance.client.auth.currentSession?.accessToken ??
          'supabase_session';
      isOfflineDemo = false;
      showWelcomeEntrance = true;
      await loadCommunities();
      notifyListeners();
      return;
    }
    final data = await api.post(
      '/api/v1/auth/register',
      body: {'email': email, 'password': password, 'globalName': globalName},
      includeAuth: false,
    );
    showWelcomeEntrance =
        false; // Onboarding runs first, then Welcome animation!
    await _applyAuthResponse(data);
  }

  void completeWelcomeEntrance() {
    if (!showWelcomeEntrance) return;
    showWelcomeEntrance = false;
    notifyListeners();
  }

  Future<void> updatePreferences({
    String? avatarCharacter,
    String? avatarColor,
    List<String>? interests,
    String? city,
    String? country,
    String? region,
    bool? onboardingCompleted,
    bool triggerWelcome = false,
  }) async {
    final res = await api.patch(
      '/api/v1/auth/preferences',
      body: {
        'avatarCharacter': ?avatarCharacter,
        'avatarColor': ?avatarColor,
        'interests': ?interests,
        'city': ?city,
        'country': ?country,
        'region': ?region,
        'onboardingCompleted': ?onboardingCompleted,
      },
    );
    currentUser = GlobalUser.fromJson(
      Map<String, dynamic>.from(res['user'] as Map),
    );
    if (triggerWelcome) {
      showWelcomeEntrance = true;
    }
    notifyListeners();
  }

  void applyUpdatedUser(GlobalUser updated) {
    currentUser = updated;
    notifyListeners();
  }

  Future<void> _applyAuthResponse(Map<String, dynamic> data) async {
    api.accessToken = data['accessToken'] as String;
    api.refreshToken = data['refreshToken'] as String;
    currentUser = GlobalUser.fromJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('reamino_access', api.accessToken!);
    await prefs.setString('reamino_refresh', api.refreshToken!);

    ws.connect(baseUrl: api.baseUrl, accessToken: api.accessToken!);
    await loadCommunities();
    notifyListeners();
  }

  Future<void> refreshSession() async {
    final me = await api.get('/api/v1/auth/me');
    currentUser = GlobalUser.fromJson(
      Map<String, dynamic>.from(me['user'] as Map),
    );
    ws.connect(baseUrl: api.baseUrl, accessToken: api.accessToken!);
    await loadCommunities();
    notifyListeners();
  }

  Future<void> loadCommunities({String query = ''}) async {
    if (SupabaseService.instance.isReady) {
      try {
        final cloud = await SupabaseService.instance.fetchCommunities(
          query: query,
        );
        if (cloud.isNotEmpty) {
          myCommunities = cloud;
          exploreCommunities = cloud;
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    final results = await Future.wait([
      api.get('/api/v1/communities/mine'),
      api.get(
        '/api/v1/communities',
        query: query.isEmpty ? null : {'q': query},
      ),
    ]);

    myCommunities = ((results[0]['communities'] as List?) ?? const [])
        .map((e) => Community.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    exploreCommunities = ((results[1]['communities'] as List?) ?? const [])
        .map((e) => Community.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    notifyListeners();
  }

  Future<Community> joinCommunity(
    String communityId, {
    String? nickname,
  }) async {
    final res = await api.post(
      '/api/v1/communities/$communityId/join',
      body: nickname != null && nickname.trim().isNotEmpty
          ? {'nickname': nickname.trim()}
          : null,
    );
    await loadCommunities();
    return Community.fromJson(
      Map<String, dynamic>.from(res['community'] as Map),
    );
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
    if (SupabaseService.instance.isReady &&
        SupabaseService.instance.authUser != null) {
      final created = await SupabaseService.instance.createCommunity(
        name: name,
        tagline: tagline,
        description: description,
        category: category,
        primaryColor: primaryColor,
        accentColor: accentColor,
        iconEmoji: iconEmoji,
      );
      await loadCommunities();
      return created;
    }
    final res = await api.post(
      '/api/v1/communities',
      body: {
        'name': name,
        'tagline': tagline,
        'description': description,
        'category': category,
        'primaryColor': primaryColor,
        'accentColor': accentColor,
        'iconEmoji': iconEmoji,
      },
    );
    await loadCommunities();
    return Community.fromJson(
      Map<String, dynamic>.from(res['community'] as Map),
    );
  }

  void updateCoinBalance(int newBalance) {
    if (currentUser == null) return;
    currentUser = currentUser!.copyWith(coinBalance: newBalance);
    notifyListeners();
  }

  /// Temporary QA/testing toggle to simulate Premium status locally.
  Future<void> toggleDemoPremium(bool enabled) async {
    demoPremiumEnabled = enabled;
    if (currentUser != null) {
      currentUser = currentUser!.copyWith(isPremium: enabled);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nexus_demo_premium', enabled);
    } catch (_) {}
    notifyListeners();
  }

  void updateCosmetics({
    int? coinBalance,
    String? equippedFrameId,
    bool clearFrame = false,
    String? equippedBubbleId,
    bool clearBubble = false,
    List<String>? ownedItemIds,
  }) {
    if (currentUser == null) return;
    currentUser = currentUser!.copyWith(
      coinBalance: coinBalance,
      equippedFrameId: equippedFrameId,
      clearFrame: clearFrame,
      equippedBubbleId: equippedBubbleId,
      clearBubble: clearBubble,
      ownedItemIds: ownedItemIds,
    );
    notifyListeners();
  }

  void clearLiveBroadcast() {
    latestLiveBroadcast = null;
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await api.delete('/api/v1/auth/me');
    await logout();
  }

  Future<void> logout({bool silent = false, bool allDevices = false}) async {
    await SupabaseService.instance.signOut();
    isOfflineDemo = false;
    if (!silent &&
        api.accessToken != null &&
        api.accessToken != 'offline_demo_token' &&
        api.accessToken != 'supabase_session') {
      try {
        await api.post(
          allDevices ? '/api/v1/auth/logout-all' : '/api/v1/auth/logout',
          body: {'refreshToken': api.refreshToken ?? ''},
          retryAuth: false,
        );
      } catch (_) {}
    }
    ws.disconnect();
    api.accessToken = null;
    api.refreshToken = null;
    currentUser = null;
    myCommunities = [];
    exploreCommunities = [];
    latestLiveBroadcast = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('reamino_access');
    await prefs.remove('reamino_refresh');

    if (!silent) notifyListeners();
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _sbAuthSub?.cancel();
    ws.dispose();
    super.dispose();
  }
}
