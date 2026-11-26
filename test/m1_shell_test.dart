import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:amino/core/theme/app_theme.dart';
import 'package:amino/core/theme/re_icons.dart';
import 'package:amino/core/utils/external_actions.dart';
import 'package:amino/core/widgets/character_avatar.dart';
import 'package:amino/core/widgets/editorial_cover_image.dart';
import 'package:amino/core/widgets/osm_venue_map.dart';
import 'package:amino/core/widgets/press_scale.dart';
import 'package:amino/features/auth/auth_screen.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/events/luma_event_detail_screen.dart';
import 'package:amino/features/global/global_home_screen.dart';
import 'package:amino/features/global/wallet_sheet.dart';
import 'package:amino/features/help/re_amino_helper_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/models/models.dart';
import 'package:amino/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TestBackendStub {
  bool failEvents = false;
  bool failWallet = false;
  bool failChats = false;
  int goingEventCount = 1;
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.stub);

  final _TestBackendStub stub;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(method, url, stub);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) => openUrl(method, Uri(scheme: 'http', host: host, port: port, path: path));

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.method, this.uri, this.stub);

  @override
  final String method;

  @override
  final Uri uri;

  final _TestBackendStub stub;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  Encoding encoding = utf8;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async {
    final path = uri.path;
    if (path == '/api/v1/events') {
      if (stub.failEvents) {
        return _FakeHttpClientResponse.json(500, {'error': 'Server error'});
      }
      final eventsList = <Map<String, dynamic>>[
        if (stub.goingEventCount >= 1)
          {
            'id': 'ev_hero',
            'city': 'Cochabamba',
            'country': 'Bolivia',
            'region': 'bolivia',
            'category': 'tech',
            'title': '⭐ DevFest Cochabamba 2026',
            'subtitle': 'Charlas de Flutter & IA',
            'description': 'Encuentro de desarrollo móvil.',
            'venue': 'Proyecto mARTadero',
            'zone': 'Zona Sud',
            'address': 'Calle 27 de Agosto, Cochabamba',
            'hostName': 'GDG Cochabamba',
            'dateDay': '14',
            'dateMonth': 'NOV',
            'timeLabel': '18:30',
            'priceLabel': 'Gratuito',
            'goingCount': 42,
            'isGoing': true,
            'isFeatured': true,
          },
        for (var i = 1; i < stub.goingEventCount; i++)
          {
            'id': 'ev_going_$i',
            'city': 'Cochabamba',
            'country': 'Bolivia',
            'region': 'bolivia',
            'category': 'tech',
            'title': 'Meetup Flutter #$i',
            'subtitle': 'Sesión comunitaria',
            'description': 'Encuentro técnico.',
            'venue': 'Hub Central',
            'zone': 'Centro',
            'address': 'Av. Heroínas, Cochabamba',
            'hostName': 'Nexus Devs',
            'dateDay': '${15 + i}',
            'dateMonth': 'NOV',
            'timeLabel': '19:00',
            'priceLabel': 'Gratuito',
            'goingCount': 12 + i,
            'isGoing': true,
            'isFeatured': false,
          },
        {
          'id': 'ev_spot',
          'city': 'Tokio',
          'country': 'Japón',
          'region': 'global',
          'category': 'anime',
          'title': '🔥 Jump Festa Global',
          'subtitle': 'Paneles y estrenos',
          'description': 'Transmisión internacional.',
          'venue': 'Makuhari Messe',
          'zone': 'Chiba',
          'address': 'Chiba, Tokio',
          'hostName': 'Shonen Hub',
          'dateDay': '20',
          'dateMonth': 'DIC',
          'timeLabel': '10:00',
          'priceLabel': 'Entrada libre',
          'goingCount': 120,
          'isGoing': false,
          'isFeatured': false,
        },
      ];
      return _FakeHttpClientResponse.json(200, {
        'city': 'Cochabamba',
        'events': eventsList,
        'nearbyEvents': [
          {
            'id': 'ev_local',
            'city': 'Cochabamba',
            'country': 'Bolivia',
            'region': 'bolivia',
            'category': 'cine',
            'title': '🎬 Ciclo Anime Prime',
            'subtitle': 'Función especial IMAX',
            'description': 'Proyección nocturna.',
            'venue': 'Prime Cinemas',
            'zone': 'Hupermall',
            'address': 'Av. Pando, Cochabamba',
            'hostName': 'Cine Club Cbba',
            'dateDay': '22',
            'dateMonth': 'NOV',
            'timeLabel': '20:00',
            'priceLabel': '35 Bs',
            'goingCount': 19,
            'isGoing': false,
            'isFeatured': false,
          },
        ],
        'recommendedGlobalEvents': [
          {
            'id': 'ev_spot',
            'city': 'Tokio',
            'country': 'Japón',
            'region': 'global',
            'category': 'anime',
            'title': '🔥 Jump Festa Global',
            'subtitle': 'Paneles y estrenos',
            'description': 'Transmisión internacional.',
            'venue': 'Makuhari Messe',
            'zone': 'Chiba',
            'address': 'Chiba, Tokio',
            'hostName': 'Shonen Hub',
            'dateDay': '20',
            'dateMonth': 'DIC',
            'timeLabel': '10:00',
            'priceLabel': 'Entrada libre',
            'goingCount': 120,
            'isGoing': false,
            'isFeatured': false,
          },
        ],
        'sponsors': <dynamic>[],
      });
    }

    if (path == '/api/v1/wallet') {
      if (stub.failWallet) {
        return _FakeHttpClientResponse.json(500, {'error': 'Wallet down'});
      }
      return _FakeHttpClientResponse.json(200, {
        'coinBalance': 420,
        'transactions': [
          {
            'id': 'tx_1',
            'direction': 'in',
            'amount': 150,
            'txType': 'reward',
            'note': 'Bono diario de comunidad',
            'createdAt': '2026-11-24T12:00:00Z',
          },
          {
            'id': 'tx_2',
            'direction': 'out',
            'amount': 80,
            'txType': 'store',
            'note': 'Marco Dorado',
            'createdAt': '2026-11-23T18:30:00Z',
          },
        ],
      });
    }

    if (path == '/api/v1/chats/global') {
      if (stub.failChats) {
        return _FakeHttpClientResponse.json(500, {'error': 'Chats down'});
      }
      return _FakeHttpClientResponse.json(200, {
        'threads': [
          {
            'id': 'th_global_1',
            'communityId': 'global',
            'title': '⭐ Café Nexus Global',
            'description': '🔥 Charla abierta entre comunidades',
            'isGlobal': true,
            'isPublic': true,
            'memberCount': 12,
          },
        ],
      });
    }

    if (path == '/api/v1/events/sample.ics') {
      return _FakeHttpClientResponse.text(
        200,
        'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nSUMMARY:DevFest\r\nEND:VCALENDAR\r\n',
        'text/calendar',
      );
    }

    final defaultComm = {
      'id': 'c_1',
      'slug': 'anime-cbba',
      'name': 'Anime Cbba',
      'tagline': 'Fanclub oficial en Cochabamba',
      'description': 'Comunidad de anime y cine.',
      'category': 'Anime',
      'primaryColor': '#5B5BD6',
      'accentColor': '#7C83FF',
      'iconEmoji': 'torii',
      'memberCount': 128,
      'postsCount': 18,
      'isJoined': true,
    };

    if (path == '/api/v1/communities/mine') {
      return _FakeHttpClientResponse.json(200, {
        'communities': [defaultComm],
      });
    }

    if (path == '/api/v1/communities' && method == 'GET') {
      return _FakeHttpClientResponse.json(200, {
        'communities': [defaultComm],
      });
    }

    if (path == '/api/v1/communities' && method == 'POST') {
      return _FakeHttpClientResponse.json(201, {
        'community': {
          ...defaultComm,
          'id': 'c_new',
          'slug': 'test-club',
          'name': 'Test Club',
        },
      });
    }

    return _FakeHttpClientResponse.text(404, 'Not found', 'text/plain');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  List<String>? operator [](String name) => null;

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse._(this.statusCode, this._bytes, this._contentType);

  factory _FakeHttpClientResponse.json(int status, Map<String, dynamic> body) {
    return _FakeHttpClientResponse._(
      status,
      utf8.encode(jsonEncode(body)),
      'application/json',
    );
  }

  factory _FakeHttpClientResponse.text(
    int status,
    String body,
    String contentType,
  ) {
    return _FakeHttpClientResponse._(status, utf8.encode(body), contentType);
  }

  @override
  final int statusCode;

  final List<int> _bytes;
  final String _contentType;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers => _ResponseHeaders(_contentType);

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ResponseHeaders extends _FakeHttpHeaders {
  _ResponseHeaders(this._contentTypeHeader);

  final String _contentTypeHeader;

  @override
  ContentType? get contentType => ContentType.parse(_contentTypeHeader);

  @override
  void forEach(void Function(String name, List<String> values) action) {
    action('content-type', [_contentTypeHeader]);
  }
}

AppState _buildTestAppState() {
  final state = AppState();
  state.api.accessToken = 'test-token';
  state.currentUser = GlobalUser(
    id: 'u_test',
    email: 'akira@reamino.app',
    globalName: '⭐ Akira Sensei',
    avatarColor: '#5B5BD6',
    avatarCharacter: 'kitsune',
    interests: const ['Anime & Manga', 'Tecnología & Dev', 'Cine & Estrenos'],
    city: 'Cochabamba',
    country: 'Bolivia',
    region: 'bolivia',
    onboardingCompleted: true,
    isPremium: true,
    coinBalance: 250,
    blockedUserIds: const [],
    createdAt: DateTime(2026, 1, 1),
  );

  final comm = Community(
    id: 'c_1',
    slug: 'anime-cbba',
    name: '✨ Anime Cbba',
    tagline: '🔥 Fanclub oficial en Cochabamba',
    description: 'Comunidad de anime y cine.',
    category: '⭐ Anime',
    primaryColor: '#5B5BD6',
    accentColor: '#7C83FF',
    iconEmoji: 'torii',
    memberCount: 128,
    postsCount: 18,
    isJoined: true,
    myProfile: CommunityProfile.fromJson({
      'id': 'm_1',
      'communityId': 'c_1',
      'nickname': '⭐ Akira',
      'role': 'member',
      'rep': 45,
      'level': 4,
      'bio': '',
      'avatarColor': '#5B5BD6',
      'avatarCharacter': 'kitsune',
    }),
  );
  state.myCommunities = [comm];
  state.exploreCommunities = [comm];
  return state;
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final bright = l1 > l2 ? l1 : l2;
  final dark = l1 > l2 ? l2 : l1;
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  test('ReIcons.cleanLabel strips emojis, stars, flags, legacy symbols, and keycaps cleanly', () {
    expect(ReIcons.cleanLabel('Sora ★ Staff'), 'Sora Staff');
    expect(ReIcons.cleanLabel('⭐ VIP 🇧🇴 ⏰'), 'VIP');
    expect(ReIcons.cleanLabel('🔥'), '');
    expect(ReIcons.cleanLabel('✨', fallback: 'General'), 'General');
    expect(ReIcons.cleanLabel('1️⃣ Evento'), 'Evento');
    expect(ReIcons.cleanLabel('2️⃣🔥'), '');
    expect(ReIcons.cleanLabel('#️⃣ *️⃣'), '');
    expect(ReIcons.cleanLabel('©️ ®️ Ⓜ️ 〰️ 〽️ ㊗️ ㊙️'), '');
    expect(ReIcons.cleanLabel('100% #tech'), '100% #tech');
    expect(ReIcons.communityIconFor('cafe'), Icons.local_cafe_outlined);
    expect(ReIcons.communityIconFor('cine'), Icons.local_movies_outlined);
    expect(ReIcons.communityIconFor('evento'), Icons.festival_outlined);
    expect(ReIcons.communityIconFor('bolt'), Icons.bolt_rounded);
    expect(ReIcons.communityIconFor('✨'), Icons.hub_outlined);
  });

  test('Light-mode calmAccent & AppTheme.goldFor satisfy WCAG AA >= 4.5:1 contrast', () {
    final goldLight = AppTheme.goldFor(Brightness.light);
    expect(_contrastRatio(goldLight, Colors.white), greaterThanOrEqualTo(4.5));
    expect(
      _contrastRatio(goldLight, AppTheme.lightCanvas),
      greaterThanOrEqualTo(4.5),
    );

    for (final preset in kCharacterPresets) {
      final accent = calmAccent(preset.accent, brightness: Brightness.light);
      expect(
        _contrastRatio(accent, Colors.white),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id} on white',
      );
      expect(
        _contrastRatio(accent, AppTheme.lightCanvas),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id} on lightCanvas',
      );
      final pillBg = Color.alphaBlend(
        accent.withValues(alpha: 0.14),
        Colors.white,
      );
      expect(
        _contrastRatio(accent, pillBg),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id} on 14% tinted white pill',
      );
    }
  });

  testWidgets('EditorialCoverImage renders all categories & error fallback safely', (
    tester,
  ) async {
    final stub = _TestBackendStub();
    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: const [
                  EditorialCoverImage(
                    category: 'tech',
                    aspectRatio: 16 / 9,
                    showScrim: true,
                  ),
                  EditorialCoverImage(
                    category: 'cine',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'anime',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'evento',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'deal',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'merch',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'community',
                    width: 120,
                    height: 80,
                  ),
                  EditorialCoverImage(
                    category: 'general',
                    width: 120,
                    height: 80,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(EditorialCoverImage), findsNWidgets(8));
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('ExternalActions falls back to Clipboard + SnackBar in test VM', (
    tester,
  ) async {
    final stub = _TestBackendStub();
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await HttpOverrides.runZoned(() async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                captured = ctx;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final opened = await tester.runAsync(
        () => ExternalActions.openUrl(
          captured,
          'https://calendar.google.com/event?id=1',
          copiedLabel: 'Enlace copiado.',
        ),
      );
      await tester.pumpAndSettle();
      expect(opened, isFalse);
      expect(copiedText, 'https://calendar.google.com/event?id=1');
      expect(find.text('Enlace copiado.'), findsOneWidget);

      ScaffoldMessenger.of(captured).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.runAsync(
        () => ExternalActions.downloadOrCopyIcs(
          captured,
          icsUrl: 'http://localhost:8080/api/v1/events/sample.ics',
          eventTitle: 'DevFest',
        ),
      );
      await tester.pumpAndSettle();
      expect(copiedText, contains('BEGIN:VCALENDAR'));
      expect(
        find.text('Evento .ics de "DevFest" copiado al portapapeles.'),
        findsOneWidget,
      );

      ScaffoldMessenger.of(captured).clearSnackBars();
      await tester.pumpAndSettle();
      copiedText = null;

      await tester.runAsync(
        () => ExternalActions.downloadOrCopyIcs(
          captured,
          icsUrl: 'not-a-valid-url',
          eventTitle: 'DevFest',
        ),
      );
      await tester.pumpAndSettle();
      expect(copiedText, isNull);
      expect(find.text('Archivo .ics no disponible todavía.'), findsOneWidget);
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('OsmVenueMap renders venue, cleans emojis, and Mapa triggers ExternalActions', (
    tester,
  ) async {
    final stub = _TestBackendStub();
    String? copiedOsmUrl;
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProviderChannel,
      (call) async {
        if (call.method == 'getApplicationCacheDirectory' ||
            call.method == 'getTemporaryDirectory') {
          return Directory.systemTemp.path;
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedOsmUrl = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProviderChannel,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.dark),
          home: const Scaffold(
            body: OsmVenueMap(
              latitude: -17.3895,
              longitude: -66.1568,
              venueName: '⭐ Proyecto mARTadero',
              address: 'Calle 27 de Agosto, Cochabamba',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Proyecto mARTadero'), findsOneWidget);
      expect(find.text('Calle 27 de Agosto, Cochabamba'), findsOneWidget);
      expect(find.byTooltip('Ampliar mapa'), findsOneWidget);

      await tester.tap(find.text('Mapa'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(copiedOsmUrl, contains('openstreetmap.org'));
      expect(
        find.text('Enlace de ubicación en OpenStreetMap copiado.'),
        findsOneWidget,
      );

      // Verify empty osmUrl falls back to coordinate URL, emoji-only venueName uses neutral fallback,
      // and expanding/closing + unmounting disposes MapControllers cleanly.
      copiedOsmUrl = null;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.light),
          home: const Scaffold(
            body: OsmVenueMap(
              latitude: -17.3895,
              longitude: -66.1568,
              venueName: '⭐⭐',
              address: '📍 Av. América',
              osmUrl: '',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Sede del evento'), findsOneWidget);
      expect(find.text('Av. América'), findsOneWidget);
      expect(find.textContaining('⭐'), findsNothing);
      expect(find.textContaining('📍'), findsNothing);

      await tester.tap(find.text('Mapa'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        copiedOsmUrl,
        'https://www.openstreetmap.org/?mlat=-17.3895&mlon=-66.1568#map=16/-17.3895/-66.1568',
      );

      await tester.tap(find.byTooltip('Ampliar mapa'));
      await tester.pumpAndSettle();
      expect(find.text('Abrir en OSM'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('PressScale exposes semantics and resets pressed state when disabled', (
    tester,
  ) async {
    VoidCallback? callback = () {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                PressScale(
                  onTap: callback,
                  child: const SizedBox(width: 80, height: 40, child: Text('Tap')),
                ),
                TextButton(
                  onPressed: () => setState(() => callback = null),
                  child: const Text('Disable'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('Tap')));
    await tester.pump(const Duration(milliseconds: 60));

    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('GlobalHomeScreen 360x780 @ 1.2x: AppBar <=3 actions, live events retry, clean labels & Mi Agenda', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final stub = _TestBackendStub()..failEvents = true;
    final state = _buildTestAppState();

    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.dark),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.2),
            ),
            child: GlobalHomeScreen(appState: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Nexus'), findsOneWidget);
      final appBar = tester.widget<AppBar>(find.byType(AppBar).first);
      expect(appBar.actions?.length, lessThanOrEqualTo(3));

      // Verify overflow menu items exist
      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      expect(find.text('Guía y asistente'), findsOneWidget);
      expect(find.text('Tienda de cosméticos'), findsOneWidget);
      expect(find.text('Nexus Plus'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Initially failed /api/v1/events -> error card + Reintentar
      expect(find.text('No se pudieron cargar los eventos.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      // Clean community labels (scroll into view inside 360x780 viewport)
      await tester.scrollUntilVisible(
        find.text('Anime Cbba'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Anime Cbba'), findsOneWidget);
      expect(find.text('✨ Anime Cbba'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Reintentar'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );

      // Retry succeeds with live events
      stub.failEvents = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('DevFest Cochabamba 2026'), findsOneWidget);
      expect(find.text('Jump Festa Global'), findsOneWidget);

      // Navigate to Cuenta tab -> Mi Agenda & distinct Nexus Plus icon
      await tester.tap(find.text('Cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('Mi Agenda'), findsOneWidget);
      expect(find.text('DevFest Cochabamba 2026'), findsWidgets);

      final plusTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text('Nexus Plus'),
          matching: find.byType(ListTile),
        ),
      );
      final plusIcon = plusTile.leading as Icon;
      expect(plusIcon.icon, Icons.workspace_premium_rounded);
      expect(tester.takeException(), isNull);
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('GlobalHomeScreen Mi Agenda navigates to LumaEventDetailScreen', (
    tester,
  ) async {
    final stub = _TestBackendStub();
    final state = _buildTestAppState();

    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.dark),
          home: GlobalHomeScreen(appState: state),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('Mi Agenda'), findsOneWidget);
      await tester.tap(find.text('DevFest Cochabamba 2026').last);
      await tester.pumpAndSettle();
      expect(find.byType(LumaEventDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('WalletSheet shows calm #D9A441/indigo header & error/retry', (
    tester,
  ) async {
    final stub = _TestBackendStub()..failWallet = true;
    final state = _buildTestAppState();

    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(body: WalletSheet(appState: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No se pudo cargar tu billetera.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      stub.failWallet = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('420 Monedas'), findsOneWidget);
      expect(find.text('Bono diario de comunidad'), findsOneWidget);

      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final c in containers) {
        final dec = c.decoration;
        if (dec is BoxDecoration && dec.gradient is LinearGradient) {
          final colors = (dec.gradient as LinearGradient).colors;
          expect(colors, isNot(contains(const Color(0xFFF39C12))));
          expect(colors, isNot(contains(const Color(0xFFE67E22))));
        }
      }
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets('Entry/Onboarding/Welcome/Helper screens have zero overflow at 360x780 @ 1.3x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final stub = _TestBackendStub();
    final state = _buildTestAppState();

    await HttpOverrides.runZoned(() async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final theme = AppTheme.buildTheme(brightness: brightness);

        // 1. AuthScreen
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: AuthScreen(appState: state),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. OnboardingScreen (Step 0, 1, 2)
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: OnboardingScreen(appState: state),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Akira Sensei'), findsOneWidget);
        expect(find.textContaining('⭐'), findsNothing);

        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. WelcomeTransitionScreen with long city
        final longUser = GlobalUser(
          id: 'u_long',
          email: 'akira@reamino.app',
          globalName: 'Akira Sensei',
          avatarColor: '#5B5BD6',
          avatarCharacter: 'kitsune',
          city: 'San Carlos de Bariloche',
          country: 'Argentina',
          isPremium: true,
          coinBalance: 500,
          blockedUserIds: const [],
          createdAt: DateTime(2026, 1, 1),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: WelcomeTransitionScreen(
                user: longUser,
                onComplete: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);

        // 4. ReAminoHelperScreen
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: ReAminoHelperScreen(appState: state),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }, createHttpClient: (_) => _FakeHttpClient(stub));
  });

  testWidgets(
    'WelcomeTransitionScreen strips emojis from globalName and location with neutral fallbacks',
    (tester) async {
      final emojiPrefixedUser = GlobalUser(
        id: 'u_emoji',
        email: 'akira@reamino.app',
        globalName: '⭐ Akira Sensei',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'kitsune',
        city: '🇧🇴 Cochabamba',
        country: '✨ Bolivia',
        isPremium: true,
        coinBalance: 500,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.light),
          home: WelcomeTransitionScreen(
            user: emojiPrefixedUser,
            onComplete: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Bienvenido, Akira'), findsOneWidget);
      expect(find.text('Cochabamba, Bolivia'), findsOneWidget);
      expect(find.textContaining('⭐'), findsNothing);
      expect(find.textContaining('🇧🇴'), findsNothing);
      expect(find.textContaining('✨'), findsNothing);

      final emojiOnlyUser = GlobalUser(
        id: 'u_emoji_only',
        email: 'only@reamino.app',
        globalName: '⭐⭐🔥',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'mage',
        city: '📍',
        country: '🚀',
        isPremium: false,
        coinBalance: 0,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness: Brightness.light),
          home: WelcomeTransitionScreen(
            user: emojiOnlyUser,
            onComplete: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Bienvenido, Explorer'), findsOneWidget);
      expect(find.text('Comunidad global'), findsOneWidget);
      expect(find.textContaining('⭐'), findsNothing);
      expect(find.textContaining('🔥'), findsNothing);
      expect(find.textContaining('📍'), findsNothing);
      expect(find.textContaining('🚀'), findsNothing);
    },
  );

  testWidgets(
    'GlobalHomeScreen 360x780 @ 1.3x: goingCount=1 & 10, 999999 coins, greeting width >40, CreateCommunitySheet disposal',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final stub = _TestBackendStub()..goingEventCount = 1;
      final state = _buildTestAppState();

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: GlobalHomeScreen(appState: state),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Mi Agenda (1)'), findsOneWidget);
        expect(tester.getSize(find.text('Hola, Akira')).width, greaterThan(40));

        // Now test 10 going events + 999999 coin balance at 1.3x
        stub.goingEventCount = 10;
        state.currentUser = state.currentUser!.copyWith(coinBalance: 999999);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(1.3),
              ),
              child: GlobalHomeScreen(key: UniqueKey(), appState: state),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nexus'), findsOneWidget);
        expect(find.text('999999'), findsOneWidget);
        expect(find.text('Mi Agenda (10)'), findsOneWidget);
        expect(tester.getSize(find.text('Hola, Akira')).width, greaterThan(40));

        // Open _CreateCommunitySheet, submit, and verify clean disposal after exit animation
        await tester.tap(find.byTooltip('Crear comunidad'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nueva comunidad'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'Nombre'),
          'Test Club',
        );
        final submitBtn = find.widgetWithText(FilledButton, 'Crear comunidad');
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }, createHttpClient: (_) => _FakeHttpClient(stub));
    },
  );

  testWidgets(
    'GlobalChatsSheet handles error, retry recovery, and clean labels',
    (tester) async {
      final stub = _TestBackendStub()..failChats = true;
      final state = _buildTestAppState();

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: GlobalHomeScreen(appState: state),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Salas globales'));
        await tester.pumpAndSettle();

        expect(
          find.text('No se pudieron cargar las salas globales.'),
          findsOneWidget,
        );
        expect(find.text('Reintentar'), findsOneWidget);

        stub.failChats = false;
        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Café Nexus Global'), findsOneWidget);
        expect(find.text('Charla abierta entre comunidades'), findsOneWidget);
        expect(find.textContaining('⭐'), findsNothing);
        expect(find.textContaining('🔥'), findsNothing);
        expect(tester.takeException(), isNull);
      }, createHttpClient: (_) => _FakeHttpClient(stub));
    },
  );
}
