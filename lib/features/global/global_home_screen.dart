import 'package:material_ui/material_ui.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/coach_mark_overlay.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../billing/premium_checkout_screen.dart';
import '../chat/whatsapp_chats_hub_screen.dart';
import '../community/community_shell_screen.dart';
import '../community/create_tribe_screen.dart';
import '../events/cbba_hub_screen.dart';
import '../events/create_event_screen.dart';
import '../events/my_events_tickets_screen.dart';
import '../library/yup_library_screen.dart';
import '../live/community_cinema_screen.dart';
import '../live/music_room_screen.dart';
import '../live/voice_room_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../settings/app_studio_screen.dart';
import '../settings/settings_notifications_screen.dart';
import '../store/store_screen.dart';

/// Main Global Shell — Calm, distraction-free Stitch architecture with
/// Skippable Coach Marks Tour + Pro App Molding ("Moldea tu App").
class GlobalHomeScreen extends StatefulWidget {
  const GlobalHomeScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<GlobalHomeScreen> createState() => _GlobalHomeScreenState();
}

class _GlobalHomeScreenState extends State<GlobalHomeScreen> {
  late int _tabIndex;
  final _tribeSearchCtrl = TextEditingController();
  String _tribesSegment = 'chats'; // 'chats' (WhatsApp style) | 'tribes'

  // Coach Mark spotlight target keys
  final _exploreNavKey = GlobalKey();
  final _ticketsNavKey = GlobalKey();
  final _createNavKey = GlobalKey();
  final _studioActionKey = GlobalKey();

  bool _coachVisible = false;
  List<LocalEvent> _events = [];
  bool _loadingEvents = true;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.appState.customization.startupTab;
    _loadEvents();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.appState.coachMarksSeen) {
        setState(() => _coachVisible = true);
      }
    });
  }

  @override
  void dispose() {
    _tribeSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    try {
      if (SupabaseService.instance.isReady) {
        final cloud = await SupabaseService.instance.fetchEvents();
        if (mounted) {
          setState(() {
            _events = cloud;
            _loadingEvents = false;
          });
        }
        return;
      }
      final res = await widget.appState.api.get('/api/v1/events');
      final all = ((res['events'] as List?) ?? const [])
          .map((e) => LocalEvent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted) {
        setState(() {
          _events = all;
          _loadingEvents = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingEvents = false);
    }
  }

  Future<LocalEvent?> _toggleRsvp(LocalEvent ev, {String? showtime}) async {
    try {
      if (SupabaseService.instance.isReady) {
        final updated = await SupabaseService.instance.toggleEventRsvp(
          ev,
          showtime: showtime,
        );
        if (!mounted) return updated;
        setState(() {
          _events =
              _events.map((e) => e.id == updated.id ? updated : e).toList();
        });
        return updated;
      }
      final res = await widget.appState.api.post(
        '/api/v1/events/${ev.id}/rsvp',
        body: {'showtime': ?showtime},
      );
      final updated = LocalEvent.fromJson(
        Map<String, dynamic>.from(res['event'] as Map),
      );
      if (!mounted) return updated;
      setState(() {
        _events = _events.map((e) => e.id == updated.id ? updated : e).toList();
      });
      return updated;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
      return null;
    }
  }

  Future<void> _openCommunity(Community community) async {
    try {
      var target = community;
      if (!target.isJoined) {
        target = await widget.appState.joinCommunity(community.id);
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CommunityShellScreen(
            appState: widget.appState,
            initialCommunity: target,
          ),
        ),
      );
      if (mounted) await widget.appState.loadCommunities();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openAppStudio() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AppStudioScreen(appState: widget.appState),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsNotificationsScreen(appState: widget.appState),
      ),
    );
    if (mounted && !widget.appState.coachMarksSeen) {
      setState(() => _coachVisible = true);
    }
  }

  void _openCreateLauncher() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '¿Qué quieres hacer?',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 14),
              _LaunchTile(
                icon: Icons.event_available_rounded,
                accent: StitchColors.accent(context),
                title: 'Crear Evento',
                subtitle: 'Publica un encuentro con mapa y QR',
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => CreateEventScreen(appState: widget.appState),
                    ),
                  );
                  if (ok == true) _loadEvents();
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.chat_rounded,
                accent: StitchColors.emerald,
                title: 'Chats de Comunidades',
                subtitle: 'Tus grupos, avisos y mensajería en tiempo real',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          WhatsAppChatsHubScreen(appState: widget.appState),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.groups_rounded,
                accent: StitchColors.indigo,
                title: 'Crear Tribu',
                subtitle: 'Funda una comunidad privada o abierta',
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => CreateTribeScreen(appState: widget.appState),
                    ),
                  );
                  if (ok == true) widget.appState.loadCommunities();
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.graphic_eq_rounded,
                accent: StitchColors.emerald,
                title: 'Sala de Voz en Vivo',
                subtitle: 'Audio stage y soundboard comunitario',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VoiceRoomScreen(appState: widget.appState),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.auto_stories_rounded,
                accent: StitchColors.amber,
                title: 'Biblioteca y Lector',
                subtitle: 'Importa archivos locales, cómics y enlaces',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const YupLibraryScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.music_note_rounded,
                accent: const Color(0xFF1DB954),
                title: 'Música NEXUS',
                subtitle: 'Reproductor local, streaming, cola y letras',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MusicRoomScreen(appState: widget.appState),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _LaunchTile(
                icon: Icons.theaters_rounded,
                accent: StitchColors.gold,
                title: 'Sala de Cine',
                subtitle: 'Watch party sincronizado y cartelera',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CommunityCinemaScreen(appState: widget.appState),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _finishOrSkipCoach() {
    setState(() => _coachVisible = false);
    widget.appState.completeCoachMarks();
  }

  String get _appBarTitle => switch (_tabIndex) {
        0 => 'Explorar',
        1 => 'Mis Tickets',
        2 => _tribesSegment == 'chats' ? 'Chats' : 'Comunidades',
        _ => 'Perfil',
      };

  @override
  Widget build(BuildContext context) {
    final user = widget.appState.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final custom = widget.appState.customization;

    return Stack(
      children: [
        Scaffold(
          extendBody: true,
          appBar: AppBar(
            title: Row(
              children: [
                const StitchSparkMark(size: 25),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    _appBarTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            // Calm AppBar: Chats, Biblioteca, Moldea tu App, Ajustes
            actions: [
              IconButton(
                tooltip: 'Chats de Comunidades',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        WhatsAppChatsHubScreen(appState: widget.appState),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Biblioteca Gratis (Manga y Libros)',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const YupLibraryScreen()),
                ),
                icon: const Icon(Icons.auto_stories_outlined, size: 21),
              ),
              IconButton(
                key: _studioActionKey,
                tooltip: 'Moldea tu App',
                onPressed: _openAppStudio,
                icon: const Icon(Icons.palette_outlined, size: 21),
              ),
              IconButton(
                tooltip: 'Ajustes',
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_outlined, size: 21),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              CbbaHubScreen(
                appState: widget.appState,
                onOpenCommunityTab: () => setState(() => _tabIndex = 2),
              ),
              MyEventsTicketsScreen(
                appState: widget.appState,
                events: _events,
                onRefresh: _loadEvents,
                onToggleRsvp: _toggleRsvp,
              ),
              _buildTribesTab(context),
              _buildProfileTab(context, user),
            ],
          ),
          bottomNavigationBar: StitchBottomNavBar(
            currentIndex: _tabIndex,
            exploreKey: _exploreNavKey,
            ticketsKey: _ticketsNavKey,
            createKey: _createNavKey,
            enableGlow: custom.enableGlow,
            onSelectTab: (i) {
              setState(() => _tabIndex = i);
              if (i == 1 && _loadingEvents) _loadEvents();
            },
            onTapCreate: _openCreateLauncher,
          ),
        ),

        // Interactive Skippable Coach Marks Tour
        if (_coachVisible)
          CoachMarkOverlay(
            steps: [
              CoachMarkStep(
                targetKey: _exploreNavKey,
                title: 'Descubre eventos sin ruido',
                description:
                    'Explora encuentros cerca de ti o globales. Toca cualquier tarjeta para ver el mapa y confirmar asistencia.',
                borderRadius: 14,
              ),
              CoachMarkStep(
                targetKey: _ticketsNavKey,
                title: 'Tus tickets QR siempre listos',
                description:
                    'Encuentra tus pases digitales, horarios confirmados y los eventos que organizas en un solo lugar.',
                borderRadius: 14,
              ),
              CoachMarkStep(
                targetKey: _createNavKey,
                title: 'Crea o únete en vivo',
                description:
                    'Desde el botón central puedes publicar un evento, fundar una tribu o entrar a Salas de Voz y Cine.',
                borderRadius: 999,
              ),
              CoachMarkStep(
                targetKey: _studioActionKey,
                title: 'Moldea la app a tu estilo',
                description:
                    'Cambia colores, redondez, espaciado, pantalla inicial y activa el Modo Enfoque con tu suscripción Pro.',
                borderRadius: 999,
              ),
            ],
            onFinish: _finishOrSkipCoach,
            onSkip: _finishOrSkipCoach,
          ),
      ],
    );
  }

  /// Calm, uncluttered Tribus tab with WhatsApp-style Chats + Comunidades switch
  Widget _buildTribesTab(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final custom = widget.appState.customization;
    final accent = StitchColors.accent(context);
    final query = _tribeSearchCtrl.text.trim().toLowerCase();
    final allTribes = <String, Community>{
      for (final c in widget.appState.myCommunities) c.id: c,
      for (final c in widget.appState.exploreCommunities) c.id: c,
    }.values.toList();
    final communities = allTribes.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.category.toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 'chats',
                  icon: Icon(Icons.chat_rounded, size: 16),
                  label: Text('Chats'),
                ),
                ButtonSegment(
                  value: 'tribes',
                  icon: Icon(Icons.groups_outlined, size: 16),
                  label: Text('Comunidades'),
                ),
              ],
              selected: {_tribesSegment},
              onSelectionChanged: (s) =>
                  setState(() => _tribesSegment = s.first),
            ),
          ),
        ),
        Expanded(
          child: _tribesSegment == 'chats'
              ? WhatsAppChatsHubScreen(
                  appState: widget.appState,
                  embedded: true,
                )
              : RefreshIndicator(
                  onRefresh: () => widget.appState.loadCommunities(),
                  color: accent,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 104),
                    children: [
          TextField(
            controller: _tribeSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Buscar comunidades...',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
          SizedBox(height: custom.verticalGap),

          // Compact Live Rooms Strip (Voz | Cine | Música Spotify)
          if (!custom.focusMode && custom.showLiveStrip) ...[
            Row(
              children: [
                Expanded(
                  child: PressScale(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VoiceRoomScreen(appState: widget.appState),
                      ),
                    ),
                    child: StitchCard(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Column(
                        children: [
                          Icon(Icons.graphic_eq_rounded, color: accent, size: 22),
                          const SizedBox(height: 6),
                          const Text('Voz',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          const Text('En vivo',
                              style: TextStyle(fontSize: 10.5, color: StitchColors.emerald)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PressScale(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CommunityCinemaScreen(appState: widget.appState),
                      ),
                    ),
                    child: const StitchCard(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Column(
                        children: [
                          Icon(Icons.theaters_rounded, color: StitchColors.gold, size: 22),
                          SizedBox(height: 6),
                          Text('Cine HD',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          Text('Video real',
                              style: TextStyle(fontSize: 10.5, color: StitchColors.textMuted)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PressScale(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MusicRoomScreen(appState: widget.appState),
                      ),
                    ),
                    child: const StitchCard(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Column(
                        children: [
                          Icon(Icons.music_note_rounded,
                              color: Color(0xFF1DB954), size: 22),
                          SizedBox(height: 6),
                          Text('Música',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          Text('Spotify',
                              style: TextStyle(fontSize: 10.5, color: Color(0xFF1DB954))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: custom.verticalGap + 4),
          ],

          // Featured Tribe (only when not searching)
          if (communities.isNotEmpty && query.isEmpty) ...[
            PressScale(
              onTap: () => _openCommunity(communities.first),
              child: StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 112,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          EditorialCoverImage(
                            imageUrl: communities.first.bannerUrl,
                            baseUrl: widget.appState.api.baseUrl,
                            category: communities.first.category,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xE618181B)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(custom.cardPadding),
                      child: Row(
                        children: [
                          CommunityMark(
                            iconKey: communities.first.iconEmoji,
                            color: parseHexColor(communities.first.primaryColor),
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  communities.first.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                                Text(
                                  '${communities.first.memberCount} miembros · ${communities.first.category}',
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          StitchGlowButton(
                            label: communities.first.isJoined ? 'Entrar' : 'Unirme',
                            expand: false,
                            height: 38,
                            enableGlow: custom.enableGlow,
                            onPressed: () => _openCommunity(communities.first),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: custom.verticalGap + 6),
          ],

          const Text(
            'Comunidades',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: custom.verticalGap * 0.75),
          for (final c in communities) ...[
            PressScale(
              onTap: () => _openCommunity(c),
              child: StitchCard(
                padding: EdgeInsets.all(custom.cardPadding),
                child: Row(
                  children: [
                    CommunityMark(
                      iconKey: c.iconEmoji,
                      color: parseHexColor(c.primaryColor),
                      size: 42,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${c.memberCount} miembros · ${c.category}',
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 20, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
            SizedBox(height: custom.verticalGap * 0.7),
          ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// Calm, focused Profile Tab with direct access to Pro "Moldea tu App" Studio
  Widget _buildProfileTab(BuildContext context, GlobalUser user) {
    final cs = Theme.of(context).colorScheme;
    final custom = widget.appState.customization;
    final accent = StitchColors.accent(context);
    final myEvents = _events.where((e) => e.isGoing).toList();
    final myCommunities = widget.appState.myCommunities;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        // 1. Clean Identity Card
        StitchCard(
          padding: EdgeInsets.all(custom.cardPadding + 2),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent, width: 2),
                    ),
                    child: CharacterAvatar(
                      characterId: user.avatarCharacter,
                      radius: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user.globalName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (user.isPremium) ...[
                              const SizedBox(width: 6),
                              StitchBadge(label: 'PRO', color: accent),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${user.city}, ${user.country}',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OnboardingScreen(
                          appState: widget.appState,
                          isEditing: true,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Editar', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _CleanStat(value: '${myEvents.length}', label: 'Eventos'),
                  _CleanStat(value: '${myCommunities.length}', label: 'Tribus'),
                  _CleanStat(
                    value: '${user.coinBalance}',
                    label: 'Puntos',
                    highlight: accent,
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: custom.verticalGap + 4),

        // 2. Pro "Moldea tu App" Featured Card
        PressScale(
          onTap: _openAppStudio,
          child: StitchCard(
            padding: EdgeInsets.all(custom.cardPadding + 2),
            borderColor: accent.withValues(alpha: 0.38),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(Icons.palette_rounded, color: accent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'Moldea tu App',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StitchBadge(
                            label: user.isPremium ? 'DESBLOQUEADO' : 'PRO',
                            color: user.isPremium ? StitchColors.emerald : StitchColors.gold,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Personaliza colores, redondez, pantalla de inicio y Modo Enfoque.',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
        SizedBox(height: custom.verticalGap),

        // 3. Clean Single-Action Utility List
        StitchCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.auto_stories_outlined,
                    color: StitchColors.emerald),
                title: const Text('Biblioteca y Lector',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Archivos locales, modo vertical/horizontal y marcadores'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const YupLibraryScreen()),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.card_giftcard_outlined, color: StitchColors.gold),
                title: const Text('Recompensas & Tienda',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Puntos diarios, rebajas y merch oficial'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StoreScreen(appState: widget.appState),
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.workspace_premium_outlined, color: accent),
                title: Text(
                  user.isPremium ? 'Suscripción Spark Pass Pro' : 'Obtener Spark Pass Pro',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Moldea la app, puntos x2 y descuentos VIP'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PremiumCheckoutScreen(appState: widget.appState),
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.school_outlined, color: StitchColors.indigoSoft),
                title: const Text('Ver guía rápida (Coach Marks)',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Recorrido guiado paso a paso por la app'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => setState(() {
                  _tabIndex = 0;
                  _coachVisible = true;
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LaunchTile extends StatelessWidget {
  const _LaunchTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressScale(
      onTap: onTap,
      child: StitchCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Text(subtitle,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _CleanStat extends StatelessWidget {
  const _CleanStat({
    required this.value,
    required this.label,
    this.highlight,
  });

  final String value;
  final String label;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: StitchColors.subtleBg(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: highlight ?? cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
