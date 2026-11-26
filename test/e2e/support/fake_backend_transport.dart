import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Valid 1x1 transparent PNG bytes so Image.network & flutter_map TileLayer
/// decode real image frames without hitting the internet in headless tests.
final Uint8List kTransparent1x1Png = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class RecordedHttpCall {
  RecordedHttpCall({
    required this.method,
    required this.uri,
    required this.statusCode,
  });

  final String method;
  final Uri uri;
  final int statusCode;
}

class FakeBackendResponse {
  FakeBackendResponse({
    required this.statusCode,
    required this.bytes,
    this.contentType = 'application/json; charset=utf-8',
    Map<String, String>? extraHeaders,
  }) : extraHeaders = extraHeaders ?? const {};

  factory FakeBackendResponse.json(
    int statusCode,
    Map<String, dynamic> payload,
  ) {
    return FakeBackendResponse(
      statusCode: statusCode,
      bytes: utf8.encode(jsonEncode(payload)),
    );
  }

  factory FakeBackendResponse.text(
    int statusCode,
    String body, {
    String contentType = 'text/plain; charset=utf-8',
    Map<String, String>? extraHeaders,
  }) {
    return FakeBackendResponse(
      statusCode: statusCode,
      bytes: utf8.encode(body),
      contentType: contentType,
      extraHeaders: extraHeaders,
    );
  }

  final int statusCode;
  final List<int> bytes;
  final String contentType;
  final Map<String, String> extraHeaders;
}

/// Stateful in-memory fake backend implementing the `/api/v1/*` HTTP contract
/// used by `re-amino` without touching `lib/`.
class FakeReAminoBackend {
  FakeReAminoBackend({bool startWithJoinedCommunity = true}) {
    _seedData(startWithJoinedCommunity: startWithJoinedCommunity);
  }

  bool simulateOfflineImages = false;
  final Set<String> forceErrorPaths = <String>{};
  final List<RecordedHttpCall> callLog = <RecordedHttpCall>[];

  String _activeUserId = 'usr_leader_01';
  final Map<String, Map<String, dynamic>> _users = {};
  final Map<String, String> _passwords = {};
  final List<Map<String, dynamic>> _communities = [];
  final Map<String, Map<String, Map<String, dynamic>>> _profiles = {};
  final List<Map<String, dynamic>> _posts = [];
  final Map<String, List<Map<String, dynamic>>> _comments = {};
  final Map<String, List<Map<String, dynamic>>> _wallComments = {};
  final List<Map<String, dynamic>> _events = [];
  final List<Map<String, dynamic>> _sponsors = [];
  final List<Map<String, dynamic>> _threads = [];
  final Map<String, List<Map<String, dynamic>>> _messages = {};
  final List<Map<String, dynamic>> _storeItems = [];
  final List<Map<String, dynamic>> _missions = [];
  final List<Map<String, dynamic>> _redemptions = [];
  final List<Map<String, dynamic>> _vipClubs = [];
  final List<Map<String, dynamic>> _walletTxs = [];
  final List<Map<String, dynamic>> _billingHistory = [];
  final List<Map<String, dynamic>> _quizzes = [];
  final Map<String, List<Map<String, dynamic>>> _quizLeaderboard = {};
  final List<Map<String, dynamic>> _albums = [];
  final List<Map<String, dynamic>> _sharedItems = [];
  final List<Map<String, dynamic>> _reports = [];
  final List<Map<String, dynamic>> _modLogs = [];
  final List<Map<String, dynamic>> _broadcasts = [];
  final Set<String> _claimedMissionsToday = <String>{};
  final Set<String> _checkedInCommunities = <String>{};
  int _idSeq = 100;

  String _nextId(String prefix) => '${prefix}_${_idSeq++}';

  Map<String, dynamic> get activeUser => _users[_activeUserId]!;

  void setUserCoinBalance(int balance) {
    activeUser['coinBalance'] = balance;
  }

  void setFirstEventGoingCount(int count, {bool isGoing = false}) {
    if (_events.isNotEmpty) {
      _events.first['goingCount'] = count;
      _events.first['isGoing'] = isGoing;
    }
  }

  void _seedData({required bool startWithJoinedCommunity}) {
    _users['usr_leader_01'] = {
      'id': 'usr_leader_01',
      'email': 'lider@reamino.app',
      'globalName': 'Akira (Líder Agente)',
      'avatarColor': '#5B5BD6',
      'avatarCharacter': 'samurai',
      'interests': ['Anime & Manga', 'Tech & Dev', 'Cine & Festivales'],
      'city': 'Cochabamba',
      'country': 'Bolivia',
      'region': 'bolivia',
      'onboardingCompleted': true,
      'isPremium': true,
      'premiumPlan': 'annual',
      'premiumExpiresAt': '2027-01-01T00:00:00Z',
      'coinBalance': 680,
      'equippedFrameId': 'frame_gold',
      'equippedBubbleId': 'bubble_gold',
      'ownedItemIds': ['frame_gold', 'bubble_gold'],
      'blockedUserIds': <String>[],
      'createdAt': '2026-01-01T10:00:00Z',
    };
    _passwords['lider@reamino.app'] = 'ReAmino2026!';

    _users['usr_member_02'] = {
      'id': 'usr_member_02',
      'email': 'usuario@reamino.app',
      'globalName': 'Renji Explorer',
      'avatarColor': '#0D9488',
      'avatarCharacter': 'kitsune',
      'interests': ['Anime & Manga', 'Videojuegos'],
      'city': 'Cochabamba',
      'country': 'Bolivia',
      'region': 'bolivia',
      'onboardingCompleted': true,
      'isPremium': false,
      'premiumPlan': null,
      'premiumExpiresAt': null,
      'coinBalance': 140,
      'equippedFrameId': null,
      'equippedBubbleId': null,
      'ownedItemIds': <String>[],
      'blockedUserIds': <String>[],
      'createdAt': '2026-01-05T10:00:00Z',
    };
    _passwords['usuario@reamino.app'] = 'ReAmino2026!';

    _communities.addAll([
      {
        'id': 'comm_anime_01',
        'slug': 'anime-cbba',
        'name': 'Anime & Manga Cbba',
        'tagline': 'Reseñas, proyecciones y encuentros semanales',
        'description': 'Espacio editorial para fans de anime, manga y cine.',
        'category': 'Anime y Manga',
        'primaryColor': '#5B5BD6',
        'accentColor': '#7C83FF',
        'bannerUrl':
            'https://images.unsplash.com/photo-1542051841857-5f90071e7989?w=1000',
        'iconEmoji': 'torii',
        'memberCount': 148,
        'postsCount': 24,
        'isJoined': startWithJoinedCommunity,
      },
      {
        'id': 'comm_tech_02',
        'slug': 'tech-bolivia',
        'name': 'Dev & Diseño Latam',
        'tagline': 'Flutter, arquitectura y meetups locales',
        'description': 'Charlas técnicas, workshops y comunidad open-source.',
        'category': 'Tecnología',
        'primaryColor': '#0D9488',
        'accentColor': '#2DD4BF',
        'bannerUrl':
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=1000',
        'iconEmoji': 'code',
        'memberCount': 92,
        'postsCount': 15,
        'isJoined': false,
      },
    ]);

    _profiles['comm_anime_01'] = {
      'usr_leader_01': {
        'id': 'mem_leader_01',
        'communityId': 'comm_anime_01',
        'role': 'owner',
        'nickname': 'Akira Sensei',
        'bio': 'Organizador de ciclos de cine y eventos tech.',
        'avatarColor': '#5B5BD6',
        'avatarCharacter': 'samurai',
        'isPremium': true,
        'equippedFrameId': 'frame_gold',
        'equippedBubbleId': 'bubble_gold',
        'rep': 420,
        'level': 6,
        'nextLevelRep': 500,
        'checkinStreak': 4,
        'lastCheckinDay': null,
        'titles': [
          {'label': 'Curador Cine', 'color': '#5B5BD6'},
        ],
        'isHidden': false,
        'isBanned': false,
        'followersCount': 18,
        'followingCount': 5,
        'isFollowing': false,
        'joinedAt': '2026-01-02T10:00:00Z',
      },
      'usr_member_02': {
        'id': 'mem_member_02',
        'communityId': 'comm_anime_01',
        'role': 'member',
        'nickname': 'Renji Cbba',
        'bio': 'Amante del cine Ghibli y diseño mobile.',
        'avatarColor': '#0D9488',
        'avatarCharacter': 'kitsune',
        'isPremium': false,
        'equippedFrameId': null,
        'equippedBubbleId': null,
        'rep': 110,
        'level': 2,
        'nextLevelRep': 200,
        'checkinStreak': 1,
        'lastCheckinDay': null,
        'titles': <Map<String, dynamic>>[],
        'isHidden': false,
        'isBanned': false,
        'followersCount': 6,
        'followingCount': 9,
        'isFollowing': false,
        'joinedAt': '2026-01-06T10:00:00Z',
      },
    };

    _profiles['comm_tech_02'] = {
      'usr_leader_01': {
        'id': 'mem_tech_leader',
        'communityId': 'comm_tech_02',
        'role': 'member',
        'nickname': 'Akira Dev',
        'bio': 'Flutter y sistemas distribuidos.',
        'avatarColor': '#0D9488',
        'avatarCharacter': 'cyber',
        'isPremium': true,
        'rep': 80,
        'level': 2,
        'nextLevelRep': 200,
        'checkinStreak': 1,
        'titles': <Map<String, dynamic>>[],
        'isHidden': false,
        'isBanned': false,
        'followersCount': 3,
        'followingCount': 2,
        'isFollowing': false,
        'joinedAt': '2026-01-10T10:00:00Z',
      },
    };

    final leaderProfile = _profiles['comm_anime_01']!['usr_leader_01']!;
    final memberProfile = _profiles['comm_anime_01']!['usr_member_02']!;

    _posts.addAll([
      {
        'id': 'post_blog_01',
        'communityId': 'comm_anime_01',
        'postType': 'blog',
        'title': 'Guía de diseño editorial Luma para eventos',
        'bodyBcuis':
            '[BC] Tipografía y aire visual\nUn diseño sereno prioriza lectura y jerarquía clara.',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1000',
        'tags': ['Diseño', 'Editorial'],
        'wikiAttributes': <String, String>{},
        'wikiStatus': 'none',
        'pollOptions': <Map<String, dynamic>>[],
        'myVoteOptionId': null,
        'totalVotes': 0,
        'isFeatured': true,
        'propsTotal': 25,
        'likesCount': 12,
        'isLiked': false,
        'commentsCount': 1,
        'createdAt': '2026-02-01T12:00:00Z',
        'author': leaderProfile,
      },
      {
        'id': 'post_poll_01',
        'communityId': 'comm_anime_01',
        'postType': 'poll',
        'title': '¿Qué función de cine vemos este sábado?',
        'bodyBcuis': 'Vota por la película de la semana.',
        'coverImageUrl': null,
        'tags': ['Cine'],
        'wikiAttributes': <String, String>{},
        'wikiStatus': 'none',
        'pollOptions': [
          {'id': 'opt_1', 'label': 'Suzume (IMAX)', 'votes': 14},
          {'id': 'opt_2', 'label': 'Your Name (Sub)', 'votes': 9},
        ],
        'myVoteOptionId': null,
        'totalVotes': 23,
        'isFeatured': false,
        'propsTotal': 5,
        'likesCount': 7,
        'isLiked': false,
        'commentsCount': 0,
        'createdAt': '2026-02-02T12:00:00Z',
        'author': memberProfile,
      },
      {
        'id': 'post_wiki_01',
        'communityId': 'comm_anime_01',
        'postType': 'wiki',
        'title': 'Archivo Studio Ghibli',
        'bodyBcuis': 'Catálogo de estrenos y directores clave.',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=1000',
        'tags': ['Ghibli', 'Wiki'],
        'wikiAttributes': <String, String>{
          'Estudio': 'Studio Ghibli',
          'Ciudad': 'Tokio',
        },
        'wikiStatus': 'submitted',
        'pollOptions': <Map<String, dynamic>>[],
        'myVoteOptionId': null,
        'totalVotes': 0,
        'isFeatured': true,
        'propsTotal': 10,
        'likesCount': 15,
        'isLiked': false,
        'commentsCount': 0,
        'createdAt': '2026-02-03T12:00:00Z',
        'author': leaderProfile,
      },
    ]);

    _comments['post_blog_01'] = [
      {
        'id': 'cmt_01',
        'body': 'Excelente guía editorial.',
        'createdAt': '2026-02-01T14:00:00Z',
        'author': memberProfile,
      },
    ];
    _wallComments['mem_member_02'] = [
      {
        'id': 'wall_01',
        'body': 'Bienvenido al club de cine.',
        'createdAt': '2026-02-01T16:00:00Z',
        'author': leaderProfile,
      },
    ];

    _events.addAll([
      {
        'id': 'evt_devfest_cbba_2026',
        'city': 'Cochabamba',
        'country': 'Bolivia',
        'region': 'bolivia',
        'category': 'tech',
        'title': 'DevFest Cochabamba 2026',
        'subtitle': 'Flutter, IA aplicada y arquitectura móvil',
        'description':
            'Conferencia anual de tecnología con charlas técnicas y networking.',
        'venue': 'Centro de Convenciones mARTadero',
        'zone': 'Zona Central',
        'address': 'Calle 27 de Agosto y Ollantay',
        'hostName': 'GDG Cochabamba',
        'hostCharacterId': 'samurai',
        'latitude': -17.3935,
        'longitude': -66.1570,
        'googleCalendarUrl':
            'https://calendar.google.com/calendar/render?action=TEMPLATE&text=DevFest+Cochabamba+2026',
        'osmUrl':
            'https://www.openstreetmap.org/?mlat=-17.3935&mlon=-66.1570#map=16/-17.3935/-66.1570',
        'icsPath': '/api/v1/events/evt_devfest_cbba_2026/calendar.ics',
        'startsAt': '2026-11-28T09:00:00-04:00',
        'dateDay': '28',
        'dateMonth': 'NOV',
        'timeLabel': '09:00 - 18:00',
        'priceLabel': 'Gratuito',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=1200',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'goingCount': 142,
        'isGoing': false,
        'myShowtime': null,
        'sponsor': {
          'id': 'sp_01',
          'name': 'Cafe Typica',
          'tier': 'Partner',
          'tagline': 'Espresso y coworking para asistentes',
          'benefit': '20% off mostrando tu pase de evento',
          'accentColor': '#D9A441',
          'iconKey': 'coffee',
          'city': 'Cochabamba',
          'websiteUrl': 'https://example.com/typica',
        },
        'isFeatured': true,
      },
      {
        'id': 'evt_cine_suzume',
        'city': 'Cochabamba',
        'country': 'Bolivia',
        'region': 'bolivia',
        'category': 'cine',
        'title': 'Ciclo Makoto Shinkai: Suzume',
        'subtitle': 'Función especial subtitulada en pantalla grande',
        'description': 'Proyección especial con debate posterior.',
        'venue': 'Prime Cinemas HuperMall',
        'zone': 'Av. Pando',
        'address': 'Av. Pando esq. Portales',
        'hostName': 'Cine Club Nexus',
        'hostCharacterId': 'kitsune',
        'latitude': -17.3741,
        'longitude': -66.1618,
        'googleCalendarUrl':
            'https://calendar.google.com/calendar/render?action=TEMPLATE&text=Suzume+Prime+Cinemas',
        'osmUrl':
            'https://www.openstreetmap.org/?mlat=-17.3741&mlon=-66.1618#map=16/-17.3741/-66.1618',
        'icsPath': '/api/v1/events/evt_cine_suzume/calendar.ics',
        'startsAt': '2026-11-29T19:30:00-04:00',
        'dateDay': 'HOY',
        'dateMonth': 'NOV',
        'timeLabel': '19:30',
        'priceLabel': 'Bs 45',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=1200',
        'cinemaFormat': 'IMAX · Sub',
        'showtimes': ['18:30', '20:45'],
        'goingCount': 28,
        'isGoing': false,
        'myShowtime': null,
        'sponsor': null,
        'isFeatured': false,
      },
      {
        'id': 'evt_jump_festa_2026',
        'city': 'Tokio',
        'country': 'Japón',
        'region': 'global',
        'category': 'anime',
        'title': 'Jump Festa Global Stream',
        'subtitle': 'Transmisión oficial de anuncios anime 2027',
        'description': 'Paneles de estudio, tráilers y comunidad global.',
        'venue': 'Makuhari Messe & Stream',
        'zone': 'Chiba',
        'address': '2-1 Nakase, Mihama Ward',
        'hostName': 'Nexus Global',
        'hostCharacterId': 'mage',
        'latitude': 35.6483,
        'longitude': 140.0347,
        'googleCalendarUrl':
            'https://calendar.google.com/calendar/render?action=TEMPLATE&text=Jump+Festa',
        'osmUrl':
            'https://www.openstreetmap.org/?mlat=35.6483&mlon=140.0347#map=16/35.6483/140.0347',
        'icsPath': '/api/v1/events/evt_jump_festa_2026/calendar.ics',
        'startsAt': '2026-12-20T10:00:00+09:00',
        'dateDay': '20',
        'dateMonth': 'DIC',
        'timeLabel': '10:00 JST',
        'priceLabel': 'Gratuito',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1542051841857-5f90071e7989?w=1200',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'goingCount': 310,
        'isGoing': false,
        'myShowtime': null,
        'sponsor': null,
        'isFeatured': true,
      },
      {
        'id': 'evt_latam_design',
        'city': 'Buenos Aires',
        'country': 'Argentina',
        'region': 'latam',
        'category': 'evento',
        'title': 'Encuentro Diseño Latam',
        'subtitle': 'Sistemas de diseño y productos editoriales',
        'description': 'Workshop presencial y transmisión abierta.',
        'venue': 'Centro Cultural Recoleta',
        'zone': 'Recoleta',
        'address': 'Junín 1930',
        'hostName': 'Comunidad Diseño',
        'hostCharacterId': 'neko',
        'latitude': -34.5865,
        'longitude': -58.3917,
        'googleCalendarUrl':
            'https://calendar.google.com/calendar/render?action=TEMPLATE&text=Diseno+Latam',
        'osmUrl':
            'https://www.openstreetmap.org/?mlat=-34.5865&mlon=-58.3917#map=16/-34.5865/-58.3917',
        'icsPath': '/api/v1/events/evt_latam_design/calendar.ics',
        'startsAt': '2026-12-05T17:00:00-03:00',
        'dateDay': '05',
        'dateMonth': 'DIC',
        'timeLabel': '17:00',
        'priceLabel': 'Gratuito',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1200',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'goingCount': 0,
        'isGoing': false,
        'myShowtime': null,
        'sponsor': null,
        'isFeatured': false,
      },
    ]);

    _sponsors.addAll([
      {
        'id': 'sp_01',
        'name': 'Cafe Typica',
        'tier': 'Partner',
        'tagline': 'Espresso y coworking en Cochabamba',
        'benefit': '20% de descuento en bebidas con pase Nexus',
        'accentColor': '#D9A441',
        'iconKey': 'coffee',
        'city': 'Cochabamba',
        'websiteUrl': 'https://example.com/typica',
      },
      {
        'id': 'sp_02',
        'name': 'Prime Cinemas',
        'tier': 'Sponsor Cine',
        'tagline': 'Salas IMAX y funciones especiales',
        'benefit': 'Combo mediano 2x1 en funciones de comunidad',
        'accentColor': '#5B5BD6',
        'iconKey': 'cinema',
        'city': 'Cochabamba',
        'websiteUrl': 'https://example.com/prime',
      },
    ]);

    _threads.addAll([
      {
        'id': 'thr_global_01',
        'communityId': null,
        'title': 'Plaza Global Nexus',
        'description': 'Conversación general de la comunidad',
        'threadType': 'public',
        'roomMode': 'chat',
        'screening': {'active': false, 'isPlaying': false, 'positionSec': 0.0},
        'playlist': <Map<String, dynamic>>[],
        'voiceRoster': <Map<String, dynamic>>[],
        'messageCount': 1,
        'lastMessage': {
          'id': 'msg_g1',
          'threadId': 'thr_global_01',
          'senderUserId': 'usr_leader_01',
          'senderName': 'Akira Sensei',
          'senderAvatarColor': '#5B5BD6',
          'senderAvatarCharacter': 'samurai',
          'messageType': 'text',
          'content': 'Bienvenidos a Plaza Global',
          'createdAt': '2026-02-01T10:00:00Z',
        },
      },
      {
        'id': 'thr_comm_01',
        'communityId': 'comm_anime_01',
        'title': 'Sala Lo-Fi & Anime',
        'description': 'Música sincronizada y charlas de estrenos',
        'threadType': 'public',
        'roomMode': 'music',
        'screening': {
          'active': true,
          'isPlaying': true,
          'positionSec': 42.0,
          'videoTitle': 'Midnight Shibuya',
        },
        'playlist': [
          {
            'title': 'Midnight Shibuya',
            'artist': 'Kitsune Lo-Fi',
            'duration': '03:20',
            'url': 'https://example.com/track.mp3',
          },
        ],
        'voiceRoster': [
          {
            'userId': 'usr_leader_01',
            'displayName': 'Akira Sensei',
            'avatarColor': '#5B5BD6',
            'isMuted': false,
          },
        ],
        'messageCount': 1,
        'lastMessage': {
          'id': 'msg_c1',
          'threadId': 'thr_comm_01',
          'senderUserId': 'usr_leader_01',
          'senderName': 'Akira Sensei',
          'senderAvatarColor': '#5B5BD6',
          'senderAvatarCharacter': 'samurai',
          'messageType': 'text',
          'content': 'Empezamos la sesión de música.',
          'createdAt': '2026-02-01T11:00:00Z',
        },
      },
    ]);

    _messages['thr_global_01'] = [_threads[0]['lastMessage'] as Map<String, dynamic>];
    _messages['thr_comm_01'] = [_threads[1]['lastMessage'] as Map<String, dynamic>];

    _storeItems.addAll([
      {
        'id': 'frame_gold',
        'category': 'frame',
        'name': 'Marco Dorado',
        'description': 'Borde dorado editorial',
        'priceCoins': 120,
        'effectivePriceCoins': 120,
        'previewConfig': {'color': '#D9A441'},
        'owned': true,
        'equipped': true,
      },
      {
        'id': 'frame_neon',
        'category': 'frame',
        'name': 'Marco Cian',
        'description': 'Acento técnico cian',
        'priceCoins': 100,
        'effectivePriceCoins': 100,
        'previewConfig': {'color': '#2DD4BF'},
        'owned': false,
        'equipped': false,
      },
      {
        'id': 'bubble_cyber',
        'category': 'bubble',
        'name': 'Burbuja Cyber',
        'description': 'Burbuja de chat cian oscuro',
        'priceCoins': 90,
        'effectivePriceCoins': 90,
        'previewConfig': {'color': '#2DD4BF'},
        'owned': false,
        'equipped': false,
      },
      {
        'id': 'deal_typica',
        'category': 'deal',
        'name': '2x1 Latte en Cafe Typica',
        'description': 'Válido de lunes a viernes en Cochabamba',
        'priceCoins': 80,
        'effectivePriceCoins': 80,
        'previewConfig': {
          'partnerName': 'Cafe Typica',
          'badge': '-20% PLUS',
          'imageUrl':
              'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=800',
        },
        'owned': false,
        'equipped': false,
      },
      {
        'id': 'merch_hoodie',
        'category': 'merch',
        'name': 'Hoodie Nexus Edición 2026',
        'description': 'Algodón pesado con bordado minimalista',
        'priceCoins': 250,
        'effectivePriceCoins': 250,
        'previewConfig': {
          'partnerName': 'Nexus Merch',
          'badge': 'EDICIÓN LIMITADA',
          'imageUrl':
              'https://images.unsplash.com/photo-1556821840-3a63f95609a7?w=800',
        },
        'owned': false,
        'equipped': false,
      },
    ]);

    _missions.addAll([
      {
        'id': 'mis_checkin',
        'title': 'Check-In diario',
        'subtitle': 'Ingresa a tu comunidad favorita hoy',
        'basePoints': 20,
        'rewardPoints': 40,
        'multiplier': 2,
        'iconKey': 'spark',
        'claimedToday': false,
      },
    ]);

    _vipClubs.addAll([
      {
        'id': 'vip_cine',
        'title': 'Club Cineastas',
        'description': 'Acceso anticipado a funciones y charlas',
        'monthlyCoins': 150,
        'badgeColor': '#D9A441',
        'subscribersCount': 19,
        'isSubscribed': false,
        'host': leaderProfile,
      },
    ]);

    _walletTxs.addAll([
      {
        'id': 'tx_01',
        'direction': 'in',
        'amount': 200,
        'txType': 'welcome_bonus',
        'note': 'Bono de bienvenida Nexus',
        'createdAt': '2026-02-01T10:00:00Z',
      },
    ]);

    _quizzes.addAll([
      {
        'id': 'quiz_01',
        'communityId': 'comm_anime_01',
        'title': 'Trivia Studio Ghibli',
        'description': 'Pon a prueba tus conocimientos de animación',
        'questionCount': 2,
        'playsCount': 12,
        'topScore': 180,
        'coverImageUrl':
            'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=800',
        'myBestScore': null,
        'author': leaderProfile,
        'questions': [
          {
            'id': 'q1',
            'prompt': '¿Quién dirigió El Viaje de Chihiro?',
            'options': ['Hayao Miyazaki', 'Makoto Shinkai', 'Hideaki Anno'],
            'correctIndex': 0,
            'timeLimitSec': 15,
          },
          {
            'id': 'q2',
            'prompt': '¿En qué año se estrenó Suzume?',
            'options': ['2019', '2022', '2025'],
            'correctIndex': 1,
            'timeLimitSec': 15,
          },
        ],
      },
    ]);
    _quizLeaderboard['quiz_01'] = [
      {
        'rank': 1,
        'score': 180,
        'correctCount': 2,
        'totalQuestions': 2,
        'elapsedMs': 6400,
        'member': leaderProfile,
      },
    ];

    _albums.addAll([
      {
        'id': 'alb_01',
        'title': 'Eventos 2026',
        'description': 'Fotos de encuentros presenciales',
        'itemCount': 1,
      },
    ]);
    _sharedItems.addAll([
      {
        'id': 'med_01',
        'albumId': 'alb_01',
        'albumTitle': 'Eventos 2026',
        'title': 'Charla apertura DevFest',
        'imageUrl':
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=800',
        'likesCount': 4,
        'isLiked': false,
        'createdAt': '2026-02-02T12:00:00Z',
        'uploader': leaderProfile,
      },
    ]);

    _reports.addAll([
      {
        'id': 'rep_01',
        'targetType': 'post',
        'targetId': 'post_wiki_01',
        'targetTitle': 'Archivo Studio Ghibli',
        'reporterNickname': 'Renji Cbba',
        'reason': 'Revisión para Catálogo Dorado',
        'status': 'open',
        'createdAt': '2026-02-03T13:00:00Z',
      },
    ]);
    _modLogs.addAll([
      {
        'id': 'log_01',
        'actorNickname': 'Akira Sensei',
        'actionType': 'feature_post',
        'targetType': 'post',
        'targetId': 'post_blog_01',
        'reason': 'Contenido editorial destacado',
        'createdAt': '2026-02-01T15:00:00Z',
      },
    ]);
    _broadcasts.addAll([
      {
        'id': 'bc_01',
        'communityId': 'comm_anime_01',
        'title': 'Estreno este fin de semana',
        'message': 'Reserva tu asiento en la pestaña Eventos.',
        'createdAt': '2026-02-04T09:00:00Z',
      },
    ]);
  }

  FakeBackendResponse handle(
    String method,
    Uri uri, {
    String? rawBody,
    Map<String, String>? headers,
  }) {
    final path = uri.path;
    if (forceErrorPaths.any((p) => path.startsWith(p))) {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(500, {
          'error': {
            'code': 'FORCED_TEST_ERROR',
            'message': 'Error simulado para pruebas de resiliencia.',
          },
        }),
      );
    }

    Map<String, dynamic> body = {};
    if (rawBody != null && rawBody.trim().isNotEmpty) {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    }

    if (method == 'GET' && path == '/health') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'status': 'ok',
          'service': 'nexus-backend-fake',
          'communitiesCount': _communities.length,
        }),
      );
    }

    // Auth
    if (method == 'POST' && path == '/api/v1/auth/login') {
      final email = (body['email'] as String? ?? '').trim().toLowerCase();
      final pass = body['password'] as String? ?? '';
      final user = _users.values.cast<Map<String, dynamic>?>().firstWhere(
        (u) => (u?['email'] as String?)?.toLowerCase() == email,
        orElse: () => null,
      );
      if (user == null || _passwords[email] != pass) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(401, {
            'error': {
              'code': 'INVALID_CREDENTIALS',
              'message': 'Correo o contraseña incorrectos.',
            },
          }),
        );
      }
      _activeUserId = user['id'] as String;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'accessToken': 'tok_access_$_activeUserId',
          'refreshToken': 'tok_refresh_$_activeUserId',
          'user': activeUser,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/auth/register') {
      final email = (body['email'] as String? ?? '').trim().toLowerCase();
      final pass = body['password'] as String? ?? '';
      final name = (body['globalName'] as String? ?? '').trim();
      if (email.isEmpty || !email.contains('@') || pass.length < 6 || name.length < 2) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(400, {
            'error': {
              'code': 'VALIDATION_ERROR',
              'message': 'Completa un correo válido, nombre y contraseña de al menos 6 caracteres.',
            },
          }),
        );
      }
      final id = _nextId('usr');
      _users[id] = {
        'id': id,
        'email': email,
        'globalName': name,
        'avatarColor': '#5B5BD6',
        'avatarCharacter': 'kitsune',
        'interests': <String>[],
        'city': 'Cochabamba',
        'country': 'Bolivia',
        'region': 'bolivia',
        'onboardingCompleted': false,
        'isPremium': false,
        'premiumPlan': null,
        'premiumExpiresAt': null,
        'coinBalance': 100,
        'equippedFrameId': null,
        'equippedBubbleId': null,
        'ownedItemIds': <String>[],
        'blockedUserIds': <String>[],
        'createdAt': DateTime.now().toIso8601String(),
      };
      _passwords[email] = pass;
      _activeUserId = id;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(201, {
          'accessToken': 'tok_access_$id',
          'refreshToken': 'tok_refresh_$id',
          'user': activeUser,
        }),
      );
    }

    if (method == 'GET' && path == '/api/v1/auth/me') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'user': activeUser}),
      );
    }

    if (method == 'PATCH' && path == '/api/v1/auth/preferences') {
      for (final key in [
        'avatarCharacter',
        'avatarColor',
        'interests',
        'city',
        'country',
        'region',
        'onboardingCompleted',
      ]) {
        if (body.containsKey(key)) {
          activeUser[key] = body[key];
        }
      }
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'user': activeUser}),
      );
    }

    if (method == 'POST' &&
        (path == '/api/v1/auth/logout' || path == '/api/v1/auth/logout-all')) {
      return _record(method, uri, FakeBackendResponse.json(200, {'ok': true}));
    }

    if (method == 'DELETE' && path == '/api/v1/auth/me') {
      return _record(method, uri, FakeBackendResponse.json(200, {'deleted': true}));
    }

    if (method == 'POST' && path == '/api/v1/auth/refresh') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'accessToken': 'tok_access_$_activeUserId',
          'refreshToken': 'tok_refresh_$_activeUserId',
        }),
      );
    }

    // Communities
    if (method == 'GET' && path == '/api/v1/communities/mine') {
      final mine = _communities
          .where((c) => c['isJoined'] == true)
          .map(_hydrateCommunity)
          .toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'communities': mine}),
      );
    }

    if (method == 'GET' && path == '/api/v1/communities') {
      final q = (uri.queryParameters['q'] ?? '').trim().toLowerCase();
      final list = _communities
          .where((c) {
            if (q.isEmpty) return true;
            return (c['name'] as String).toLowerCase().contains(q) ||
                (c['tagline'] as String).toLowerCase().contains(q) ||
                (c['category'] as String).toLowerCase().contains(q);
          })
          .map(_hydrateCommunity)
          .toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'communities': list}),
      );
    }

    if (method == 'POST' && path == '/api/v1/communities') {
      final id = _nextId('comm');
      final comm = {
        'id': id,
        'slug': id,
        'name': body['name'] ?? 'Nueva Comunidad',
        'tagline': body['tagline'] ?? '',
        'description': body['description'] ?? '',
        'category': body['category'] ?? 'General',
        'primaryColor': body['primaryColor'] ?? '#5B5BD6',
        'accentColor': body['accentColor'] ?? '#5B5BD6',
        'bannerUrl':
            'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1000',
        'iconEmoji': body['iconEmoji'] ?? 'spark',
        'memberCount': 1,
        'postsCount': 0,
        'isJoined': true,
      };
      _communities.add(comm);
      _profiles[id] = {
        _activeUserId: {
          'id': _nextId('mem'),
          'communityId': id,
          'role': 'owner',
          'nickname': activeUser['globalName'],
          'bio': '',
          'avatarColor': activeUser['avatarColor'],
          'avatarCharacter': activeUser['avatarCharacter'],
          'isPremium': activeUser['isPremium'],
          'rep': 10,
          'level': 1,
          'nextLevelRep': 100,
          'checkinStreak': 0,
          'titles': <Map<String, dynamic>>[],
          'isHidden': false,
          'isBanned': false,
          'followersCount': 0,
          'followingCount': 0,
          'isFollowing': false,
          'joinedAt': DateTime.now().toIso8601String(),
        },
      };
      return _record(
        method,
        uri,
        FakeBackendResponse.json(201, {'community': _hydrateCommunity(comm)}),
      );
    }

    final joinMatch = RegExp(r'^/api/v1/communities/([^/]+)/join$').firstMatch(path);
    if (method == 'POST' && joinMatch != null) {
      final cid = joinMatch.group(1)!;
      final comm = _communities.firstWhere(
        (c) => c['id'] == cid,
        orElse: () => _communities.first,
      );
      comm['isJoined'] = true;
      comm['memberCount'] = (comm['memberCount'] as int) + 1;
      _profiles.putIfAbsent(cid, () => {});
      _profiles[cid]![_activeUserId] = {
        'id': _nextId('mem'),
        'communityId': cid,
        'role': 'member',
        'nickname': (body['nickname'] as String?) ?? activeUser['globalName'],
        'bio': 'Nuevo miembro',
        'avatarColor': activeUser['avatarColor'],
        'avatarCharacter': activeUser['avatarCharacter'],
        'isPremium': activeUser['isPremium'],
        'rep': 15,
        'level': 1,
        'nextLevelRep': 100,
        'checkinStreak': 0,
        'titles': <Map<String, dynamic>>[],
        'isHidden': false,
        'isBanned': false,
        'followersCount': 0,
        'followingCount': 0,
        'isFollowing': false,
        'joinedAt': DateTime.now().toIso8601String(),
      };
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'community': _hydrateCommunity(comm)}),
      );
    }

    final commMetaMatch = RegExp(r'^/api/v1/communities/([^/]+)$').firstMatch(path);
    if (method == 'GET' && commMetaMatch != null) {
      final cid = commMetaMatch.group(1)!;
      final comm = _communities.firstWhere(
        (c) => c['id'] == cid,
        orElse: () => _communities.first,
      );
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'community': _hydrateCommunity(comm)}),
      );
    }

    // Global chats & wallet
    if (method == 'GET' && path == '/api/v1/chats/global') {
      final globalThreads =
          _threads.where((t) => t['communityId'] == null).toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'threads': globalThreads}),
      );
    }

    if (method == 'GET' && path == '/api/v1/wallet') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'transactions': _walletTxs,
        }),
      );
    }

    // Events
    if (method == 'GET' && path == '/api/v1/events') {
      final cat = uri.queryParameters['category'] ?? '';
      final reg = uri.queryParameters['region'] ?? '';
      final q = (uri.queryParameters['q'] ?? '').trim().toLowerCase();
      final filtered = _events.where((e) {
        if (cat.isNotEmpty && e['category'] != cat) return false;
        if (reg.isNotEmpty && e['region'] != reg) return false;
        if (q.isNotEmpty) {
          final hay =
              '${e['title']} ${e['subtitle']} ${e['city']} ${e['venue']}'.toLowerCase();
          if (!hay.contains(q)) return false;
        }
        return true;
      }).toList();

      final userCity = (activeUser['city'] as String?) ?? 'Cochabamba';
      final userRegion = (activeUser['region'] as String?) ?? 'bolivia';
      final nearby = _events
          .where(
            (e) =>
                (e['city'] as String).toLowerCase() == userCity.toLowerCase() ||
                e['region'] == userRegion,
          )
          .toList();
      final globalRecs =
          _events.where((e) => e['region'] != 'bolivia').toList();

      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'city': '${activeUser['city']}, ${activeUser['country']}',
          'userLocation': {
            'city': activeUser['city'],
            'country': activeUser['country'],
            'region': activeUser['region'],
          },
          'events': filtered,
          'nearbyEvents': nearby,
          'recommendedGlobalEvents': globalRecs,
          'sponsors': _sponsors,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/events') {
      final id = _nextId('evt');
      final lat = (body['latitude'] as num?)?.toDouble() ?? -17.3895;
      final lng = (body['longitude'] as num?)?.toDouble() ?? -66.1568;
      final ev = {
        'id': id,
        'city': body['city'] ?? 'Cochabamba',
        'country': body['country'] ?? 'Bolivia',
        'region': body['region'] ?? 'bolivia',
        'category': body['category'] ?? 'anime',
        'title': body['title'] ?? 'Evento Nuevo',
        'subtitle': body['subtitle'] ?? 'Encuentro de comunidad',
        'description': body['description'] ?? 'Publicado desde Nexus.',
        'venue': body['venue'] ?? 'Sede Central',
        'zone': body['zone'] ?? 'Centro',
        'address': body['address'] ?? '',
        'hostName': activeUser['globalName'],
        'hostCharacterId': activeUser['avatarCharacter'],
        'latitude': lat,
        'longitude': lng,
        'googleCalendarUrl':
            'https://calendar.google.com/calendar/render?action=TEMPLATE&text=${Uri.encodeComponent((body['title'] as String?) ?? 'Evento')}',
        'osmUrl':
            'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=16/$lat/$lng',
        'icsPath': '/api/v1/events/$id/calendar.ics',
        'startsAt': '2026-12-18T19:00:00-04:00',
        'dateDay': body['dateDay'] ?? '18',
        'dateMonth': body['dateMonth'] ?? 'DIC',
        'timeLabel': body['timeLabel'] ?? '19:00',
        'priceLabel': body['priceLabel'] ?? 'Gratuito',
        'coverImageUrl': body['coverImageUrl'] ??
            'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1200',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'goingCount': 1,
        'isGoing': true,
        'myShowtime': null,
        'sponsor': null,
        'isFeatured': false,
      };
      _events.insert(0, ev);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(201, {'event': ev}),
      );
    }

    final rsvpMatch = RegExp(r'^/api/v1/events/([^/]+)/rsvp$').firstMatch(path);
    if (method == 'POST' && rsvpMatch != null) {
      final id = rsvpMatch.group(1)!;
      final ev = _events.firstWhere(
        (e) => e['id'] == id,
        orElse: () => _events.first,
      );
      final showtime = body['showtime'] as String?;
      final currentGoing = ev['isGoing'] == true;
      final currentShowtime = ev['myShowtime'] as String?;

      if (showtime != null && showtime.isNotEmpty) {
        if (currentGoing && currentShowtime == showtime) {
          ev['isGoing'] = false;
          ev['myShowtime'] = null;
          ev['goingCount'] = ((ev['goingCount'] as int) - 1).clamp(0, 999999);
        } else {
          if (!currentGoing) {
            ev['goingCount'] = (ev['goingCount'] as int) + 1;
          }
          ev['isGoing'] = true;
          ev['myShowtime'] = showtime;
        }
      } else {
        if (currentGoing) {
          ev['isGoing'] = false;
          ev['myShowtime'] = null;
          ev['goingCount'] = ((ev['goingCount'] as int) - 1).clamp(0, 999999);
        } else {
          ev['isGoing'] = true;
          ev['goingCount'] = (ev['goingCount'] as int) + 1;
        }
      }

      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'isGoing': ev['isGoing'],
          'event': ev,
        }),
      );
    }

    final icsMatch =
        RegExp(r'^/api/v1/events/([^/]+)/calendar\.ics$').firstMatch(path);
    if (method == 'GET' && icsMatch != null) {
      final id = icsMatch.group(1)!;
      final ev = _events.firstWhere(
        (e) => e['id'] == id,
        orElse: () => _events.first,
      );
      final ics = [
        'BEGIN:VCALENDAR',
        'VERSION:2.0',
        'PRODID:-//Nexus ReAmino//Events//ES',
        'BEGIN:VEVENT',
        'UID:${ev['id']}@reamino.app',
        'DTSTAMP:20261124T200000Z',
        'DTSTART:20261128T130000Z',
        'SUMMARY:${ev['title']}',
        'LOCATION:${ev['venue']}, ${ev['city']}',
        'GEO:${ev['latitude']};${ev['longitude']}',
        'END:VEVENT',
        'END:VCALENDAR',
      ].join('\r\n');
      return _record(
        method,
        uri,
        FakeBackendResponse.text(
          200,
          ics,
          contentType: 'text/calendar; charset=utf-8',
          extraHeaders: {
            'content-disposition': 'attachment; filename="${ev['id']}.ics"',
          },
        ),
      );
    }

    // Community Feed & Content
    final feedMatch = RegExp(r'^/api/v1/communities/([^/]+)/feed$').firstMatch(path);
    if (method == 'GET' && feedMatch != null) {
      final cid = feedMatch.group(1)!;
      final tab = uri.queryParameters['tab'] ?? 'featured';
      final items = _posts.where((p) {
        if (p['communityId'] != cid) return false;
        if (tab == 'featured') return p['isFeatured'] == true;
        if (tab == 'wikis') return p['postType'] == 'wiki';
        if (tab == 'polls') return p['postType'] == 'poll';
        return true;
      }).toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'tab': tab,
          'items': items,
          'nextCursor': null,
          'hasMore': false,
        }),
      );
    }

    final checkinMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/checkin$').firstMatch(path);
    if (method == 'POST' && checkinMatch != null) {
      final cid = checkinMatch.group(1)!;
      final prof = _myProfileFor(cid);
      final already = _checkedInCommunities.contains(cid);
      if (!already) {
        _checkedInCommunities.add(cid);
        prof['rep'] = (prof['rep'] as int) + 25;
        prof['checkinStreak'] = (prof['checkinStreak'] as int) + 1;
        prof['lastCheckinDay'] =
            DateTime.now().toUtc().toIso8601String().substring(0, 10);
        activeUser['coinBalance'] = (activeUser['coinBalance'] as int) + 15;
      }
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'alreadyCheckedIn': already,
          'repAwarded': already ? 0 : 25,
          'coinsAwarded': already ? 0 : 15,
          'profile': prof,
          'coinBalance': activeUser['coinBalance'],
        }),
      );
    }

    final createPostMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts$').firstMatch(path);
    if (method == 'POST' && createPostMatch != null) {
      final cid = createPostMatch.group(1)!;
      final id = _nextId('post');
      final rawOpts = (body['pollOptions'] as List?) ?? const [];
      final pollOpts = <Map<String, dynamic>>[];
      for (var i = 0; i < rawOpts.length; i++) {
        pollOpts.add({'id': 'opt_${id}_$i', 'label': '${rawOpts[i]}', 'votes': 0});
      }
      final post = {
        'id': id,
        'communityId': cid,
        'postType': body['postType'] ?? 'blog',
        'title': body['title'] ?? 'Nueva publicación',
        'bodyBcuis': body['bodyBcuis'] ?? '',
        'coverImageUrl': body['coverImageUrl'],
        'tags': (body['tags'] as List?) ?? const <String>[],
        'wikiAttributes': Map<String, String>.from(
          (body['wikiAttributes'] as Map?) ?? const {},
        ),
        'wikiStatus': 'none',
        'pollOptions': pollOpts,
        'myVoteOptionId': null,
        'totalVotes': 0,
        'isFeatured': false,
        'propsTotal': 0,
        'likesCount': 0,
        'isLiked': false,
        'commentsCount': 0,
        'createdAt': DateTime.now().toIso8601String(),
        'author': _myProfileFor(cid),
      };
      _posts.insert(0, post);
      return _record(method, uri, FakeBackendResponse.json(201, {'post': post}));
    }

    final postDetailMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)$').firstMatch(path);
    if (method == 'GET' && postDetailMatch != null) {
      final pid = postDetailMatch.group(2)!;
      final post = _posts.firstWhere(
        (p) => p['id'] == pid,
        orElse: () => _posts.first,
      );
      return _record(method, uri, FakeBackendResponse.json(200, {'post': post}));
    }

    final postCommentsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/comments$')
            .firstMatch(path);
    if (postCommentsMatch != null) {
      final cid = postCommentsMatch.group(1)!;
      final pid = postCommentsMatch.group(2)!;
      if (method == 'GET') {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(200, {
            'items': _comments[pid] ?? const <Map<String, dynamic>>[],
            'nextCursor': null,
            'hasMore': false,
          }),
        );
      }
      if (method == 'POST') {
        final comment = {
          'id': _nextId('cmt'),
          'body': body['body'] ?? '',
          'createdAt': DateTime.now().toIso8601String(),
          'author': _myProfileFor(cid),
        };
        _comments.putIfAbsent(pid, () => []).add(comment);
        final post = _posts.firstWhere((p) => p['id'] == pid);
        post['commentsCount'] = (post['commentsCount'] as int) + 1;
        return _record(
          method,
          uri,
          FakeBackendResponse.json(201, {'comment': comment}),
        );
      }
    }

    final postLikeMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/like$')
            .firstMatch(path);
    if (method == 'POST' && postLikeMatch != null) {
      final pid = postLikeMatch.group(2)!;
      final post = _posts.firstWhere((p) => p['id'] == pid);
      final liked = !(post['isLiked'] == true);
      post['isLiked'] = liked;
      post['likesCount'] =
          ((post['likesCount'] as int) + (liked ? 1 : -1)).clamp(0, 999999);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'isLiked': liked,
          'likesCount': post['likesCount'],
        }),
      );
    }

    final postVoteMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/vote$')
            .firstMatch(path);
    if (method == 'POST' && postVoteMatch != null) {
      final pid = postVoteMatch.group(2)!;
      final optionId = body['optionId'] as String?;
      final post = _posts.firstWhere((p) => p['id'] == pid);
      post['myVoteOptionId'] = optionId;
      for (final opt in (post['pollOptions'] as List)) {
        if (opt['id'] == optionId) {
          opt['votes'] = (opt['votes'] as int) + 1;
        }
      }
      post['totalVotes'] = (post['totalVotes'] as int) + 1;
      return _record(method, uri, FakeBackendResponse.json(200, {'post': post}));
    }

    final postPropsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/props$')
            .firstMatch(path);
    if (method == 'POST' && postPropsMatch != null) {
      final pid = postPropsMatch.group(2)!;
      final amount = (body['amount'] as num?)?.toInt() ?? 5;
      final bal = activeUser['coinBalance'] as int;
      if (bal < amount) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(400, {
            'error': {'code': 'INSUFFICIENT_COINS', 'message': 'Monedas insuficientes.'},
          }),
        );
      }
      activeUser['coinBalance'] = bal - amount;
      final post = _posts.firstWhere((p) => p['id'] == pid);
      post['propsTotal'] = (post['propsTotal'] as int) + amount;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'propsTotal': post['propsTotal'],
        }),
      );
    }

    final postExportMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/export\.md$')
            .firstMatch(path);
    if (method == 'GET' && postExportMatch != null) {
      final pid = postExportMatch.group(2)!;
      final post = _posts.firstWhere((p) => p['id'] == pid);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'filename': '$pid.md',
          'markdown': '# ${post['title']}\n\n${post['bodyBcuis']}',
        }),
      );
    }

    final submitWikiMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/posts/([^/]+)/submit-wiki$')
            .firstMatch(path);
    if (method == 'POST' && submitWikiMatch != null) {
      final pid = submitWikiMatch.group(2)!;
      final post = _posts.firstWhere((p) => p['id'] == pid);
      post['wikiStatus'] = 'submitted';
      return _record(method, uri, FakeBackendResponse.json(200, {'post': post}));
    }

    // Chats
    final commChatsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/chats$').firstMatch(path);
    if (commChatsMatch != null) {
      final cid = commChatsMatch.group(1)!;
      if (method == 'GET') {
        final list = _threads.where((t) => t['communityId'] == cid).toList();
        return _record(
          method,
          uri,
          FakeBackendResponse.json(200, {
            'threads': list,
            'pendingInvitationsCount': 0,
          }),
        );
      }
      if (method == 'POST') {
        final id = _nextId('thr');
        final thr = {
          'id': id,
          'communityId': cid,
          'title': body['title'] ?? 'Nuevo Chat',
          'description': body['description'] ?? '',
          'threadType': body['threadType'] ?? 'public',
          'roomMode': body['roomMode'] ?? 'chat',
          'screening': {'active': false, 'isPlaying': false, 'positionSec': 0.0},
          'playlist': <Map<String, dynamic>>[],
          'voiceRoster': <Map<String, dynamic>>[],
          'messageCount': 0,
        };
        _threads.add(thr);
        _messages[id] = [];
        return _record(method, uri, FakeBackendResponse.json(201, {'thread': thr}));
      }
    }

    final invMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/chats/invitations$').firstMatch(path);
    if (method == 'GET' && invMatch != null) {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'invitations': const <Map<String, dynamic>>[]}),
      );
    }

    final msgMatch = RegExp(r'^/api/v1/chats/([^/]+)/messages$').firstMatch(path);
    if (msgMatch != null) {
      final tid = msgMatch.group(1)!;
      final thr = _threads.firstWhere(
        (t) => t['id'] == tid,
        orElse: () => _threads.first,
      );
      if (method == 'GET') {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(200, {
            'thread': thr,
            'items': _messages[tid] ?? const <Map<String, dynamic>>[],
            'nextCursor': null,
            'hasMore': false,
          }),
        );
      }
      if (method == 'POST') {
        final msg = {
          'id': _nextId('msg'),
          'threadId': tid,
          'senderUserId': _activeUserId,
          'senderName': activeUser['globalName'],
          'senderAvatarColor': activeUser['avatarColor'],
          'senderAvatarCharacter': activeUser['avatarCharacter'],
          'messageType': body['messageType'] ?? 'text',
          'content': body['content'] ?? '',
          'createdAt': DateTime.now().toIso8601String(),
        };
        _messages.putIfAbsent(tid, () => []).add(msg);
        thr['lastMessage'] = msg;
        thr['messageCount'] = (thr['messageCount'] as int) + 1;
        return _record(method, uri, FakeBackendResponse.json(201, {'message': msg}));
      }
    }

    // Isolated Community Profile
    final memberMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/members/([^/]+)$').firstMatch(path);
    if (method == 'GET' && memberMatch != null) {
      final cid = memberMatch.group(1)!;
      final mid = memberMatch.group(2)!;
      final prof = _findMemberById(cid, mid);
      final memberPosts = _posts
          .where((p) => p['communityId'] == cid && (p['author'] as Map)['id'] == prof['id'])
          .toList();
      final isSelf = prof['id'] == _myProfileFor(cid)['id'];
      // Strictly isolated: never emits email or coinBalance!
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'profile': prof,
          'posts': memberPosts,
          'wall': _wallComments[prof['id']] ?? const <Map<String, dynamic>>[],
          'isSelf': isSelf,
          'isBlocked': false,
        }),
      );
    }

    final followMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/members/([^/]+)/follow$')
            .firstMatch(path);
    if (method == 'POST' && followMatch != null) {
      final cid = followMatch.group(1)!;
      final mid = followMatch.group(2)!;
      final prof = _findMemberById(cid, mid);
      final next = !(prof['isFollowing'] == true);
      prof['isFollowing'] = next;
      prof['followersCount'] =
          ((prof['followersCount'] as int) + (next ? 1 : -1)).clamp(0, 999999);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'isFollowing': next,
          'followersCount': prof['followersCount'],
        }),
      );
    }

    final editMeMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/members/me$').firstMatch(path);
    if (method == 'PATCH' && editMeMatch != null) {
      final cid = editMeMatch.group(1)!;
      final prof = _myProfileFor(cid);
      if (body['nickname'] != null) prof['nickname'] = body['nickname'];
      if (body['bio'] != null) prof['bio'] = body['bio'];
      return _record(method, uri, FakeBackendResponse.json(200, {'profile': prof}));
    }

    final wallMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/members/([^/]+)/wall$')
            .firstMatch(path);
    if (method == 'POST' && wallMatch != null) {
      final cid = wallMatch.group(1)!;
      final mid = wallMatch.group(2)!;
      final comment = {
        'id': _nextId('wall'),
        'body': body['body'] ?? '',
        'createdAt': DateTime.now().toIso8601String(),
        'author': _myProfileFor(cid),
      };
      _wallComments.putIfAbsent(mid, () => []).add(comment);
      return _record(method, uri, FakeBackendResponse.json(201, {'comment': comment}));
    }

    // Quizzes
    final quizzesMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/quizzes$').firstMatch(path);
    if (quizzesMatch != null) {
      final cid = quizzesMatch.group(1)!;
      if (method == 'GET') {
        final items = _quizzes.where((q) => q['communityId'] == cid).toList();
        return _record(
          method,
          uri,
          FakeBackendResponse.json(200, {
            'items': items,
            'nextCursor': null,
            'hasMore': false,
          }),
        );
      }
      if (method == 'POST') {
        final id = _nextId('quiz');
        final qs = (body['questions'] as List?) ?? const [];
        final quiz = {
          'id': id,
          'communityId': cid,
          'title': body['title'] ?? 'Quiz',
          'description': body['description'] ?? '',
          'questionCount': qs.length,
          'playsCount': 0,
          'topScore': 0,
          'coverImageUrl': null,
          'myBestScore': null,
          'author': _myProfileFor(cid),
          'questions': qs,
        };
        _quizzes.insert(0, quiz);
        _quizLeaderboard[id] = [];
        return _record(method, uri, FakeBackendResponse.json(201, {'quiz': quiz}));
      }
    }

    final quizDetailMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/quizzes/([^/]+)$').firstMatch(path);
    if (method == 'GET' && quizDetailMatch != null) {
      final qid = quizDetailMatch.group(2)!;
      final quiz = _quizzes.firstWhere((q) => q['id'] == qid, orElse: () => _quizzes.first);
      return _record(method, uri, FakeBackendResponse.json(200, {'quiz': quiz}));
    }

    final quizBoardMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/quizzes/([^/]+)/leaderboard$')
            .firstMatch(path);
    if (method == 'GET' && quizBoardMatch != null) {
      final qid = quizBoardMatch.group(2)!;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'leaderboard': _quizLeaderboard[qid] ?? const <Map<String, dynamic>>[],
        }),
      );
    }

    final quizSubmitMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/quizzes/([^/]+)/submit$')
            .firstMatch(path);
    if (method == 'POST' && quizSubmitMatch != null) {
      final cid = quizSubmitMatch.group(1)!;
      final qid = quizSubmitMatch.group(2)!;
      final quiz = _quizzes.firstWhere((q) => q['id'] == qid, orElse: () => _quizzes.first);
      final qs = (quiz['questions'] as List?) ?? const [];
      final answers = (body['answers'] as List?) ?? const [];
      var correct = 0;
      for (var i = 0; i < qs.length && i < answers.length; i++) {
        if (answers[i] == qs[i]['correctIndex']) correct++;
      }
      final score = correct * 100;
      final entry = {
        'rank': 1,
        'score': score,
        'correctCount': correct,
        'totalQuestions': qs.length,
        'elapsedMs': body['elapsedMs'] ?? 3200,
        'member': _myProfileFor(cid),
      };
      final board = _quizLeaderboard.putIfAbsent(qid, () => []);
      board.insert(0, entry);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'attempt': {
            'score': score,
            'correctCount': correct,
            'totalQuestions': qs.length,
          },
          'repAwarded': 20,
          'leaderboard': board,
        }),
      );
    }

    // Shared Folder
    final folderMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/shared-folder$').firstMatch(path);
    if (method == 'GET' && folderMatch != null) {
      final albumId = uri.queryParameters['albumId'];
      final items = _sharedItems
          .where((it) => albumId == null || it['albumId'] == albumId)
          .toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'albums': _albums,
          'items': items,
          'nextCursor': null,
          'hasMore': false,
        }),
      );
    }

    final folderAlbumMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/shared-folder/albums$')
            .firstMatch(path);
    if (method == 'POST' && folderAlbumMatch != null) {
      final alb = {
        'id': _nextId('alb'),
        'title': body['title'] ?? 'Álbum',
        'description': body['description'] ?? '',
        'itemCount': 0,
      };
      _albums.add(alb);
      return _record(method, uri, FakeBackendResponse.json(201, {'album': alb}));
    }

    final folderItemMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/shared-folder/items$')
            .firstMatch(path);
    if (method == 'POST' && folderItemMatch != null) {
      final cid = folderItemMatch.group(1)!;
      final item = {
        'id': _nextId('med'),
        'albumId': body['albumId'],
        'albumTitle': 'Eventos 2026',
        'title': body['title'] ?? 'Foto',
        'imageUrl': body['imageUrl'] ??
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=800',
        'likesCount': 0,
        'isLiked': false,
        'createdAt': DateTime.now().toIso8601String(),
        'uploader': _myProfileFor(cid),
      };
      _sharedItems.insert(0, item);
      return _record(method, uri, FakeBackendResponse.json(201, {'item': item}));
    }

    final folderLikeMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/shared-folder/items/([^/]+)/like$')
            .firstMatch(path);
    if (method == 'POST' && folderLikeMatch != null) {
      final mid = folderLikeMatch.group(2)!;
      final item = _sharedItems.firstWhere((i) => i['id'] == mid);
      final liked = !(item['isLiked'] == true);
      item['isLiked'] = liked;
      item['likesCount'] =
          ((item['likesCount'] as int) + (liked ? 1 : -1)).clamp(0, 999999);
      return _record(method, uri, FakeBackendResponse.json(200, {'item': item}));
    }

    // ACM
    final acmReportsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/acm/reports$').firstMatch(path);
    if (method == 'GET' && acmReportsMatch != null) {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'reports': _reports}),
      );
    }

    final acmLogsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/acm/logs$').firstMatch(path);
    if (method == 'GET' && acmLogsMatch != null) {
      return _record(method, uri, FakeBackendResponse.json(200, {'logs': _modLogs}));
    }

    final broadcastsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/broadcasts$').firstMatch(path);
    if (method == 'GET' && broadcastsMatch != null) {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'broadcasts': _broadcasts}),
      );
    }

    final acmActionsMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/acm/actions$').firstMatch(path);
    if (method == 'POST' && acmActionsMatch != null) {
      final cid = acmActionsMatch.group(1)!;
      final actionType = body['actionType'] as String? ?? 'dismiss_report';
      final targetId = body['targetId'] as String? ?? '';
      final reportId = body['reportId'] as String?;
      if (reportId != null) {
        for (final r in _reports) {
          if (r['id'] == reportId) r['status'] = 'resolved';
        }
      }
      if (actionType == 'approve_wiki') {
        for (final p in _posts) {
          if (p['id'] == targetId) p['wikiStatus'] = 'approved';
        }
      } else if (actionType == 'feature_post') {
        for (final p in _posts) {
          if (p['id'] == targetId) p['isFeatured'] = true;
        }
      }
      final log = {
        'id': _nextId('log'),
        'actorNickname': _myProfileFor(cid)['nickname'],
        'actionType': actionType,
        'targetType': body['targetType'] ?? 'post',
        'targetId': targetId,
        'reason': body['reason'] ?? '',
        'createdAt': DateTime.now().toIso8601String(),
      };
      _modLogs.insert(0, log);
      return _record(method, uri, FakeBackendResponse.json(200, {'modLog': log}));
    }

    final acmThemeMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/acm/theme$').firstMatch(path);
    if (method == 'PATCH' && acmThemeMatch != null) {
      final cid = acmThemeMatch.group(1)!;
      final comm = _communities.firstWhere((c) => c['id'] == cid);
      if (body['primaryColor'] != null) comm['primaryColor'] = body['primaryColor'];
      if (body['accentColor'] != null) comm['accentColor'] = body['accentColor'];
      if (body['tagline'] != null) comm['tagline'] = body['tagline'];
      if (body.containsKey('bannerUrl')) comm['bannerUrl'] = body['bannerUrl'];
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'community': _hydrateCommunity(comm)}),
      );
    }

    final acmBcMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/acm/broadcasts$').firstMatch(path);
    if (method == 'POST' && acmBcMatch != null) {
      final cid = acmBcMatch.group(1)!;
      final bc = {
        'id': _nextId('bc'),
        'communityId': cid,
        'title': body['title'] ?? 'Anuncio',
        'message': body['message'] ?? '',
        'createdAt': DateTime.now().toIso8601String(),
      };
      _broadcasts.insert(0, bc);
      return _record(method, uri, FakeBackendResponse.json(201, {'broadcast': bc}));
    }

    // Store & Rewards
    if (method == 'GET' && path == '/api/v1/store/catalog') {
      final isPrem = activeUser['isPremium'] == true;
      final owned = List<String>.from(activeUser['ownedItemIds'] as List);
      final eqFrame = activeUser['equippedFrameId'] as String?;
      final eqBubble = activeUser['equippedBubbleId'] as String?;
      final items = _storeItems.map((raw) {
        final copy = Map<String, dynamic>.from(raw);
        final price = copy['priceCoins'] as int;
        copy['effectivePriceCoins'] = isPrem ? (price * 0.8).round() : price;
        copy['owned'] = owned.contains(copy['id']);
        copy['equipped'] = copy['id'] == eqFrame || copy['id'] == eqBubble;
        return copy;
      }).toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'isPremium': isPrem,
          'premiumDiscountPercent': isPrem ? 20 : 0,
          'equippedFrameId': eqFrame,
          'equippedBubbleId': eqBubble,
          'items': items,
        }),
      );
    }

    if (method == 'GET' && path == '/api/v1/store/rewards') {
      final isPrem = activeUser['isPremium'] == true;
      final mult = isPrem ? 2 : 1;
      final missions = _missions.map((m) {
        final copy = Map<String, dynamic>.from(m);
        final base = copy['basePoints'] as int;
        copy['multiplier'] = mult;
        copy['rewardPoints'] = base * mult;
        copy['claimedToday'] = _claimedMissionsToday.contains(copy['id']);
        return copy;
      }).toList();
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'isPremium': isPrem,
          'multiplier': mult,
          'premiumDiscountPercent': isPrem ? 20 : 0,
          'earnedToday': _claimedMissionsToday.length * 20 * mult,
          'maxDailyPoints': 80 * mult,
          'missions': missions,
          'redemptions': _redemptions,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/store/rewards/claim') {
      final mid = body['missionId'] as String? ?? 'mis_checkin';
      final isPrem = activeUser['isPremium'] == true;
      final already = _claimedMissionsToday.contains(mid);
      final awarded = already ? 0 : (20 * (isPrem ? 2 : 1));
      if (!already) {
        _claimedMissionsToday.add(mid);
        activeUser['coinBalance'] = (activeUser['coinBalance'] as int) + awarded;
      }
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'alreadyClaimed': already,
          'pointsAwarded': awarded,
          'coinBalance': activeUser['coinBalance'],
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/store/redeem') {
      final itemId = body['itemId'] as String?;
      final item = _storeItems.firstWhere((i) => i['id'] == itemId);
      final isPrem = activeUser['isPremium'] == true;
      final base = item['priceCoins'] as int;
      final cost = isPrem ? (base * 0.8).round() : base;
      final bal = activeUser['coinBalance'] as int;
      if (bal < cost) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(400, {
            'error': {'code': 'INSUFFICIENT_COINS', 'message': 'Puntos insuficientes.'},
          }),
        );
      }
      activeUser['coinBalance'] = bal - cost;
      final preview = Map<String, dynamic>.from(item['previewConfig'] as Map);
      final redemption = {
        'id': _nextId('red'),
        'itemId': item['id'],
        'itemCategory': item['category'],
        'itemName': item['name'],
        'partnerName': preview['partnerName'] ?? 'Nexus Partner',
        'badge': preview['badge'] ?? 'CANJE',
        'pointsSpent': cost,
        'voucherCode': 'NX-${_idSeq}CBBA',
        'status': 'active',
        'createdAt': DateTime.now().toIso8601String(),
        'expiresAt': '2026-12-31T23:59:59Z',
      };
      _redemptions.insert(0, redemption);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(201, {
          'redemption': redemption,
          'coinBalance': activeUser['coinBalance'],
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/store/purchase') {
      final itemId = body['itemId'] as String?;
      final item = _storeItems.firstWhere((i) => i['id'] == itemId);
      final cost = item['priceCoins'] as int;
      final bal = activeUser['coinBalance'] as int;
      if (bal < cost) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(400, {
            'error': {'code': 'INSUFFICIENT_COINS', 'message': 'Puntos insuficientes.'},
          }),
        );
      }
      activeUser['coinBalance'] = bal - cost;
      final owned = List<String>.from(activeUser['ownedItemIds'] as List);
      if (!owned.contains(itemId)) owned.add(itemId!);
      activeUser['ownedItemIds'] = owned;
      if (item['category'] == 'frame') activeUser['equippedFrameId'] = itemId;
      if (item['category'] == 'bubble') activeUser['equippedBubbleId'] = itemId;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'equippedFrameId': activeUser['equippedFrameId'],
          'equippedBubbleId': activeUser['equippedBubbleId'],
          'ownedItemIds': owned,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/store/equip') {
      final itemId = body['itemId'] as String?;
      final cat = body['category'] as String?;
      if (cat == 'frame') activeUser['equippedFrameId'] = itemId;
      if (cat == 'bubble') activeUser['equippedBubbleId'] = itemId;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'equippedFrameId': activeUser['equippedFrameId'],
          'equippedBubbleId': activeUser['equippedBubbleId'],
        }),
      );
    }

    final vipListMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/vip$').firstMatch(path);
    if (method == 'GET' && vipListMatch != null) {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {'clubs': _vipClubs}),
      );
    }

    final vipSubMatch =
        RegExp(r'^/api/v1/communities/([^/]+)/vip/subscribe$').firstMatch(path);
    if (method == 'POST' && vipSubMatch != null) {
      final clubId = body['clubId'] as String?;
      final club = _vipClubs.firstWhere((c) => c['id'] == clubId, orElse: () => _vipClubs.first);
      final cost = club['monthlyCoins'] as int;
      final bal = activeUser['coinBalance'] as int;
      if (bal < cost) {
        return _record(
          method,
          uri,
          FakeBackendResponse.json(400, {
            'error': {'code': 'INSUFFICIENT_COINS', 'message': 'Puntos insuficientes.'},
          }),
        );
      }
      activeUser['coinBalance'] = bal - cost;
      club['isSubscribed'] = true;
      club['subscribersCount'] = (club['subscribersCount'] as int) + 1;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'coinBalance': activeUser['coinBalance'],
          'club': club,
        }),
      );
    }

    // Billing
    if (method == 'GET' && path == '/api/v1/billing/plans') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'plans': [
            {
              'id': 'monthly',
              'name': 'Nexus Plus Mensual',
              'badge': 'FLEXIBLE',
              'durationDays': 30,
              'amountBob': 35,
              'amountUsd': 5,
              'bonusCoins': 300,
              'perks': [
                'x2 puntos en misiones diarias',
                '20% de descuento en canjes',
                'Todos los marcos y burbujas',
              ],
            },
            {
              'id': 'annual',
              'name': 'Nexus Plus Anual',
              'badge': 'MEJOR VALOR',
              'durationDays': 365,
              'amountBob': 290,
              'amountUsd': 42,
              'bonusCoins': 1500,
              'perks': [
                'x2 puntos todo el año',
                '20% de descuento en Rewards',
                'Insignia dorada permanente',
              ],
            },
          ],
          'paymentMethods': ['qr', 'card', 'paypal'],
        }),
      );
    }

    if (method == 'GET' && path == '/api/v1/billing/status') {
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'isPremium': activeUser['isPremium'],
          'premiumPlan': activeUser['premiumPlan'],
          'premiumExpiresAt': activeUser['premiumExpiresAt'],
          'history': _billingHistory,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/billing/subscribe') {
      final planId = body['planId'] as String? ?? 'monthly';
      final isAnnual = planId == 'annual';
      final bonus = isAnnual ? 1500 : 300;
      activeUser['isPremium'] = true;
      activeUser['premiumPlan'] = planId;
      activeUser['premiumExpiresAt'] = '2027-11-24T00:00:00Z';
      activeUser['coinBalance'] = (activeUser['coinBalance'] as int) + bonus;
      final sub = {
        'id': _nextId('sub'),
        'planId': planId,
        'planName': isAnnual ? 'Nexus Plus Anual' : 'Nexus Plus Mensual',
        'paymentMethod': body['paymentMethod'] ?? 'qr',
        'paymentRef': 'NX-$_idSeq-BO',
        'amountBob': isAnnual ? 290 : 35,
        'amountUsd': isAnnual ? 42 : 5,
        'createdAt': DateTime.now().toIso8601String(),
      };
      _billingHistory.insert(0, sub);
      return _record(
        method,
        uri,
        FakeBackendResponse.json(201, {
          'subscription': sub,
          'user': activeUser,
        }),
      );
    }

    if (method == 'POST' && path == '/api/v1/billing/cancel') {
      activeUser['isPremium'] = false;
      activeUser['premiumPlan'] = null;
      activeUser['premiumExpiresAt'] = null;
      return _record(
        method,
        uri,
        FakeBackendResponse.json(200, {
          'cancelled': true,
          'user': activeUser,
        }),
      );
    }

    return _record(
      method,
      uri,
      FakeBackendResponse.json(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'Ruta no encontrada: $method $path'},
      }),
    );
  }

  Map<String, dynamic> _hydrateCommunity(Map<String, dynamic> comm) {
    final copy = Map<String, dynamic>.from(comm);
    final cid = copy['id'] as String;
    copy['myProfile'] = _profiles[cid]?[_activeUserId];
    return copy;
  }

  Map<String, dynamic> _myProfileFor(String cid) {
    return _profiles[cid]?[_activeUserId] ??
        _profiles['comm_anime_01']!['usr_leader_01']!;
  }

  Map<String, dynamic> _findMemberById(String cid, String mid) {
    final byComm = _profiles[cid] ?? const {};
    for (final prof in byComm.values) {
      if (prof['id'] == mid) return prof;
    }
    return _myProfileFor(cid);
  }

  FakeBackendResponse _record(
    String method,
    Uri uri,
    FakeBackendResponse response,
  ) {
    callLog.add(
      RecordedHttpCall(
        method: method,
        uri: uri,
        statusCode: response.statusCode,
      ),
    );
    return response;
  }
}

/// `HttpOverrides` redirecting API calls to [FakeReAminoBackend] and external
/// image / OpenStreetMap tile requests to a deterministic 1x1 PNG (or 404).
class E2eHttpOverrides extends HttpOverrides {
  E2eHttpOverrides(this.backend);

  final FakeReAminoBackend backend;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(backend);
  }
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.backend);

  final FakeReAminoBackend backend;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent = 'ReAminoE2E/1.0';

  @override
  Future<bool> Function(Uri url, String scheme, String? realm)? authenticate;

  @override
  Future<bool> Function(String host, int port, String scheme, String? realm)?
      authenticateProxy;

  @override
  bool Function(X509Certificate cert, String host, int port)?
      badCertificateCallback;

  @override
  Future<ConnectionTask<Socket>> Function(
    Uri url,
    String? proxyHost,
    int? proxyPort,
  )? connectionFactory;

  @override
  String Function(Uri url)? findProxy;

  @override
  void Function(String line)? keyLog;

  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) {}

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) {}

  @override
  void close({bool force = false}) {}

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) {
    final uri = Uri(
      scheme: port == 443 ? 'https' : 'http',
      host: host,
      port: port,
      path: path,
    );
    return openUrl(method, uri);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(method, url, backend);
  }

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      open('GET', host, port, path);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      open('POST', host, port, path);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      open('PUT', host, port, path);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      open('DELETE', host, port, path);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      open('PATCH', host, port, path);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      open('HEAD', host, port, path);

  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('HEAD', url);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = <String, List<String>>{};

  @override
  bool chunkedTransferEncoding = false;

  @override
  int contentLength = -1;

  @override
  ContentType? contentType;

  @override
  DateTime? date;

  @override
  DateTime? expires;

  @override
  String? host;

  @override
  DateTime? ifModifiedSince;

  @override
  bool persistentConnection = false;

  @override
  int? port;

  @override
  List<String>? operator [](String name) => _map[name.toLowerCase()];

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _map.putIfAbsent(name.toLowerCase(), () => <String>[]).add('$value');
  }

  @override
  void clear() => _map.clear();

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach(action);
  }

  @override
  void noFolding(String name) {}

  @override
  void remove(String name, Object value) {
    _map[name.toLowerCase()]?.remove('$value');
  }

  @override
  void removeAll(String name) => _map.remove(name.toLowerCase());

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = <String>['$value'];
  }

  @override
  String? value(String name) {
    final values = _map[name.toLowerCase()];
    if (values == null || values.isEmpty) return null;
    return values.first;
  }
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.method, this.uri, this.backend);

  @override
  final String method;

  @override
  final Uri uri;

  final FakeReAminoBackend backend;
  final BytesBuilder _body = BytesBuilder();
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();

  @override
  bool bufferOutput = true;

  @override
  int contentLength = -1;

  @override
  Encoding encoding = utf8;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = false;

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  List<Cookie> get cookies => const <Cookie>[];

  @override
  Future<HttpClientResponse> get done => _done.future;

  @override
  HttpHeaders get headers => _headers;

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    if (!_done.isCompleted) {
      _done.completeError(
        exception ?? const HttpException('Request aborted'),
        stackTrace,
      );
    }
  }

  @override
  void add(List<int> data) => _body.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _body.add(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final isLocalApi = (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '10.0.2.2') &&
        (uri.path.startsWith('/api/') || uri.path == '/health');

    FakeBackendResponse resp;
    if (isLocalApi) {
      final raw = _body.toBytes().isEmpty ? null : utf8.decode(_body.toBytes());
      resp = backend.handle(method, uri, rawBody: raw);
    } else if (uri.path == '/ws') {
      resp = FakeBackendResponse.text(503, 'WS disabled in widget tests');
    } else if (backend.simulateOfflineImages) {
      resp = FakeBackendResponse.text(404, 'Offline image 404');
    } else {
      resp = FakeBackendResponse(
        statusCode: 200,
        bytes: kTransparent1x1Png,
        contentType: 'image/png',
      );
    }

    final response = _FakeHttpClientResponse(resp);
    if (!_done.isCompleted) {
      _done.complete(response);
    }
    return response;
  }

  @override
  Future<void> flush() async {}

  @override
  void write(Object? object) => add(encoding.encode('$object'));

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => add(<int>[charCode]);

  @override
  void writeln([Object? object = '']) => write('$object\n');
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this._resp) {
    _headers.set('content-type', _resp.contentType);
    _resp.extraHeaders.forEach((k, v) => _headers.set(k, v));
    _headers.contentLength = _resp.bytes.length;
  }

  final FakeBackendResponse _resp;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  X509Certificate? get certificate => null;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  int get contentLength => _resp.bytes.length;

  @override
  List<Cookie> get cookies => const <Cookie>[];

  @override
  Future<Socket> detachSocket() =>
      Future<Socket>.error(UnsupportedError('No socket in fake response'));

  @override
  HttpHeaders get headers => _headers;

  @override
  bool get isRedirect => false;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_resp.bytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Status $statusCode';

  @override
  Future<HttpClientResponse> redirect([
    String? method,
    Uri? url,
    bool? followLoops,
  ]) =>
      Future<HttpClientResponse>.value(this);

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  int get statusCode => _resp.statusCode;
}
