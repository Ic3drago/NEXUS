import 'dart:io';
import 'dart:math' as math;

import 'package:amino/core/theme/app_theme.dart';
import 'package:amino/models/models.dart';
import 'package:amino/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend_transport.dart';

const Size kViewportCompact = Size(360, 780);
const Size kViewportMobile = Size(390, 844);

/// Matches Unicode pictographs, emojis, dingbats, keycaps, and star symbols (`⭐`, `★`, `✨`).
final RegExp kUnicodeEmojiRegex = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2300}-\u{23FF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{20E3}]',
  unicode: true,
);

class E2eEnvironment {
  E2eEnvironment({
    required this.backend,
    required this.previousOverrides,
  });

  final FakeReAminoBackend backend;
  final HttpOverrides? previousOverrides;
  final List<String> launchedUrls = <String>[];

  void restore() {
    HttpOverrides.global = previousOverrides;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        );
  }
}

/// Installs deterministic SharedPreferences, HttpOverrides, and url_launcher mocks.
E2eEnvironment installE2eHarness({
  bool startWithJoinedCommunity = true,
  Map<String, Object> initialPrefs = const {},
  bool urlLauncherCanLaunch = true,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(initialPrefs);

  final backend = FakeReAminoBackend(
    startWithJoinedCommunity: startWithJoinedCommunity,
  );
  final prev = HttpOverrides.current;
  HttpOverrides.global = E2eHttpOverrides(backend);

  final env = E2eEnvironment(backend: backend, previousOverrides: prev);

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          if (call.method == 'canLaunch') {
            return urlLauncherCanLaunch;
          }
          if (call.method == 'launch' || call.method == 'launchUrl') {
            final args = call.arguments;
            if (args is Map && args['url'] is String) {
              env.launchedUrls.add(args['url'] as String);
            }
            return urlLauncherCanLaunch;
          }
          return null;
        },
      );

  return env;
}

Future<void> setViewport(
  WidgetTester tester,
  Size size, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  await tester.pump();
}

void resetViewport(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
}

/// Unmounts any active ReAminoApp / screen and disposes [AppState] so
/// `WsClient`'s 3-second reconnect timer is cancelled before test exit.
Future<void> unmountAndDispose(WidgetTester tester, [AppState? state]) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  state?.dispose();
  resetViewport(tester);
}

/// Captures `FlutterError` exceptions (such as `RenderFlex overflowed`) while
/// executing [action] and returns their string summaries.
Future<List<String>> captureFlutterErrors(
  WidgetTester tester,
  Future<void> Function() action,
) async {
  final captured = <String>[];
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    captured.add(details.exceptionAsString());
  };
  try {
    await action();
  } finally {
    FlutterError.onError = originalOnError;
  }
  return captured;
}

/// Pumps [widget] inside a themed [MaterialApp] with optional [Scaffold].
Future<void> pumpThemedScreen(
  WidgetTester tester, {
  required Widget child,
  ThemeMode themeMode = ThemeMode.dark,
  bool wrapInScaffold = false,
  double textScale = 1.0,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      themeMode: themeMode,
      theme: AppTheme.buildTheme(brightness: Brightness.light),
      darkTheme: AppTheme.buildTheme(brightness: Brightness.dark),
      builder: (context, widget) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: widget!,
        );
      },
      home: wrapInScaffold ? Scaffold(body: child) : child,
    ),
  );
  await tester.pump();
}

/// Computes WCAG 2.1 contrast ratio between two opaque/composited colors.
double contrastRatio(Color foreground, Color background) {
  final l1 = _relativeLuminance(foreground);
  final l2 = _relativeLuminance(background);
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

double _relativeLuminance(Color c) {
  double linearize(double channel) {
    return channel <= 0.03928
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = linearize(c.r);
  final g = linearize(c.g);
  final b = linearize(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/// Collects all rendered `Text` and `RichText` strings in the current widget tree.
List<String> collectRenderedStrings(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? widget.textSpan?.toPlainText();
    if (data != null && data.isNotEmpty) {
      out.add(data);
    }
  }
  for (final element in find.byType(RichText).evaluate()) {
    final widget = element.widget as RichText;
    final plain = widget.text.toPlainText();
    if (plain.isNotEmpty) {
      out.add(plain);
    }
  }
  return out;
}

/// Creates a logged-in [AppState] populated from [FakeReAminoBackend].
AppState createLoggedInAppState({
  bool isPremium = true,
  int coinBalance = 680,
  String city = 'Cochabamba',
  String country = 'Bolivia',
  String region = 'bolivia',
  bool onboardingCompleted = true,
  List<Community>? myCommunities,
  List<Community>? exploreCommunities,
}) {
  final state = AppState();
  state.initialized = true;
  state.api.accessToken = 'tok_access_usr_leader_01';
  state.api.refreshToken = 'tok_refresh_usr_leader_01';
  state.currentUser = GlobalUser(
    id: 'usr_leader_01',
    email: 'lider@reamino.app',
    globalName: 'Akira (Líder Agente)',
    avatarColor: '#5B5BD6',
    avatarCharacter: 'samurai',
    interests: const ['Anime & Manga', 'Tech & Dev', 'Cine & Festivales'],
    city: city,
    country: country,
    region: region,
    onboardingCompleted: onboardingCompleted,
    isPremium: isPremium,
    premiumPlan: isPremium ? 'annual' : null,
    coinBalance: coinBalance,
    equippedFrameId: isPremium ? 'frame_gold' : null,
    equippedBubbleId: isPremium ? 'bubble_gold' : null,
    ownedItemIds: isPremium ? const ['frame_gold', 'bubble_gold'] : const [],
    blockedUserIds: const [],
    createdAt: DateTime(2026, 1, 1),
  );
  final comm = sampleCommunity();
  final comm2 = sampleCommunity2();
  state.myCommunities = myCommunities ?? [comm];
  state.exploreCommunities = exploreCommunities ?? [comm, comm2];
  return state;
}

Community sampleCommunity2({bool isJoined = false}) {
  return Community(
    id: 'comm_tech_02',
    slug: 'tech-bolivia',
    name: 'Dev & Diseño Latam',
    tagline: 'Flutter, arquitectura y meetups locales',
    description: 'Charlas técnicas, workshops y comunidad open-source.',
    category: 'Tecnología',
    primaryColor: '#0D9488',
    accentColor: '#2DD4BF',
    bannerUrl:
        'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=1000',
    iconEmoji: 'code',
    memberCount: 92,
    postsCount: 15,
    isJoined: isJoined,
  );
}

CommunityProfile sampleProfile({
  String id = 'mem_leader_01',
  String role = 'owner',
  String nickname = 'Akira Sensei',
}) {
  return CommunityProfile(
    id: id,
    communityId: 'comm_anime_01',
    role: role,
    nickname: nickname,
    bio: 'Organizador de eventos y cine.',
    avatarColor: '#5B5BD6',
    avatarCharacter: 'samurai',
    isPremium: true,
    equippedFrameId: 'frame_gold',
    equippedBubbleId: 'bubble_gold',
    rep: 420,
    level: 6,
    nextLevelRep: 500,
    checkinStreak: 4,
    titles: const [TitleBadge(label: 'Curador Cine', color: '#5B5BD6')],
    isHidden: false,
    isBanned: false,
    followersCount: 18,
    followingCount: 5,
    isFollowing: false,
    joinedAt: DateTime(2026, 1, 2),
  );
}

Community sampleCommunity({bool isJoined = true}) {
  return Community(
    id: 'comm_anime_01',
    slug: 'anime-cbba',
    name: 'Anime & Manga Cbba',
    tagline: 'Reseñas, proyecciones y encuentros semanales',
    description: 'Espacio editorial para fans de anime, manga y cine.',
    category: 'Anime y Manga',
    primaryColor: '#5B5BD6',
    accentColor: '#7C83FF',
    bannerUrl:
        'https://images.unsplash.com/photo-1542051841857-5f90071e7989?w=1000',
    iconEmoji: 'torii',
    memberCount: 148,
    postsCount: 24,
    isJoined: isJoined,
    myProfile: isJoined ? sampleProfile() : null,
  );
}

LocalEvent sampleEvent({
  String id = 'evt_devfest_cbba_2026',
  String category = 'tech',
  String title = 'DevFest Cochabamba 2026',
  int goingCount = 142,
  bool isGoing = false,
  List<String> showtimes = const [],
  String? myShowtime,
  String? coverImageUrl =
      'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=1200',
  SponsorItem? sponsor,
}) {
  return LocalEvent(
    id: id,
    city: 'Cochabamba',
    country: 'Bolivia',
    region: 'bolivia',
    category: category,
    title: title,
    subtitle: 'Flutter, IA aplicada y arquitectura móvil',
    description: 'Conferencia anual de tecnología con charlas técnicas.',
    venue: 'Centro de Convenciones mARTadero',
    zone: 'Zona Central',
    address: 'Calle 27 de Agosto y Ollantay',
    hostName: 'GDG Cochabamba',
    latitude: -17.3935,
    longitude: -66.1570,
    googleCalendarUrl:
        'https://calendar.google.com/calendar/render?action=TEMPLATE&text=DevFest',
    osmUrl:
        'https://www.openstreetmap.org/?mlat=-17.3935&mlon=-66.1570#map=16/-17.3935/-66.1570',
    icsPath: '/api/v1/events/$id/calendar.ics',
    startsAt: DateTime(2026, 11, 28, 9, 0),
    dateDay: '28',
    dateMonth: 'NOV',
    timeLabel: '09:00 - 18:00',
    priceLabel: 'Gratuito',
    coverImageUrl: coverImageUrl,
    cinemaFormat: category == 'cine' ? 'IMAX · Sub' : null,
    showtimes: showtimes,
    goingCount: goingCount,
    isGoing: isGoing,
    myShowtime: myShowtime,
    sponsor: sponsor,
    isFeatured: true,
  );
}

PostItem samplePost({
  String id = 'post_blog_01',
  String postType = 'blog',
  String title = 'Guía de diseño editorial Luma para eventos',
  String wikiStatus = 'none',
}) {
  return PostItem(
    id: id,
    communityId: 'comm_anime_01',
    postType: postType,
    title: title,
    bodyBcuis:
        '[BC] Tipografía y aire visual\nUn diseño sereno prioriza lectura clara.',
    coverImageUrl:
        'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1000',
    tags: const ['Diseño', 'Editorial'],
    wikiAttributes: postType == 'wiki'
        ? const <String, String>{
            'Estudio': 'Studio Ghibli',
            'Ciudad': 'Tokio',
          }
        : const <String, String>{},
    wikiStatus: wikiStatus,
    pollOptions: postType == 'poll'
        ? const [
            PollOption(id: 'opt_1', label: 'Suzume (IMAX)', votes: 14),
            PollOption(id: 'opt_2', label: 'Your Name (Sub)', votes: 9),
          ]
        : const [],
    totalVotes: postType == 'poll' ? 23 : 0,
    isFeatured: true,
    propsTotal: 25,
    likesCount: 12,
    isLiked: false,
    commentsCount: 1,
    createdAt: DateTime(2026, 2, 1),
    author: sampleProfile(),
  );
}

ChatThread sampleThread({
  String id = 'thr_comm_01',
  String roomMode = 'music',
}) {
  return ChatThread(
    id: id,
    communityId: 'comm_anime_01',
    title: 'Sala Lo-Fi & Anime',
    description: 'Música sincronizada y charlas de estrenos',
    threadType: 'public',
    roomMode: roomMode,
    screening: const ScreeningState(
      active: true,
      isPlaying: true,
      positionSec: 42.0,
      videoTitle: 'Midnight Shibuya',
    ),
    playlist: const [
      MusicTrack(
        title: 'Midnight Shibuya',
        artist: 'Kitsune Lo-Fi',
        duration: '03:20',
        url: 'https://example.com/track.mp3',
      ),
    ],
    voiceRoster: const [
      VoiceParticipant(
        userId: 'usr_leader_01',
        displayName: 'Akira Sensei',
        avatarColor: '#5B5BD6',
        isMuted: false,
      ),
    ],
    messageCount: 1,
  );
}

QuizSummary sampleQuizSummary() {
  return QuizSummary(
    id: 'quiz_01',
    communityId: 'comm_anime_01',
    title: 'Trivia Studio Ghibli',
    description: 'Pon a prueba tus conocimientos de animación',
    questionCount: 2,
    playsCount: 12,
    topScore: 180,
    coverImageUrl:
        'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=800',
    author: sampleProfile(),
  );
}
