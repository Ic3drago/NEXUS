import '../core/security.dart';
import 'database.dart';

/// Seeds realistic multi-tenant Amino communities, isolated profiles, [BCUIS] blogs,
/// Golden Wikis, Polls, Public Chats & an active Screening Room on first boot.
Future<void> seedDatabaseIfEmpty(
  AppDatabase db,
  SecurityService security,
) async {
  if (db.users.isNotEmpty) return;

  final now = DateTime.now().toUtc();
  String ago(Duration d) => now.subtract(d).toIso8601String();

  final leaderPasswordHash = security.hashPassword('ReAmino2026!');
  final memberPasswordHash = security.hashPassword('ReAmino2026!');

  await db.transaction(() {
    // 1. Global Users
    const uLeader = 'usr_leader_01';
    const uMember = 'usr_member_02';
    const uCurator = 'usr_curator_03';
    const uArtist = 'usr_artist_04';

    db.users[uLeader] = {
      'id': uLeader,
      'email': 'lider@reamino.app',
      'passwordHash': leaderPasswordHash,
      'globalName': 'Akira (Líder Agente)',
      'avatarColor': '#7C4DFF',
      'avatarUrl': null,
      'coinBalance': 480,
      'isDeleted': false,
      'createdAt': ago(const Duration(days: 90)),
    };

    db.users[uMember] = {
      'id': uMember,
      'email': 'usuario@reamino.app',
      'passwordHash': memberPasswordHash,
      'globalName': 'Renji Explorer',
      'avatarColor': '#00BFA5',
      'avatarUrl': null,
      'coinBalance': 250,
      'isDeleted': false,
      'createdAt': ago(const Duration(days: 45)),
    };

    db.users[uCurator] = {
      'id': uCurator,
      'email': 'sora@reamino.app',
      'passwordHash': memberPasswordHash,
      'globalName': 'Sora Chan',
      'avatarColor': '#FF4081',
      'avatarUrl': null,
      'coinBalance': 310,
      'isDeleted': false,
      'createdAt': ago(const Duration(days: 60)),
    };

    db.users[uArtist] = {
      'id': uArtist,
      'email': 'kaito@reamino.app',
      'passwordHash': memberPasswordHash,
      'globalName': 'Kaito Ink',
      'avatarColor': '#FF9100',
      'avatarUrl': null,
      'coinBalance': 195,
      'isDeleted': false,
      'createdAt': ago(const Duration(days: 30)),
    };

    // 2. Communities (Multi-Tenant)
    const cAnime = 'comm_anime_es';
    const cArt = 'comm_arte_oc';
    const cRoleplay = 'comm_rol_fantasia';

    db.communities[cAnime] = {
      'id': cAnime,
      'slug': 'anime-manga-es',
      'name': 'Anime & Manga ES',
      'tagline': 'Reseñas, teorías, wikis de personajes y proyecciones en vivo',
      'description':
          'La comunidad principal para debatir estrenos de temporada, compartir blogs con formato [BCUIS], crear fichas Wiki doradas y ver openings en la Sala de Proyección.',
      'category': 'Anime y Manga',
      'primaryColor': '#6C5CE7',
      'accentColor': '#FF6B81',
      'bannerUrl':
          'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=1200&q=80',
      'iconEmoji': '⛩️',
      'ownerUserId': uLeader,
      'createdAt': ago(const Duration(days: 80)),
    };

    db.communities[cArt] = {
      'id': cArt,
      'slug': 'arte-digital-oc',
      'name': 'Arte Digital & OCs',
      'tagline': 'Ilustración, fichas de personajes originales y comisiones',
      'description':
          'Comparte procesos paso a paso, recibe Props (Monedas) por tus obras, construye el lore de tus OCs en la Wiki y únete a retos semanales.',
      'category': 'Arte y Diseño',
      'primaryColor': '#00B894',
      'accentColor': '#FDCB6E',
      'bannerUrl':
          'https://images.unsplash.com/photo-1513364776144-60967b0f800f?auto=format&fit=crop&w=1200&q=80',
      'iconEmoji': '🎨',
      'ownerUserId': uArtist,
      'createdAt': ago(const Duration(days: 65)),
    };

    db.communities[cRoleplay] = {
      'id': cRoleplay,
      'slug': 'rol-fantasia',
      'name': 'Rol & Fantasía',
      'tagline': 'Crónicas narrativas, gremios y creación de mundos',
      'description':
          'Espacio dedicado al roleplay literario, fichas de reinos y chats temáticos de aventura en tiempo real.',
      'category': 'Roleplay',
      'primaryColor': '#E17055',
      'accentColor': '#A29BFE',
      'bannerUrl':
          'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1200&q=80',
      'iconEmoji': '🐉',
      'ownerUserId': uCurator,
      'createdAt': ago(const Duration(days: 50)),
    };

    // 3. Strictly Isolated Community Memberships (Notice different nicknames/roles per community!)
    const mAkiraAnime = 'mem_akira_anime';
    const mRenjiAnime = 'mem_renji_anime';
    const mSoraAnime = 'mem_sora_anime';
    const mKaitoAnime = 'mem_kaito_anime';

    const mKaitoArt = 'mem_kaito_art';
    const mAkiraArt = 'mem_akira_art';
    const mRenjiArt = 'mem_renji_art';

    const mSoraRol = 'mem_sora_rol';

    db.communityMembers[mAkiraAnime] = {
      'id': mAkiraAnime,
      'communityId': cAnime,
      'globalUserId': uLeader,
      'role': 'owner',
      'nickname': 'Akira • Agente',
      'bio':
          'Fundador de Anime & Manga ES. Fan de Frieren, Chainsaw Man y diseño limpio.',
      'avatarColor': '#7C4DFF',
      'avatarUrl': null,
      'rep': 14250,
      'level': 15,
      'checkinStreak': 24,
      'lastCheckinDay': null, // Ready for instant demo check-in!
      'titles': [
        {'label': 'Líder Agente', 'color': '#6C5CE7'},
        {'label': 'Curador de Lore', 'color': '#FF6B81'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 80)),
      'leftAt': null,
    };

    db.communityMembers[mRenjiAnime] = {
      'id': mRenjiAnime,
      'communityId': cAnime,
      'globalUserId': uMember,
      'role': 'member',
      'nickname': 'Renji_Senpai',
      'bio': 'Escribo reseñas sin spoilers y armo wikis de bandas sonoras.',
      'avatarColor': '#00BFA5',
      'avatarUrl': null,
      'rep': 640,
      'level': 7,
      'checkinStreak': 5,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Blogger Verificado', 'color': '#00B894'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 40)),
      'leftAt': null,
    };

    db.communityMembers[mSoraAnime] = {
      'id': mSoraAnime,
      'communityId': cAnime,
      'globalUserId': uCurator,
      'role': 'curator',
      'nickname': 'Sora ★ Staff',
      'bio': 'Curadora encargada de Destacados y Catálogo Wiki Dorado.',
      'avatarColor': '#FF4081',
      'avatarUrl': null,
      'rep': 5400,
      'level': 13,
      'checkinStreak': 18,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Curadora', 'color': '#FF4081'},
        {'label': 'Host Proyecciones', 'color': '#0984E3'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 60)),
      'leftAt': null,
    };

    db.communityMembers[mKaitoAnime] = {
      'id': mKaitoAnime,
      'communityId': cAnime,
      'globalUserId': uArtist,
      'role': 'member',
      'nickname': 'Kaito_MangaFan',
      'bio': 'Coleccionista de tomos físicos y fanart rápido.',
      'avatarColor': '#FF9100',
      'avatarUrl': null,
      'rep': 1320,
      'level': 9,
      'checkinStreak': 9,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Artista VIP', 'color': '#FDCB6E'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 28)),
      'leftAt': null,
    };

    // Arte Digital & OCs members (Notice Akira is a regular MEMBER with a completely different isolated profile here!)
    db.communityMembers[mKaitoArt] = {
      'id': mKaitoArt,
      'communityId': cArt,
      'globalUserId': uArtist,
      'role': 'owner',
      'nickname': 'Kaito Studio',
      'bio': 'Ilustrador conceptual y fundador de Arte Digital & OCs.',
      'avatarColor': '#00B894',
      'avatarUrl': null,
      'rep': 11200,
      'level': 15,
      'checkinStreak': 31,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Fundador', 'color': '#00B894'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 65)),
      'leftAt': null,
    };

    db.communityMembers[mAkiraArt] = {
      'id': mAkiraArt,
      'communityId': cArt,
      'globalUserId': uLeader,
      'role': 'member',
      'nickname': 'Aki_Sketches',
      'bio':
          'Aprendiendo colorización digital en mis ratos libres (perfil aislado de Arte).',
      'avatarColor': '#0984E3',
      'avatarUrl': null,
      'rep': 280,
      'level': 5,
      'checkinStreak': 3,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Reto Semanal', 'color': '#0984E3'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 20)),
      'leftAt': null,
    };

    db.communityMembers[mRenjiArt] = {
      'id': mRenjiArt,
      'communityId': cArt,
      'globalUserId': uMember,
      'role': 'member',
      'nickname': 'InkRenji',
      'bio': 'Diseñando mi primer OC steampunk.',
      'avatarColor': '#6C5CE7',
      'avatarUrl': null,
      'rep': 140,
      'level': 4,
      'checkinStreak': 2,
      'lastCheckinDay': null,
      'titles': [],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 14)),
      'leftAt': null,
    };

    db.communityMembers[mSoraRol] = {
      'id': mSoraRol,
      'communityId': cRoleplay,
      'globalUserId': uCurator,
      'role': 'owner',
      'nickname': 'Lady Sora de Valen',
      'bio': 'Narradora principal del Reino de Aethelgard.',
      'avatarColor': '#E17055',
      'avatarUrl': null,
      'rep': 8100,
      'level': 14,
      'checkinStreak': 12,
      'lastCheckinDay': null,
      'titles': [
        {'label': 'Game Master', 'color': '#E17055'},
      ],
      'isHidden': false,
      'isBanned': false,
      'warningsCount': 0,
      'strikesCount': 0,
      'joinedAt': ago(const Duration(days: 50)),
      'leftAt': null,
    };

    // Follows inside Anime community
    db.memberFollows[mRenjiAnime] = {mAkiraAnime, mSoraAnime};
    db.memberFollows[mAkiraAnime] = {mSoraAnime, mKaitoAnime};

    // Wall comments
    db.memberWallComments[mAkiraAnime] = [
      {
        'id': 'wall_01',
        'authorMemberId': mSoraAnime,
        'body':
            '¡Gran trabajo renovando el tema de la comunidad! Todo carga rapidísimo.',
        'createdAt': ago(const Duration(hours: 6)),
      },
    ];

    // 4. Posts (Blogs [BCUIS], Golden Wikis, Polls)
    const pBlog1 = 'post_blog_frieren';
    const pBlog2 = 'post_blog_bcuis';
    const pWiki1 = 'post_wiki_frieren';
    const pWiki2 = 'post_wiki_pending';
    const pPoll1 = 'post_poll_temporada';
    const pArt1 = 'post_art_oc_guide';

    db.posts[pBlog1] = {
      'id': pBlog1,
      'communityId': cAnime,
      'authorMemberId': mAkiraAnime,
      'postType': 'blog',
      'title': 'Por qué Frieren redefinió la fantasía moderna sin prisa',
      'bodyBcuis': '''[BC] ✦ BIENVENIDOS AL ANÁLISIS ✦
[C] Una mirada limpia a la narrativa contemplativa del anime actual

[B] 1. El viaje después del final
La mayoría de historias terminan cuando el Rey Demonio cae. Aquí, el verdadero conflicto comienza cincuenta años después, cuando el tiempo deja de ser un número y se vuelve memoria.

[IMG=https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=1000&q=80]

[BI] "Conocer a los humanos toma apenas un instante... pero recordarlos dura siglos."

[U] Lo mejor del apartado técnico:
Evan Call convierte cada silencio en emoción pura y Madhouse mantiene animación de película incluso en escenas cotidianas.
[S] Spoiler alert: no hay peleas aburridas, todo tiene propósito.

[C] ¿Cuál fue tu episodio favorito? Déjalo en los comentarios o apoya con Props ✨''',
      'coverImageUrl':
          'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=1000&q=80',
      'tags': ['Frieren', 'Análisis', 'Destacados'],
      'wikiAttributes': <String, String>{},
      'wikiStatus': 'none',
      'pollOptions': <Map<String, dynamic>>[],
      'isFeatured': true,
      'featuredAt': ago(const Duration(hours: 2)),
      'propsTotal': 85,
      'createdAt': ago(const Duration(hours: 5)),
    };

    db.posts[pBlog2] = {
      'id': pBlog2,
      'communityId': cAnime,
      'authorMemberId': mRenjiAnime,
      'postType': 'blog',
      'title': 'Guía rápida de formato [B][C][I][U][S] para tus blogs',
      'bodyBcuis': '''[BC] Domina la estética de tus blogs en Nexus

[B] Etiquetas compatibles:
[B] [B] Negrita para títulos y secciones
[C] [C] Centrado elegante para citas y encabezados
[I] [I] Cursiva para pensamientos o diálogos
[U] [U] Subrayado para datos clave
[S] [S] Tachado para humor o correcciones
[BCU] ¡También puedes combinarlas como [BC], [BI] o [BCU]!

Además puedes exportar cualquier blog o Wiki a Markdown (.md) para conservar respaldo local siempre.''',
      'coverImageUrl': null,
      'tags': ['Guía', 'Tutorial', 'BCUIS'],
      'wikiAttributes': <String, String>{},
      'wikiStatus': 'none',
      'pollOptions': <Map<String, dynamic>>[],
      'isFeatured': true,
      'featuredAt': ago(const Duration(hours: 4)),
      'propsTotal': 25,
      'createdAt': ago(const Duration(hours: 8)),
    };

    db.posts[pWiki1] = {
      'id': pWiki1,
      'communityId': cAnime,
      'authorMemberId': mSoraAnime,
      'postType': 'wiki',
      'title': 'Frieren — Maga del Grupo del Héroe',
      'bodyBcuis': '''[BC] ═══ FICHA ENCICLOPÉDICA DORADA ═══

[B] Resumen del Personaje
Maga elfa de más de mil años de edad que derrotó al Rey Demonio junto a Himmel, Heiter y Eisen. Tras la despedida de su antiguo grupo, emprende un segundo viaje hacia Aureole para comprender mejor a la humanidad.

[B] Magia Característica
• Zoltraak (Magia ofensiva ordinaria perfeccionada)
• Supresión permanente de maná (enseñanza de Flamme)
• Colección de grimorios cotidianos (como crear campos de flores)''',
      'coverImageUrl':
          'https://images.unsplash.com/photo-1534447677768-be436bb09401?auto=format&fit=crop&w=900&q=80',
      'tags': ['Wiki', 'Personaje', 'Fantasía'],
      'wikiAttributes': {
        'Raza': 'Elfa',
        'Afiliación': 'Grupo del Héroe',
        'Especialidad': 'Supresión de Maná & Zoltraak',
        'Primera Aparición': 'Capítulo 1',
        'Calificación': '★★★★★ (5/5)',
      },
      'wikiStatus': 'approved',
      'pollOptions': <Map<String, dynamic>>[],
      'isFeatured': false,
      'featuredAt': null,
      'propsTotal': 40,
      'createdAt': ago(const Duration(hours: 12)),
    };

    db.posts[pWiki2] = {
      'id': pWiki2,
      'communityId': cAnime,
      'authorMemberId': mKaitoAnime,
      'postType': 'wiki',
      'title': 'Denji — Chainsaw Man (Borrador para Catálogo)',
      'bodyBcuis': '''[BC] Ficha en revisión para el Catálogo Dorado
[B] Historia
Cazador de demonios fusionado con Pochita tras un pacto de corazón. Destaca por su combate impredecible y motivaciones humanas simples.''',
      'coverImageUrl': null,
      'tags': ['Wiki', 'Shonen', 'ChainsawMan'],
      'wikiAttributes': {
        'Alias': 'Chainsaw Man',
        'Compañero': 'Pochita',
        'División': 'Seguridad Pública Div. 4',
      },
      'wikiStatus': 'submitted',
      'pollOptions': <Map<String, dynamic>>[],
      'isFeatured': false,
      'featuredAt': null,
      'propsTotal': 10,
      'createdAt': ago(const Duration(hours: 3)),
    };

    db.posts[pPoll1] = {
      'id': pPoll1,
      'communityId': cAnime,
      'authorMemberId': mSoraAnime,
      'postType': 'poll',
      'title': '¿Qué vemos hoy en la Sala de Proyección Nocturna?',
      'bodyBcuis':
          '[C] Vota por la temática de nuestra proyección sincronizada de esta noche a las 21:00. ¡El chat de voz estará abierto!',
      'coverImageUrl': null,
      'tags': ['Encuesta', 'Proyección'],
      'wikiAttributes': <String, String>{},
      'wikiStatus': 'none',
      'pollOptions': [
        {'id': 'opt_1', 'label': 'Top 20 Openings Legendarios (4K)'},
        {'id': 'opt_2', 'label': 'Bandas Sonoras Lo-Fi para Dibujar'},
        {'id': 'opt_3', 'label': 'Tráilers de Estrenos 2026'},
      ],
      'isFeatured': true,
      'featuredAt': ago(const Duration(hours: 1)),
      'propsTotal': 15,
      'createdAt': ago(const Duration(hours: 2)),
    };

    db.posts[pArt1] = {
      'id': pArt1,
      'communityId': cArt,
      'authorMemberId': mKaitoArt,
      'postType': 'blog',
      'title': 'Paletas de color y contraste para diseñar tu primer OC',
      'bodyBcuis': '''[BC] Regla 60-30-10 en Diseño de Personajes
[B] Cómo evitar que tu OC se sienta saturado
Usa un 60% de color dominante neutro, 30% de color secundario que defina su silueta y 10% de acento brillante en ojos o accesorios.

[I] Sube tu boceto en el chat público del taller para feedback en vivo.''',
      'coverImageUrl':
          'https://images.unsplash.com/photo-1513364776144-60967b0f800f?auto=format&fit=crop&w=1000&q=80',
      'tags': ['Color', 'OC', 'Tutorial'],
      'wikiAttributes': <String, String>{},
      'wikiStatus': 'none',
      'pollOptions': <Map<String, dynamic>>[],
      'isFeatured': true,
      'featuredAt': ago(const Duration(hours: 3)),
      'propsTotal': 60,
      'createdAt': ago(const Duration(hours: 4)),
    };

    db.postLikes[pBlog1] = {mRenjiAnime, mSoraAnime, mKaitoAnime};
    db.postLikes[pWiki1] = {mAkiraAnime, mRenjiAnime};
    db.pollVotes[pPoll1] = {
      mAkiraAnime: 'opt_1',
      mKaitoAnime: 'opt_1',
      mSoraAnime: 'opt_2',
    };

    db.postComments[pBlog1] = [
      {
        'id': 'cmt_01',
        'authorMemberId': mSoraAnime,
        'body':
            'El episodio del campo de flores sigue siendo arte puro. ¡Destacado merecido!',
        'createdAt': ago(const Duration(hours: 4)),
      },
      {
        'id': 'cmt_02',
        'authorMemberId': mRenjiAnime,
        'body': 'Me encantó la parte de Evan Call, te dejo unos Props.',
        'createdAt': ago(const Duration(hours: 2)),
      },
    ];

    // 5. ACID Wallet Seed Ledger
    db.walletTransactions.addAll([
      {
        'id': 'tx_01',
        'fromUserId': null,
        'toUserId': uLeader,
        'amount': 500,
        'txType': 'welcome_bonus',
        'communityId': null,
        'referenceId': null,
        'note': 'Bono de bienvenida Nexus',
        'createdAt': ago(const Duration(days: 30)),
      },
      {
        'id': 'tx_02',
        'fromUserId': uMember,
        'toUserId': uLeader,
        'amount': 20,
        'txType': 'post_props',
        'communityId': cAnime,
        'referenceId': pBlog1,
        'note': 'Props en "Por qué Frieren redefinió la fantasía moderna"',
        'createdAt': ago(const Duration(hours: 2)),
      },
    ]);

    // 6. Real-Time Chat Threads & Active Screening Room
    const tGlobal = 'thread_global_lounge';
    const tAnimeScreening = 'thread_anime_screening';
    const tAnimeGeneral = 'thread_anime_general';
    const tArtWorkshop = 'thread_art_workshop';

    db.chatThreads[tGlobal] = {
      'id': tGlobal,
      'communityId': null, // Global chat (community_id = 0)
      'title': 'Plaza Global Nexus',
      'description': 'Chat global para encontrar comunidades y saludar.',
      'threadType': 'global',
      'hostMemberId': null,
      'screening': {
        'active': false,
        'videoTitle': null,
        'videoUrl': null,
        'isPlaying': false,
        'positionSec': 0.0,
        'updatedAt': ago(const Duration(hours: 1)),
      },
      'createdAt': ago(const Duration(days: 30)),
    };

    db.chatThreads[tAnimeScreening] = {
      'id': tAnimeScreening,
      'communityId': cAnime,
      'title': '🎬 Sala de Proyección — Openings & OST',
      'description': 'Proyección sincronizada en vivo + chat de voz activo.',
      'threadType': 'public',
      'hostMemberId': mSoraAnime,
      'screening': {
        'active': true,
        'videoTitle': 'Frieren OST • Beyond Journey\'s End (Live Session)',
        'videoUrl': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'isPlaying': true,
        'positionSec': 42.0,
        'updatedAt': now.toIso8601String(),
      },
      'createdAt': ago(const Duration(days: 15)),
    };

    db.chatThreads[tAnimeGeneral] = {
      'id': tAnimeGeneral,
      'communityId': cAnime,
      'title': '💬 Café Otaku General',
      'description':
          'Charla libre sobre capítulos semanales sin spoilers tóxicos.',
      'threadType': 'public',
      'hostMemberId': mAkiraAnime,
      'screening': {
        'active': false,
        'videoTitle': null,
        'videoUrl': null,
        'isPlaying': false,
        'positionSec': 0.0,
        'updatedAt': ago(const Duration(hours: 5)),
      },
      'createdAt': ago(const Duration(days: 40)),
    };

    db.chatThreads[tArtWorkshop] = {
      'id': tArtWorkshop,
      'communityId': cArt,
      'title': '🖌️ Taller de Crítica Constructiva',
      'description': 'Comparte tus WIPs y mejora trazos en comunidad.',
      'threadType': 'public',
      'hostMemberId': mKaitoArt,
      'screening': {
        'active': false,
        'videoTitle': null,
        'videoUrl': null,
        'isPlaying': false,
        'positionSec': 0.0,
        'updatedAt': ago(const Duration(hours: 2)),
      },
      'createdAt': ago(const Duration(days: 20)),
    };

    db.chatMessages[tGlobal] = [
      {
        'id': 'msg_g1',
        'threadId': tGlobal,
        'senderUserId': uLeader,
        'senderMemberId': null,
        'senderName': 'Akira (Líder Agente)',
        'senderAvatarColor': '#7C4DFF',
        'messageType': 'text',
        'content':
            '¡Bienvenidos a Nexus! Explora comunidades o crea la tuya propia.',
        'replyToMessageId': null,
        'createdAt': ago(const Duration(hours: 3)),
      },
    ];

    db.chatMessages[tAnimeScreening] = [
      {
        'id': 'msg_s1',
        'threadId': tAnimeScreening,
        'senderUserId': uCurator,
        'senderMemberId': mSoraAnime,
        'senderName': 'Sora ★ Staff',
        'senderAvatarColor': '#FF4081',
        'messageType': 'text',
        'content':
            '¡Proyección iniciada! El temporizador está sincronizado por WebSocket para todos.',
        'replyToMessageId': null,
        'createdAt': ago(const Duration(minutes: 18)),
      },
      {
        'id': 'msg_s2',
        'threadId': tAnimeScreening,
        'senderUserId': uArtist,
        'senderMemberId': mKaitoAnime,
        'senderName': 'Kaito_MangaFan',
        'senderAvatarColor': '#FF9100',
        'messageType': 'sticker',
        'content': '🔥✨ ¡TEMAZO!',
        'replyToMessageId': 'msg_s1',
        'createdAt': ago(const Duration(minutes: 10)),
      },
    ];

    db.chatMessages[tAnimeGeneral] = [
      {
        'id': 'msg_a1',
        'threadId': tAnimeGeneral,
        'senderUserId': uMember,
        'senderMemberId': mRenjiAnime,
        'senderName': 'Renji_Senpai',
        'senderAvatarColor': '#00BFA5',
        'messageType': 'text',
        'content':
            '¿Alguien leyó el nuevo análisis destacado? Quedó genial con el formato [BC].',
        'replyToMessageId': null,
        'createdAt': ago(const Duration(minutes: 35)),
      },
    ];

    // 7. ACM Sample Report, Mod Log & Broadcast
    db.moderationReports['rep_01'] = {
      'id': 'rep_01',
      'communityId': cAnime,
      'reporterMemberId': mRenjiAnime,
      'targetType': 'post',
      'targetId': pWiki2,
      'reason':
          'Solicitud de revisión para aprobación en el Catálogo Dorado Wiki.',
      'status': 'open',
      'createdAt': ago(const Duration(hours: 1)),
    };

    db.modLogs.add({
      'id': 'log_01',
      'communityId': cAnime,
      'actorMemberId': mSoraAnime,
      'actionType': 'feature_post',
      'targetType': 'post',
      'targetId': pBlog1,
      'reason': 'Excelente redacción y formato [BCUIS].',
      'createdAt': ago(const Duration(hours: 2)),
    });

    db.broadcasts.add({
      'id': 'bc_01',
      'communityId': cAnime,
      'senderMemberId': mAkiraAnime,
      'title': '🎬 ¡Proyección Nocturna en Vivo!',
      'message':
          'Únete ahora a la Sala de Proyección de Openings & OST y reclama tu Check-In diario.',
      'targetPostId': pPoll1,
      'createdAt': ago(const Duration(minutes: 45)),
    });

    // 8. Seeded Private Chat with Pending Invitation
    const tPrivateInvite = 'dm_seed_invite_01';
    db.chatThreads[tPrivateInvite] = {
      'id': tPrivateInvite,
      'communityId': cAnime,
      'title': 'DM • Sora ★ Staff & Akira',
      'description':
          'Coordinación de destacados y próximos eventos de la comunidad',
      'threadType': 'private',
      'hostMemberId': mSoraAnime,
      'participants': {
        mSoraAnime: 'accepted',
        mAkiraAnime: 'invited',
        mRenjiAnime: 'invited',
      },
      'screening': {
        'active': false,
        'videoTitle': null,
        'videoUrl': null,
        'isPlaying': false,
        'positionSec': 0.0,
        'updatedAt': ago(const Duration(minutes: 20)),
      },
      'createdAt': ago(const Duration(minutes: 20)),
    };
    db.chatMessages[tPrivateInvite] = [
      {
        'id': 'msg_dm_1',
        'threadId': tPrivateInvite,
        'senderUserId': uCurator,
        'senderMemberId': mSoraAnime,
        'senderName': 'Sora ★ Staff',
        'senderAvatarColor': '#FF4081',
        'messageType': 'text',
        'content':
            '¡Hola! Te invité a este chat privado para coordinar la semana temática.',
        'replyToMessageId': null,
        'createdAt': ago(const Duration(minutes: 19)),
      },
      {
        'id': 'msg_dm_2',
        'threadId': tPrivateInvite,
        'senderUserId': uCurator,
        'senderMemberId': mSoraAnime,
        'senderName': 'Sora ★ Staff',
        'senderAvatarColor': '#FF4081',
        'messageType': 'voice_note',
        'content': '🎤 Nota de voz sobre el evento',
        'durationSec': 14,
        'replyToMessageId': null,
        'createdAt': ago(const Duration(minutes: 18)),
      },
    ];
  });

  await ensureExtendedCatalogSeeded(db);
}

/// Ensures Store Cosmetics, Deals/Merch, Quizzes, Shared Folder & VIP Clubs exist even on upgrades.
Future<void> ensureExtendedCatalogSeeded(AppDatabase db) async {
  final needsStore = db.storeItems.isEmpty;
  final needsDealsAndMerch = !db.storeItems.containsKey('deal_prime_20');
  final needsQuizzes =
      db.quizzes.isEmpty && db.communities.containsKey('comm_anime_es');
  final needsFolder =
      db.sharedAlbums.isEmpty && db.communities.containsKey('comm_anime_es');
  final needsVip =
      db.vipClubs.isEmpty && db.communities.containsKey('comm_anime_es');
  final needsCbba = db.localEvents.isEmpty || db.sponsors.isEmpty;

  if (!needsStore &&
      !needsDealsAndMerch &&
      !needsQuizzes &&
      !needsFolder &&
      !needsVip &&
      !needsCbba) {
    return;
  }

  final now = DateTime.now().toUtc();
  String ago(Duration d) => now.subtract(d).toIso8601String();

  await db.transaction(() {
    if (needsStore) {
      db.storeItems['frame_neon'] = {
        'id': 'frame_neon',
        'category': 'frame',
        'name': 'Marco Neón Cyber',
        'description':
            'Borde brillante cyan + violeta eléctrico para tu avatar.',
        'priceCoins': 45,
        'previewConfig': {
          'colors': ['#00F5D4', '#7B2CBF'],
          'emoji': '⚡',
        },
      };
      db.storeItems['frame_gold'] = {
        'id': 'frame_gold',
        'category': 'frame',
        'name': 'Corona Dorada Real',
        'description': 'Aro dorado luminoso inspirado en el Catálogo Dorado.',
        'priceCoins': 80,
        'previewConfig': {
          'colors': ['#FFD700', '#FF8C00'],
          'emoji': '👑',
        },
      };
      db.storeItems['frame_sakura'] = {
        'id': 'frame_sakura',
        'category': 'frame',
        'name': 'Pétalos Sakura',
        'description': 'Resplandor rosa cerezo suave alrededor de tu perfil.',
        'priceCoins': 60,
        'previewConfig': {
          'colors': ['#FF758F', '#FFB3C6'],
          'emoji': '🌸',
        },
      };
      db.storeItems['bubble_cyber'] = {
        'id': 'bubble_cyber',
        'category': 'bubble',
        'name': 'Burbuja Cyber Terminal',
        'description': 'Burbuja oscura con borde neón cyan en todos tus chats.',
        'priceCoins': 50,
        'previewConfig': {
          'bg': '#101828',
          'border': '#00F5D4',
          'text': '#E0FBFC',
        },
      };
      db.storeItems['bubble_gold'] = {
        'id': 'bubble_gold',
        'category': 'bubble',
        'name': 'Burbuja Pergamino Dorado',
        'description':
            'Elegante burbuja ámbar con marco dorado de coleccionista.',
        'priceCoins': 70,
        'previewConfig': {
          'bg': '#3D2B00',
          'border': '#FFD700',
          'text': '#FFF8DC',
        },
      };
      db.storeItems['bubble_sakura'] = {
        'id': 'bubble_sakura',
        'category': 'bubble',
        'name': 'Burbuja Sakura Pastel',
        'description': 'Estilo japonés rosado con borde coral en tus mensajes.',
        'priceCoins': 55,
        'previewConfig': {
          'bg': '#4A152C',
          'border': '#FF758F',
          'text': '#FFE5EC',
        },
      };
      db.storeItems['stickers_anime_pro'] = {
        'id': 'stickers_anime_pro',
        'category': 'sticker_pack',
        'name': 'Pack Stickers Otaku Pro',
        'description': 'Desbloquea 6 reacciones premium para todos los chats.',
        'priceCoins': 35,
        'previewConfig': {
          'stickers': [
            '⚔️🔥 ¡BANKAI!',
            '✨🧙‍♀️ ZOLTRAAK!',
            '🏆👑 10/10 OBRA MAESTRA',
            '😭💔 DEMASIADOS FEELS',
            '🚀🌌 HYPE INFINITO',
            '🍵🌸 MODO ZEN',
          ],
        },
      };
      // Give Akira (leader) the Gold frame already owned & equipped for demo flair
      if (db.users.containsKey('usr_leader_01')) {
        db.userInventory
            .putIfAbsent('usr_leader_01', () => <String>{})
            .add('frame_gold');
        db.users['usr_leader_01']!['equippedFrameId'] = 'frame_gold';
      }
    }

    if (needsDealsAndMerch) {
      // Partner Store Rebajas / Cupones (Rewards style)
      db.storeItems['deal_prime_20'] = {
        'id': 'deal_prime_20',
        'category': 'deal',
        'name': '20% OFF en Prime Cinemas & Combo',
        'description':
            'Cupón digital válido para funciones anime, estrenos VIP y combo pop en Hupermall.',
        'priceCoins': 120,
        'previewConfig': {
          'partner': 'Prime Cinemas Cbba',
          'badge': '20% OFF',
          'cashValue': 'Ahorro aprox. Bs 18',
          'location': 'Cochabamba · Presencial y App',
          'accentColor': '#E8799B',
          'codePrefix': 'PRIME20',
          'iconKey': 'cinema',
          'imageUrl':
              'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=900&q=80',
          'validDays': 30,
        },
      };
      db.storeItems['deal_typica_2x1'] = {
        'id': 'deal_typica_2x1',
        'category': 'deal',
        'name': '2x1 Café de Especialidad Typica',
        'description':
            'Lleva 2 lattes o cold brew pagando 1 en sucursales aliadas de Cochabamba y La Paz.',
        'priceCoins': 95,
        'previewConfig': {
          'partner': 'Typica Café Tostadores',
          'badge': '2x1',
          'cashValue': 'Ahorro Bs 24',
          'location': 'Cochabamba · La Paz',
          'accentColor': '#D9A441',
          'codePrefix': 'TYPICA2X1',
          'iconKey': 'cafe',
          'imageUrl':
              'https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=900&q=80',
          'validDays': 30,
        },
      };
      db.storeItems['deal_otaku_15'] = {
        'id': 'deal_otaku_15',
        'category': 'deal',
        'name': '15% OFF en Mangas, Figuras y TCG',
        'description':
            'Descuento directo en tomos importados, figuras coleccionables y sobres TCG.',
        'priceCoins': 140,
        'previewConfig': {
          'partner': 'Akiba Store Latam',
          'badge': '15% OFF',
          'cashValue': 'Tienda física y online',
          'location': 'Bolivia · Envíos Latam',
          'accentColor': '#5B5BD6',
          'codePrefix': 'AKIBA15',
          'iconKey': 'torii',
          'imageUrl':
              'https://images.unsplash.com/photo-1613376023733-0a73315d9b06?auto=format&fit=crop&w=900&q=80',
          'validDays': 45,
        },
      };
      db.storeItems['deal_tech_10'] = {
        'id': 'deal_tech_10',
        'category': 'deal',
        'name': '10% OFF Periféricos y Audio Tech',
        'description':
            'Rebaja aplicable a teclados mecánicos, audífonos de estudio y accesorios dev.',
        'priceCoins': 180,
        'previewConfig': {
          'partner': 'ByteHub Tech Store',
          'badge': '10% OFF',
          'cashValue': 'Hasta Bs 85 de ahorro',
          'location': 'Global · Tienda Online',
          'accentColor': '#2DD4BF',
          'codePrefix': 'BYTE10',
          'iconKey': 'code',
          'imageUrl':
              'https://images.unsplash.com/photo-1587829741301-dc798b83add3?auto=format&fit=crop&w=900&q=80',
          'validDays': 45,
        },
      };

      // Official Re:Amino Merch (Canjeable con puntos o rebaja Plus)
      db.storeItems['merch_hoodie_kitsune'] = {
        'id': 'merch_hoodie_kitsune',
        'category': 'merch',
        'name': 'Hoodie Oficial Kitsune Edition',
        'description':
            'Algodón pesado 380g con bordado geométrico Kitsune en pecho y manga. Tallas S a XL.',
        'priceCoins': 650,
        'previewConfig': {
          'partner': 'Re:Amino Merch Studio',
          'badge': 'Edición Limitada',
          'cashValue': 'Valor ref. Bs 210 · Envío incluido',
          'location': 'Envío Bolivia & Latam',
          'accentColor': '#FF8FA3',
          'codePrefix': 'MERCH-KIT',
          'characterId': 'kitsune',
          'validDays': 60,
        },
      };
      db.storeItems['merch_pins_pack'] = {
        'id': 'merch_pins_pack',
        'category': 'merch',
        'name': 'Pack 4 Pines Metálicos de Personajes',
        'description':
            'Set esmaltado coleccionable: Kitsune, Samurái Cyber, Mago Estelar y Artista Neko.',
        'priceCoins': 240,
        'previewConfig': {
          'partner': 'Re:Amino Merch Studio',
          'badge': 'Coleccionable',
          'cashValue': 'Valor ref. Bs 75',
          'location': 'Retiro en eventos o envío',
          'accentColor': '#60A5FA',
          'codePrefix': 'MERCH-PIN',
          'characterId': 'samurai',
          'validDays': 60,
        },
      };
      db.storeItems['merch_deskmat_cyber'] = {
        'id': 'merch_deskmat_cyber',
        'category': 'merch',
        'name': 'Deskmat XL Samurái Cyber (80×30)',
        'description':
            'Alfombrilla panorámica impermeable con bordes cosidos para setup gamer o dev.',
        'priceCoins': 420,
        'previewConfig': {
          'partner': 'Re:Amino Merch Studio',
          'badge': 'Setup Pro',
          'cashValue': 'Valor ref. Bs 130',
          'location': 'Envío nacional e internacional',
          'accentColor': '#2DD4BF',
          'codePrefix': 'MERCH-MAT',
          'characterId': 'mecha',
          'validDays': 60,
        },
      };
      db.storeItems['merch_lanyard_vip'] = {
        'id': 'merch_lanyard_vip',
        'category': 'merch',
        'name': 'Lanyard + Credencial PVC Eventos',
        'description':
            'Cinta tejida premium + porta-credencial oficial para ferias, DevFest y convenciones.',
        'priceCoins': 160,
        'previewConfig': {
          'partner': 'Re:Amino Merch Studio',
          'badge': 'Eventos 2026',
          'cashValue': 'Valor ref. Bs 45',
          'location': 'Entrega en stands Cbba o envío',
          'accentColor': '#D9A441',
          'codePrefix': 'MERCH-LAN',
          'characterId': 'mage',
          'validDays': 60,
        },
      };
    }

    if (needsQuizzes) {
      db.quizzes['quiz_frieren_01'] = {
        'id': 'quiz_frieren_01',
        'communityId': 'comm_anime_es',
        'authorMemberId': 'mem_sora_anime',
        'title': '¿Cuánto sabes de Frieren: Beyond Journey\'s End?',
        'description':
            'Demuestra tu conocimiento mágico y entra al Top del ranking comunitario.',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1534447677768-be436bb09401?auto=format&fit=crop&w=900&q=80',
        'questions': [
          {
            'id': 'qq_1',
            'prompt':
                '¿Cómo se llama el hechizo ofensivo ordinario perfeccionado por la humanidad?',
            'options': ['Zoltraak', 'Judradjim', 'Vollzanbel', 'Reelseiden'],
            'correctIndex': 0,
            'timeLimitSec': 15,
          },
          {
            'id': 'qq_2',
            'prompt':
                '¿Quién fue la maestra humana que enseñó a Frieren a suprimir su maná?',
            'options': ['Serie', 'Flamme', 'Fern', 'Aura'],
            'correctIndex': 1,
            'timeLimitSec': 15,
          },
          {
            'id': 'qq_3',
            'prompt':
                '¿Cuál es el destino norteño donde descansan las almas al que viaja Frieren?',
            'options': ['Äußerst', 'Ende / Aureole', 'Strahl', 'Graf Granat'],
            'correctIndex': 1,
            'timeLimitSec': 15,
          },
        ],
        'createdAt': ago(const Duration(hours: 6)),
      };

      db.quizAttempts['quiz_frieren_01'] = [
        {
          'id': 'att_seed_1',
          'quizId': 'quiz_frieren_01',
          'communityId': 'comm_anime_es',
          'memberId': 'mem_akira_anime',
          'correctCount': 3,
          'totalQuestions': 3,
          'score': 392,
          'elapsedMs': 10500,
          'createdAt': ago(const Duration(hours: 3)),
        },
        {
          'id': 'att_seed_2',
          'quizId': 'quiz_frieren_01',
          'communityId': 'comm_anime_es',
          'memberId': 'mem_kaito_anime',
          'correctCount': 2,
          'totalQuestions': 3,
          'score': 258,
          'elapsedMs': 13000,
          'createdAt': ago(const Duration(hours: 2)),
        },
      ];
    }

    if (needsFolder) {
      db.sharedAlbums['alb_wallpapers'] = {
        'id': 'alb_wallpapers',
        'communityId': 'comm_anime_es',
        'creatorMemberId': 'mem_akira_anime',
        'title': 'Fondos 4K & Estética',
        'description': 'Paisajes nocturnos y capturas para tus blogs.',
        'createdAt': ago(const Duration(days: 5)),
      };
      db.sharedAlbums['alb_fanart'] = {
        'id': 'alb_fanart',
        'communityId': 'comm_anime_es',
        'creatorMemberId': 'mem_kaito_anime',
        'title': 'Fanart de la Comunidad',
        'description': 'Obras creadas por miembros de Anime & Manga ES.',
        'createdAt': ago(const Duration(days: 3)),
      };

      db.sharedMedia['smed_01'] = {
        'id': 'smed_01',
        'communityId': 'comm_anime_es',
        'albumId': 'alb_wallpapers',
        'uploaderMemberId': 'mem_akira_anime',
        'title': 'Noche Neón en Tokio',
        'imageUrl':
            'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=900&q=80',
        'createdAt': ago(const Duration(hours: 10)),
      };
      db.sharedMedia['smed_02'] = {
        'id': 'smed_02',
        'communityId': 'comm_anime_es',
        'albumId': 'alb_wallpapers',
        'uploaderMemberId': 'mem_sora_anime',
        'title': 'Cielo Estrellado Aureole',
        'imageUrl':
            'https://images.unsplash.com/photo-1534447677768-be436bb09401?auto=format&fit=crop&w=900&q=80',
        'createdAt': ago(const Duration(hours: 7)),
      };
      db.sharedMedia['smed_03'] = {
        'id': 'smed_03',
        'communityId': 'comm_anime_es',
        'albumId': 'alb_fanart',
        'uploaderMemberId': 'mem_kaito_anime',
        'title': 'Estudio de Paleta Digital',
        'imageUrl':
            'https://images.unsplash.com/photo-1513364776144-60967b0f800f?auto=format&fit=crop&w=900&q=80',
        'createdAt': ago(const Duration(hours: 4)),
      };
      db.sharedMediaLikes['smed_01'] = {'mem_sora_anime', 'mem_renji_anime'};
      db.sharedMediaLikes['smed_02'] = {'mem_akira_anime'};
    }

    if (needsVip) {
      db.vipClubs['club_akira_vip'] = {
        'id': 'club_akira_vip',
        'communityId': 'comm_anime_es',
        'hostMemberId': 'mem_akira_anime',
        'title': 'Club VIP • Estudio de Akira',
        'description':
            'Acceso a título dorado ⭐ VIP Fan, adelantos de reseñas y prioridad en Salas de Proyección.',
        'monthlyCoins': 40,
        'badgeColor': '#D4AF37',
        'createdAt': ago(const Duration(days: 10)),
      };
      if (db.communities.containsKey('comm_arte_oc')) {
        db.vipClubs['club_kaito_art'] = {
          'id': 'club_kaito_art',
          'communityId': 'comm_arte_oc',
          'hostMemberId': 'mem_kaito_art',
          'title': 'Club VIP • Taller de Kaito',
          'description':
              'Pinceles exclusivos, críticas personalizadas y título VIP Fan.',
          'monthlyCoins': 35,
          'badgeColor': '#00B894',
          'createdAt': ago(const Duration(days: 8)),
        };
      }
    }

    if (needsCbba) {
      // Official Cochabamba Sponsors & Partners
      db.sponsors['sp_llajta_cloud'] = {
        'id': 'sp_llajta_cloud',
        'name': 'Llajta Cloud & Dev',
        'tier': 'Tech Partner',
        'tagline':
            'Infraestructura, mentorías y becas para desarrolladores en Cochabamba.',
        'benefit':
            'Pase prioritario a talleres prácticos del DevFest y meetups Flutter.',
        'accentColor': '#5B5BD6',
        'iconKey': 'code',
        'websiteUrl': 'https://gdg.com.bo',
        'city': 'Cochabamba',
        'country': 'Bolivia',
      };
      db.sponsors['sp_prime_cinemas'] = {
        'id': 'sp_prime_cinemas',
        'name': 'Prime Cinemas Hupermall',
        'tier': 'Cinema Partner',
        'tagline':
            'Salas Prime, proyección láser y sonido Dolby Atmos en Av. Pando.',
        'benefit':
            'Beneficio 2x1 los miércoles presentando tu perfil activo de Nexus.',
        'accentColor': '#D97706',
        'iconKey': 'cinema',
        'websiteUrl': 'https://primecinemas.com.bo',
        'city': 'Cochabamba',
        'country': 'Bolivia',
      };
      db.sponsors['sp_martadero'] = {
        'id': 'sp_martadero',
        'name': 'Proyecto mARTadero',
        'tier': 'Cultural Partner',
        'tagline':
            'Centro de arte contemporáneo, innovación social y laboratorios creativos.',
        'benefit':
            'Espacios colaborativos abiertos para ferias y talleres de comunidades.',
        'accentColor': '#0D9488',
        'iconKey': 'palette',
        'websiteUrl': 'https://martadero.org',
        'city': 'Cochabamba',
        'country': 'Bolivia',
      };
      db.sponsors['sp_recoleta_cafe'] = {
        'id': 'sp_recoleta_cafe',
        'name': 'Recoleta Coffee Lab',
        'tier': 'Community Sponsor',
        'tagline':
            'Café de especialidad de los Yungas y coworking en La Recoleta.',
        'benefit':
            '15% de descuento en bebidas durante juntadas y sesiones de estudio.',
        'accentColor': '#DB2777',
        'iconKey': 'coffee',
        'websiteUrl': 'https://recoletalab.example',
        'city': 'Cochabamba',
        'country': 'Bolivia',
      };

      // Upcoming Cochabamba Events (Remaining 2026: Late Nov - Dec 2026) + Cinema Halls
      db.localEvents['evt_devfest_cbba_2026'] = {
        'id': 'evt_devfest_cbba_2026',
        'city': 'Cochabamba',
        'category': 'tech',
        'title': 'DevFest Cochabamba 2026',
        'subtitle':
            'IA Generativa, Flutter Multiplataforma y Arquitectura Cloud en la Llajta',
        'description':
            'El encuentro anual más grande de GDG Cochabamba. Jornada completa con charlas técnicas, workshops en vivo con Gemini y Supabase, networking con comunidades locales y sorteos de sponsors.',
        'venue': 'Campus UCATEC',
        'zone': 'Av. Guillermo Urquidi · Zona Norte',
        'startsAt': '2026-11-28T13:00:00.000Z',
        'dateDay': '28',
        'dateMonth': 'NOV',
        'timeLabel': '09:00 - 18:00',
        'priceLabel': 'Gratuito con registro',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': 'sp_llajta_cloud',
        'communityId': 'comm_anime_es',
        'isFeatured': true,
        'seedGoingBase': 142,
        'createdAt': ago(const Duration(days: 5)),
      };

      db.localEvents['evt_flutter_night_cbba'] = {
        'id': 'evt_flutter_night_cbba',
        'city': 'Cochabamba',
        'category': 'tech',
        'title': 'Flutter & Supabase Night Cbba',
        'subtitle':
            'Live coding de apps móviles en producción y arquitectura limpia',
        'description':
            'Sesión práctica de cierre de año para devs de Cochabamba: optimización a 120fps en Android, WebSockets en tiempo real y seguridad con PostgreSQL RLS.',
        'venue': 'Proyecto mARTadero',
        'zone': 'Calle 27 de Agosto · Ex-Comibol',
        'startsAt': '2026-12-04T23:00:00.000Z',
        'dateDay': '04',
        'dateMonth': 'DIC',
        'timeLabel': '19:00 - 21:30',
        'priceLabel': 'Ingreso libre',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1517245386807-bb43f82c33c4?auto=format&fit=crop&w=1000&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': 'sp_martadero',
        'communityId': null,
        'isFeatured': false,
        'seedGoingBase': 64,
        'createdAt': ago(const Duration(days: 4)),
      };

      db.localEvents['evt_feria_creativa_cbba'] = {
        'id': 'evt_feria_creativa_cbba',
        'city': 'Cochabamba',
        'category': 'evento',
        'title': 'Feria de Ilustración, Fanzines & Arte Digital',
        'subtitle':
            'Edición de fin de año con artistas independientes y comunidad OC',
        'description':
            'Más de 45 stands de ilustradores cochabambinos, venta de prints, demostraciones en vivo de dibujo digital, intercambio de sketches y zona de café de especialidad.',
        'venue': 'Proyecto mARTadero',
        'zone': 'Zona Ex-Comibol · Cbba',
        'startsAt': '2026-12-06T14:30:00.000Z',
        'dateDay': '06',
        'dateMonth': 'DIC',
        'timeLabel': '10:30 - 19:30',
        'priceLabel': 'Bs 15',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1513364776144-60967b0f800f?auto=format&fit=crop&w=1000&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': 'sp_martadero',
        'communityId': 'comm_arte_oc',
        'isFeatured': false,
        'seedGoingBase': 98,
        'createdAt': ago(const Duration(days: 3)),
      };

      db.localEvents['evt_hackathon_patino_2026'] = {
        'id': 'evt_hackathon_patino_2026',
        'city': 'Cochabamba',
        'category': 'tech',
        'title': 'Hackathon Cbba Open Innovation 2026',
        'subtitle':
            '48 horas construyendo productos digitales de alto impacto local',
        'description':
            'Equipos multidisciplinarios de ingeniería, diseño UX y producto compiten creando soluciones reales para movilidad, educación y cultura en Bolivia. Premios y mentoría directa.',
        'venue': 'Centro Simón I. Patiño',
        'zone': 'Av. Potosí · La Recoleta',
        'startsAt': '2026-12-12T13:00:00.000Z',
        'dateDay': '12',
        'dateMonth': 'DIC',
        'timeLabel': 'Sáb 09:00 - Dom 18:00',
        'priceLabel': 'Cupos con postulación',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1504384308090-c894fdcc538d?auto=format&fit=crop&w=1000&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': 'sp_llajta_cloud',
        'communityId': null,
        'isFeatured': false,
        'seedGoingBase': 85,
        'createdAt': ago(const Duration(days: 2)),
      };

      db.localEvents['evt_noche_geek_cbba'] = {
        'id': 'evt_noche_geek_cbba',
        'city': 'Cochabamba',
        'category': 'evento',
        'title': 'Encuentro Anime, Rol & Cosplay — Cierre 2026',
        'subtitle':
            'Trivia en vivo, mesas de rol narrativo y pasarela nocturna',
        'description':
            'Reunión de cierre de año para comunidades de anime, manga y roleplay de Cochabamba. Incluye torneo de quizzes en vivo, mesas de D&D y after-party en La Recoleta.',
        'venue': 'ICBA Cochabamba',
        'zone': 'Av. Ramón Rivero · La Recoleta',
        'startsAt': '2026-12-19T19:00:00.000Z',
        'dateDay': '19',
        'dateMonth': 'DIC',
        'timeLabel': '15:00 - 21:30',
        'priceLabel': 'Bs 25',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=1000&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': 'sp_recoleta_cafe',
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 116,
        'createdAt': ago(const Duration(days: 1)),
      };

      // Cinema Halls & Special Screenings in Cochabamba
      db.localEvents['evt_cine_prime_hupermall'] = {
        'id': 'evt_cine_prime_hupermall',
        'city': 'Cochabamba',
        'category': 'cine',
        'title': 'Prime Cinemas — Estreno Anime & Sci-Fi',
        'subtitle':
            'Sala Prime VIP con sonido Dolby Atmos y quedada comunitaria',
        'description':
            'Funciones especiales subtituladas en formato original en Hupermall. Elige tu horario para coordinar butacas y comentar la película con otros miembros al salir.',
        'venue': 'Prime Cinemas · Hupermall',
        'zone': 'Av. Pando y Portales',
        'startsAt': '2026-11-22T20:30:00.000Z',
        'dateDay': 'HOY',
        'dateMonth': 'CINE',
        'timeLabel': 'Salas 2, 4 y Prime VIP',
        'priceLabel': 'Bs 48',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=1100&q=80',
        'cinemaFormat': 'Dolby Atmos · 2D Sub',
        'showtimes': ['16:30', '19:15', '21:45'],
        'sponsorId': 'sp_prime_cinemas',
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 47,
        'createdAt': ago(const Duration(hours: 12)),
      };

      db.localEvents['evt_cine_center_recoleta'] = {
        'id': 'evt_cine_center_recoleta',
        'city': 'Cochabamba',
        'category': 'cine',
        'title': 'Cine Center Cbba — Maratón Temporada 2026',
        'subtitle': 'Mega Pantalla 2D / 3D y preventa de estrenos de diciembre',
        'description':
            'Cartelera nocturna en La Recoleta con combos grupales y funciones en idioma original subtitulado. Confirma tu horario para encontrarte en el lobby principal.',
        'venue': 'Cine Center Cochabamba',
        'zone': 'Av. Ramón Rivero · La Recoleta',
        'startsAt': '2026-11-23T22:30:00.000Z',
        'dateDay': 'HOY',
        'dateMonth': 'CINE',
        'timeLabel': 'Mega Sala y Salas 2D/3D',
        'priceLabel': 'Bs 40',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?auto=format&fit=crop&w=1100&q=80',
        'cinemaFormat': 'Mega Pantalla · Sub / Dob',
        'showtimes': ['15:45', '18:30', '21:10'],
        'sponsorId': 'sp_recoleta_cafe',
        'communityId': null,
        'isFeatured': false,
        'seedGoingBase': 53,
        'createdAt': ago(const Duration(hours: 10)),
      };

      db.localEvents['evt_cine_skybox_norte'] = {
        'id': 'evt_cine_skybox_norte',
        'city': 'Cochabamba',
        'country': 'Bolivia',
        'region': 'bolivia',
        'category': 'cine',
        'title': 'Cine Skybox — Ciclo Animación & Cine de Autor',
        'subtitle':
            'Proyecciones seleccionadas en Zona Norte con debate post-función',
        'description':
            'Ciclo especial de cierre de año dedicado a películas de animación japonesa clásica y cine independiente en salas boutique de la Av. América.',
        'venue': 'Cine Skybox',
        'zone': 'Av. América Oeste · Zona Norte',
        'startsAt': '2026-11-25T21:00:00.000Z',
        'dateDay': '25',
        'dateMonth': 'NOV',
        'timeLabel': 'Salas 1 y 3',
        'priceLabel': 'Bs 35',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1536440136628-849c177e76a1?auto=format&fit=crop&w=1100&q=80',
        'cinemaFormat': '2D Subtitulada · Ciclo',
        'showtimes': ['17:00', '19:40', '22:00'],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 31,
        'createdAt': ago(const Duration(hours: 8)),
      };
    }
  });
}

/// Ensures international anime/tech events, live Music Rooms (Salas de Música),
/// and rich community content across all communities exist without breaking existing DBs.
Future<void> ensureGlobalRichContentSeeded(AppDatabase db) async {
  final needsGlobalEvents = !db.localEvents.containsKey('evt_jump_festa_tokyo');
  final needsMusicRooms = !db.chatThreads.containsKey(
    'thread_anime_music_lofi',
  );
  final needsMoreCommunityContent = !db.posts.containsKey(
    'post_blog_ost_rankings',
  );
  final needsCharacterSeeds =
      db.users['usr_leader_01']?['avatarCharacter'] == null;
  final needsGeoEnrich =
      db.localEvents['evt_devfest_cbba_2026']?['latitude'] == null;

  if (!needsGlobalEvents &&
      !needsMusicRooms &&
      !needsMoreCommunityContent &&
      !needsCharacterSeeds &&
      !needsGeoEnrich) {
    return;
  }

  final now = DateTime.now().toUtc();
  String ago(Duration d) => now.subtract(d).toIso8601String();

  await db.transaction(() {
    if (needsCharacterSeeds) {
      final charMap = {
        'usr_leader_01': 'samurai',
        'usr_member_02': 'kitsune',
        'usr_curator_03': 'mage',
        'usr_artist_04': 'neko',
      };
      charMap.forEach((uid, charId) {
        final u = db.users[uid];
        if (u != null) {
          u['avatarCharacter'] ??= charId;
          u['onboardingCompleted'] ??= true;
          u['city'] ??= 'Cochabamba';
          u['country'] ??= 'Bolivia';
          u['region'] ??= 'bolivia';
          u['interests'] ??= [
            'Anime & Manga',
            'Tecnología & Dev',
            'Cine & Estrenos',
          ];
        }
      });
    }
    // Normalize existing Cochabamba & Global events with OSM coordinates, real addresses & hosts
    const geoMap = <String, Map<String, dynamic>>{
      'evt_devfest_cbba_2026': {
        'latitude': -17.3741,
        'longitude': -66.1618,
        'address': 'Av. Guillermo Urquidi esq. Melchor Pérez, Cochabamba',
        'hostName': 'GDG Cochabamba',
      },
      'evt_flutter_night_cbba': {
        'latitude': -17.3982,
        'longitude': -66.1636,
        'address': 'Calle 27 de Agosto y Ollantay, Zona Ex-Comibol, Cochabamba',
        'hostName': 'Flutter Bolivia',
      },
      'evt_feria_creativa_cbba': {
        'latitude': -17.3982,
        'longitude': -66.1636,
        'address': 'Proyecto mARTadero, Calle 27 de Agosto, Cochabamba',
        'hostName': 'Colectivo Ilustra Cbba',
      },
      'evt_hackathon_patino_2026': {
        'latitude': -17.3752,
        'longitude': -66.1536,
        'address': 'Av. Potosí Nº 1450, La Recoleta, Cochabamba',
        'hostName': 'Open Innovation BO',
      },
      'evt_noche_geek_cbba': {
        'latitude': -17.3863,
        'longitude': -66.1566,
        'address': 'Av. Ramón Rivero Nº 860, La Recoleta, Cochabamba',
        'hostName': 'Comunidad Anime & Rol Cbba',
      },
      'evt_cine_prime_hupermall': {
        'latitude': -17.3726,
        'longitude': -66.1525,
        'address': 'Hupermall, Av. Pando Nº 1185 y Portales, Cochabamba',
        'hostName': 'Prime Cinemas Bolivia',
      },
      'evt_cine_center_recoleta': {
        'latitude': -17.3867,
        'longitude': -66.1613,
        'address': 'Av. Ramón Rivero, La Recoleta, Cochabamba',
        'hostName': 'Cine Center Cochabamba',
      },
      'evt_cine_skybox_norte': {
        'latitude': -17.3712,
        'longitude': -66.1652,
        'address': 'Av. América Oeste Nº 740, Zona Norte, Cochabamba',
        'hostName': 'Cine Club Skybox',
      },
      'evt_jump_festa_tokyo': {
        'latitude': 35.6483,
        'longitude': 140.0346,
        'address': '2-1 Nakase, Mihama-ku, Chiba, Tokio, Japón',
        'hostName': 'Shueisha · Shonen Jump',
      },
      'evt_manga_barcelona_es': {
        'latitude': 41.3545,
        'longitude': 2.1286,
        'address': 'Av. Joan Carles I, 64, L\'Hospitalet, Barcelona, España',
        'hostName': 'FICOMIC Barcelona',
      },
      'evt_comiccon_bsas': {
        'latitude': -34.5681,
        'longitude': -58.3958,
        'address': 'Av. Costanera Rafael Obligado 1221, Buenos Aires, Argentina',
        'hostName': 'Argentina Comic-Con',
      },
      'evt_animefest_cdmx': {
        'latitude': 19.3948,
        'longitude': -99.1745,
        'address': 'Montecito 38, Col. Nápoles, Ciudad de México',
        'hostName': 'Anisong Sinfónico MX',
      },
      'evt_animejapan_2027': {
        'latitude': 35.6298,
        'longitude': 139.7942,
        'address': '3-11-1 Ariake, Koto-ku, Tokio, Japón',
        'hostName': 'AnimeJapan Executive',
      },
    };
    for (final ev in db.localEvents.values) {
      ev['country'] ??= 'Bolivia';
      ev['region'] ??= 'bolivia';
      final g = geoMap[ev['id']];
      if (g != null) {
        ev['latitude'] = g['latitude'];
        ev['longitude'] = g['longitude'];
        ev['address'] = g['address'];
        ev['hostName'] = g['hostName'];
      }
    }

    if (needsGlobalEvents) {
      db.localEvents['evt_jump_festa_tokyo'] = {
        'id': 'evt_jump_festa_tokyo',
        'city': 'Tokio',
        'country': 'Japón',
        'region': 'global',
        'category': 'anime',
        'title': 'Jump Festa 2027 — Makuhari Messe',
        'subtitle':
            'Super Stage oficial de Shonen Jump con anuncios mundiales en vivo',
        'description':
            'El evento anual insignia de Shueisha en Japón: estrenos de tráilers de One Piece, Chainsaw Man, Jujutsu Kaisen, Dandadan y paneles con seiyuus transmitidos con subtítulos globales.',
        'venue': 'Makuhari Messe',
        'zone': 'Chiba, Tokio · Streaming Global',
        'startsAt': '2026-12-19T00:00:00.000Z',
        'dateDay': '19',
        'dateMonth': 'DIC',
        'timeLabel': '09:00 JST · Stream 20:00 BO',
        'priceLabel': 'Stream Gratuito / Entrada JP',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1542051841857-5f90071e7989?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 620,
        'createdAt': ago(const Duration(days: 2)),
      };

      db.localEvents['evt_manga_barcelona_es'] = {
        'id': 'evt_manga_barcelona_es',
        'city': 'Barcelona',
        'country': 'España',
        'region': 'global',
        'category': 'anime',
        'title': '32 Manga Barcelona — Edición Internacional',
        'subtitle':
            'Invitados mangakas de Japón, conciertos J-Pop y premios de cosplay',
        'description':
            'Uno de los salones de manga más grandes de Europa en Fira Barcelona Gran Via. Conciertos en vivo, exhibiciones de originales, proyecciones y cobertura comunitaria en español.',
        'venue': 'Fira Barcelona Gran Via',
        'zone': 'Barcelona, España',
        'startsAt': '2026-12-05T09:00:00.000Z',
        'dateDay': '05',
        'dateMonth': 'DIC',
        'timeLabel': '05 - 08 Dic · 10:00 CET',
        'priceLabel': 'EUR 17 / Cobertura Online',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 415,
        'createdAt': ago(const Duration(days: 2)),
      };

      db.localEvents['evt_comiccon_bsas'] = {
        'id': 'evt_comiccon_bsas',
        'city': 'Buenos Aires',
        'country': 'Argentina',
        'region': 'latam',
        'category': 'anime',
        'title': 'Argentina Comic-Con & Anime Stage',
        'subtitle':
            'Actores de doblaje latino, artistas de cómic y arena gaming',
        'description':
            'Edición de verano en Centro Costa Salguero reuniendo a toda la región sudamericana: paneles de doblaje, concursos de cosplay, artist alley y torneos competitivos.',
        'venue': 'Centro Costa Salguero',
        'zone': 'Buenos Aires, Argentina',
        'startsAt': '2026-12-06T15:00:00.000Z',
        'dateDay': '06',
        'dateMonth': 'DIC',
        'timeLabel': '12:00 - 20:00 ART',
        'priceLabel': 'Entradas Online',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1511512578047-dfb367046420?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 330,
        'createdAt': ago(const Duration(days: 1)),
      };

      db.localEvents['evt_animefest_cdmx'] = {
        'id': 'evt_animefest_cdmx',
        'city': 'Ciudad de México',
        'country': 'México',
        'region': 'latam',
        'category': 'anime',
        'title': 'Anime & Anisong Fest CDMX 2026',
        'subtitle':
            'Orquesta sinfónica de openings anime, ilustradores y doblaje',
        'description':
            'Gran festival en el WTC de la Ciudad de México con concierto sinfónico de bandas sonoras (Studio Ghibli, Attack on Titan, Frieren) y pabellón de ilustración digital.',
        'venue': 'World Trade Center CDMX',
        'zone': 'Ciudad de México, México',
        'startsAt': '2026-12-13T17:00:00.000Z',
        'dateDay': '13',
        'dateMonth': 'DIC',
        'timeLabel': '11:00 - 21:00 CST',
        'priceLabel': 'MXN 350',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1470229722913-7c0e2dbbafd3?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 289,
        'createdAt': ago(const Duration(days: 1)),
      };

      db.localEvents['evt_animejapan_2027'] = {
        'id': 'evt_animejapan_2027',
        'city': 'Tokio',
        'country': 'Japón',
        'region': 'global',
        'category': 'anime',
        'title': 'AnimeJapan 2027 — Preventa y Lineup Global',
        'subtitle':
            'La mayor convención de estudios de animación japonesa del mundo',
        'description':
            'MAPPA, Madhouse, Wit Studio, Ufotable y CloverWorks revelan la cartelera de primavera y verano 2027 desde Tokyo Big Sight. Marca asistencia para recibir alertas del lineup.',
        'venue': 'Tokyo Big Sight',
        'zone': 'Odaiba, Tokio · Japón',
        'startsAt': '2027-03-27T00:00:00.000Z',
        'dateDay': '27',
        'dateMonth': 'MAR',
        'timeLabel': '27 - 28 Mar 2027',
        'priceLabel': 'Preventa Global',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=1200&q=80',
        'cinemaFormat': null,
        'showtimes': <String>[],
        'sponsorId': null,
        'communityId': 'comm_anime_es',
        'isFeatured': false,
        'seedGoingBase': 840,
        'createdAt': ago(const Duration(hours: 12)),
      };
    }

    // Apply geoMap also to freshly created global events
    for (final ev in db.localEvents.values) {
      final g = geoMap[ev['id']];
      if (g != null) {
        ev['latitude'] ??= g['latitude'];
        ev['longitude'] ??= g['longitude'];
        ev['address'] ??= g['address'];
        ev['hostName'] ??= g['hostName'];
      }
    }

    if (needsMusicRooms && db.communities.containsKey('comm_anime_es')) {
      db.chatThreads['thread_anime_music_lofi'] = {
        'id': 'thread_anime_music_lofi',
        'communityId': 'comm_anime_es',
        'title': 'Sala de Música · Lo-Fi Anime & OST 24/7',
        'description':
            'Escucha bandas sonoras sincronizadas mientras lees blogs o estudias.',
        'threadType': 'public',
        'roomMode': 'music',
        'hostMemberId': 'mem_sora_anime',
        'playlist': [
          {
            'title': 'Evan Call — Journey\'s End (Frieren OST)',
            'artist': 'Orchestral Fantasy',
            'duration': '04:18',
            'url': 'https://music.reamino.app/ost/frieren-journeys-end',
          },
          {
            'title': 'Nujabes — Aruarian Dance (Lo-Fi Edit)',
            'artist': 'Samurai Champloo',
            'duration': '04:10',
            'url': 'https://music.reamino.app/ost/aruarian-dance',
          },
          {
            'title': 'RADWIMPS — Sparkle (Piano Nocturne)',
            'artist': 'Your Name OST',
            'duration': '05:02',
            'url': 'https://music.reamino.app/ost/sparkle-piano',
          },
          {
            'title': 'Hiroyuki Sawano — Call Your Name (Acoustic)',
            'artist': 'Attack on Titan OST',
            'duration': '04:28',
            'url': 'https://music.reamino.app/ost/call-your-name',
          },
        ],
        'screening': {
          'active': true,
          'videoTitle': 'Evan Call — Journey\'s End (Frieren OST)',
          'videoUrl': 'https://music.reamino.app/ost/frieren-journeys-end',
          'isPlaying': true,
          'positionSec': 68.0,
          'updatedAt': now.toIso8601String(),
        },
        'createdAt': ago(const Duration(days: 6)),
      };
      db.chatMessages['thread_anime_music_lofi'] = [
        {
          'id': 'msg_mus_1',
          'threadId': 'thread_anime_music_lofi',
          'senderUserId': 'usr_curator_03',
          'senderMemberId': 'mem_sora_anime',
          'senderName': 'Sora Staff',
          'senderAvatarColor': '#FF4081',
          'messageType': 'text',
          'content':
              'Bienvenidos a la Sala de Música. Pueden cambiar de pista en la cola sincronizada o subir a los asientos de voz.',
          'replyToMessageId': null,
          'createdAt': ago(const Duration(minutes: 25)),
        },
      ];

      if (db.communities.containsKey('comm_arte_oc')) {
        db.chatThreads['thread_art_music_synth'] = {
          'id': 'thread_art_music_synth',
          'communityId': 'comm_arte_oc',
          'title': 'Sala de Música · Synthwave & Beats para Dibujar',
          'description':
              'Sesión musical continua para jornadas de ilustración y bocetos.',
          'threadType': 'public',
          'roomMode': 'music',
          'hostMemberId': 'mem_kaito_art',
          'playlist': [
            {
              'title': 'Midnight Canvas — Chillhop Studio',
              'artist': 'Beats to Illustrate',
              'duration': '03:45',
              'url': 'https://music.reamino.app/art/midnight-canvas',
            },
            {
              'title': 'Neon Ink — Retro Synthwave',
              'artist': 'Studio Kaito Mix',
              'duration': '04:12',
              'url': 'https://music.reamino.app/art/neon-ink',
            },
            {
              'title': 'Rain Over Recoleta — Ambient Guitar',
              'artist': 'Lo-Fi Andes',
              'duration': '03:58',
              'url': 'https://music.reamino.app/art/rain-recoleta',
            },
          ],
          'screening': {
            'active': true,
            'videoTitle': 'Midnight Canvas — Chillhop Studio',
            'videoUrl': 'https://music.reamino.app/art/midnight-canvas',
            'isPlaying': true,
            'positionSec': 32.0,
            'updatedAt': now.toIso8601String(),
          },
          'createdAt': ago(const Duration(days: 4)),
        };
        db.chatMessages['thread_art_music_synth'] = [
          {
            'id': 'msg_art_m1',
            'threadId': 'thread_art_music_synth',
            'senderUserId': 'usr_artist_04',
            'senderMemberId': 'mem_kaito_art',
            'senderName': 'Kaito Studio',
            'senderAvatarColor': '#00B894',
            'messageType': 'text',
            'content':
                'Prendimos la sala de música para la maratón de dibujo de hoy. Compartan sus avances.',
            'replyToMessageId': null,
            'createdAt': ago(const Duration(minutes: 40)),
          },
        ];
      }

      if (db.communities.containsKey('comm_rol_fantasia')) {
        db.chatThreads['thread_rol_music_tavern'] = {
          'id': 'thread_rol_music_tavern',
          'communityId': 'comm_rol_fantasia',
          'title': 'Sala de Música · Taberna Medieval & Orquesta Épica',
          'description':
              'Banda sonora ambiental sincronizada para partidas de rol narrativo.',
          'threadType': 'public',
          'roomMode': 'music',
          'hostMemberId': 'mem_sora_rol',
          'playlist': [
            {
              'title': 'Hearth of Aethelgard — Lute & Fireplace',
              'artist': 'Medieval Tavern Ambience',
              'duration': '05:15',
              'url': 'https://music.reamino.app/rol/hearth-aethelgard',
            },
            {
              'title': 'Citadel of Storms — Symphonic Battle',
              'artist': 'Epic RPG Score',
              'duration': '04:40',
              'url': 'https://music.reamino.app/rol/citadel-storms',
            },
          ],
          'screening': {
            'active': true,
            'videoTitle': 'Hearth of Aethelgard — Lute & Fireplace',
            'videoUrl': 'https://music.reamino.app/rol/hearth-aethelgard',
            'isPlaying': true,
            'positionSec': 18.0,
            'updatedAt': now.toIso8601String(),
          },
          'createdAt': ago(const Duration(days: 3)),
        };
        db.chatMessages['thread_rol_music_tavern'] = [];
      }
    }

    if (needsMoreCommunityContent &&
        db.communities.containsKey('comm_anime_es')) {
      db.posts['post_blog_ost_rankings'] = {
        'id': 'post_blog_ost_rankings',
        'communityId': 'comm_anime_es',
        'authorMemberId': 'mem_kaito_anime',
        'postType': 'blog',
        'title':
            'Top 5 Bandas Sonoras de Anime para Escuchar en Sala de Música',
        'bodyBcuis': '''[BC] SELECCIÓN SONORA DE LA COMUNIDAD

[B] 1. Frieren — Evan Call
Orquestación celta y silencios medidos al milímetro. Ideal para escribir blogs o leer de noche.

[B] 2. Samurai Champloo — Nujabes
El nacimiento del lo-fi moderno mezclado con animación fluida de Shinichiro Watanabe.

[B] 3. Made in Abyss — Kevin Penkin
Atmósfera hipnótica que transforma cada paisaje en una experiencia sensorial.

[C] Únete a nuestra Sala de Música en vivo para escuchar la playlist completa.''',
        'coverImageUrl':
            'https://images.unsplash.com/photo-1511379938547-c1f69419868d?auto=format&fit=crop&w=1100&q=80',
        'tags': ['OST', 'Música', 'Recomendados'],
        'wikiAttributes': <String, String>{},
        'wikiStatus': 'none',
        'pollOptions': <Map<String, dynamic>>[],
        'isFeatured': true,
        'featuredAt': ago(const Duration(hours: 1)),
        'propsTotal': 45,
        'createdAt': ago(const Duration(hours: 1)),
      };

      if (db.communities.containsKey('comm_arte_oc')) {
        db.posts['post_wiki_oc_lyra'] = {
          'id': 'post_wiki_oc_lyra',
          'communityId': 'comm_arte_oc',
          'authorMemberId': 'mem_kaito_art',
          'postType': 'wiki',
          'title': 'Lyra Vance — Personaje Original (Steampunk)',
          'bodyBcuis': '''[BC] FICHA OFICIAL DE PERSONAJE ORIGINAL

[B] Concepto Visual
Cartógrafa de dirigibles con paleta azul cobalto, latón envejecido y gafas ópticas modulares.

[B] Notas de Ilustración
El contraste principal se concentra en el brillo cálido de la brújula contra sombras frías nocturnas.''',
          'coverImageUrl':
              'https://images.unsplash.com/photo-1513364776144-60967b0f800f?auto=format&fit=crop&w=1000&q=80',
          'tags': ['OC', 'Wiki', 'ConceptArt'],
          'wikiAttributes': {
            'Rol': 'Cartógrafa Aérea',
            'Paleta': 'Cobalto / Latón / Crema',
            'Software': 'Clip Studio Paint',
            'Estado': 'Aprobado en Catálogo',
          },
          'wikiStatus': 'approved',
          'pollOptions': <Map<String, dynamic>>[],
          'isFeatured': true,
          'featuredAt': ago(const Duration(hours: 2)),
          'propsTotal': 30,
          'createdAt': ago(const Duration(hours: 2)),
        };

        db.posts['post_poll_arte_reto'] = {
          'id': 'post_poll_arte_reto',
          'communityId': 'comm_arte_oc',
          'authorMemberId': 'mem_akira_art',
          'postType': 'poll',
          'title': 'Reto de Ilustración de Diciembre: ¿Qué temática elegimos?',
          'bodyBcuis':
              '[C] El tema ganador tendrá galería dedicada en la Carpeta Compartida y premios en Monedas.',
          'coverImageUrl': null,
          'tags': ['Reto', 'Encuesta'],
          'wikiAttributes': <String, String>{},
          'wikiStatus': 'none',
          'pollOptions': [
            {'id': 'opt_1', 'label': 'Cyberpunk Andino / Neo-Cochabamba'},
            {'id': 'opt_2', 'label': 'Rediseño de tu primer OC'},
            {'id': 'opt_3', 'label': 'Escenas nocturnas con luz neón'},
          ],
          'isFeatured': false,
          'featuredAt': null,
          'propsTotal': 15,
          'createdAt': ago(const Duration(hours: 3)),
        };
      }

      if (db.communities.containsKey('comm_rol_fantasia')) {
        db.posts['post_rol_reino_intro'] = {
          'id': 'post_rol_reino_intro',
          'communityId': 'comm_rol_fantasia',
          'authorMemberId': 'mem_sora_rol',
          'postType': 'blog',
          'title':
              'Crónicas de Aethelgard: Guía de Inicio para Nuevos Aventureros',
          'bodyBcuis': '''[BC] BIENVENIDO AL REINO DE AETHELGARD

[B] Cómo crear tu ficha
Publica una Entrada Wiki con los atributos de tu personaje (Clase, Facción, Habilidad Principal) y preséntate en la Taberna.

[B] Sesiones con Música en Vivo
Activa nuestra Sala de Música Medieval mientras roleas en los chats públicos para inmersión total.''',
          'coverImageUrl':
              'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1100&q=80',
          'tags': ['Roleplay', 'Lore', 'Guía'],
          'wikiAttributes': <String, String>{},
          'wikiStatus': 'none',
          'pollOptions': <Map<String, dynamic>>[],
          'isFeatured': true,
          'featuredAt': ago(const Duration(hours: 2)),
          'propsTotal': 35,
          'createdAt': ago(const Duration(hours: 2)),
        };
      }
    }
  });
}
