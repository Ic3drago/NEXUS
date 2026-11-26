import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/ws_client.dart';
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
  bool showWelcomeEntrance = false;
  bool coachMarksSeen = false;
  ThemeMode themeMode = ThemeMode.dark;
  AppCustomization customization = const AppCustomization();

  GlobalUser? currentUser;
  List<Community> myCommunities = [];
  List<Community> exploreCommunities = [];
  BroadcastItem? latestLiveBroadcast;

  StreamSubscription<Map<String, dynamic>>? _wsSub;

  bool get isAuthenticated => currentUser != null && api.accessToken != null;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('reamino_base_url');
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      api.baseUrl = savedUrl.trim();
    }
    final savedTheme = prefs.getString('reamino_theme_mode');
    if (savedTheme == 'light') themeMode = ThemeMode.light;
    if (savedTheme == 'dark') themeMode = ThemeMode.dark;
    coachMarksSeen = prefs.getBool('reamino_coach_marks_seen') ?? false;
    final rawCustom = prefs.getString('reamino_app_customization_v1');
    if (rawCustom != null && rawCustom.isNotEmpty) {
      try {
        customization = AppCustomization.fromJson(
          Map<String, dynamic>.from(jsonDecode(rawCustom) as Map),
        );
      } catch (_) {}
    }

    api.onTokensRefreshed = (access, refresh) async {
      final p = await SharedPreferences.getInstance();
      await p.setString('reamino_access', access);
      await p.setString('reamino_refresh', refresh);
    };

    final access = prefs.getString('reamino_access');
    final refresh = prefs.getString('reamino_refresh');
    if (access != null && access.isNotEmpty) {
      api.accessToken = access;
      api.refreshToken = refresh;
      try {
        await refreshSession();
      } catch (_) {
        await logout(silent: true);
      }
    }

    _wsSub = ws.events.listen((event) {
      if (event['type'] == 'community.broadcast' && event['broadcast'] is Map) {
        latestLiveBroadcast = BroadcastItem.fromJson(
          Map<String, dynamic>.from(event['broadcast'] as Map),
        );
        notifyListeners();
      }
    });

    initialized = true;
    notifyListeners();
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

  Future<void> login({required String email, required String password}) async {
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
    if (!silent && api.accessToken != null) {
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
    ws.dispose();
    super.dispose();
  }
}
