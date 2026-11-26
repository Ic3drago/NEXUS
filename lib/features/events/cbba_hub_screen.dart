import 'package:material_ui/material_ui.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'checkin_pass_screen.dart';
import 'create_event_screen.dart';
import 'events_map_screen.dart';
import 'luma_event_detail_screen.dart';

/// Calm, uncluttered Explorar Eventos screen (Stitch #1 refined for zero visual noise).
class CbbaHubScreen extends StatefulWidget {
  const CbbaHubScreen({
    super.key,
    required this.appState,
    this.initialRegion = 'all',
    this.onOpenCommunityTab,
  });

  final AppState appState;
  final String initialRegion;
  final VoidCallback? onOpenCommunityTab;

  @override
  State<CbbaHubScreen> createState() => _CbbaHubScreenState();
}

class _CbbaHubScreenState extends State<CbbaHubScreen> {
  late String _region;
  String _category = 'all';
  bool _loading = true;
  bool _showSearch = false;
  final _searchCtrl = TextEditingController();

  List<LocalEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _region = widget.initialRegion;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final q = _searchCtrl.text.trim();
      if (SupabaseService.instance.isReady) {
        final cloudEvents = await SupabaseService.instance.fetchEvents(
          category: _category,
          region: _region,
          query: q,
        );
        if (!mounted) return;
        setState(() {
          _events = cloudEvents;
          _loading = false;
        });
        return;
      }
      final res = await widget.appState.api.get(
        '/api/v1/events',
        query: {
          if (_category != 'all') 'category': _category,
          if (_region != 'all') 'region': _region,
          if (q.isNotEmpty) 'q': q,
        },
      );
      if (!mounted) return;
      setState(() {
        _events = ((res['events'] as List?) ?? const [])
            .map((e) => LocalEvent.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final q = _searchCtrl.text.trim().toLowerCase();
      final fallback = _offlineFallbackEvents().where((e) {
        if (_category != 'all' && e.category != _category) return false;
        if (_region != 'all' && e.region != _region) return false;
        if (q.isNotEmpty &&
            !e.title.toLowerCase().contains(q) &&
            !e.venue.toLowerCase().contains(q)) {
          return false;
        }
        return true;
      }).toList();
      setState(() {
        _events = fallback;
        _loading = false;
      });
    }
  }

  List<LocalEvent> _offlineFallbackEvents() => [
        LocalEvent(
          id: 'offline_ev_1',
          city: 'Cochabamba',
          country: 'Bolivia',
          region: 'bolivia',
          category: 'evento',
          title: 'Noche Indie & Vinilos — Sesión Comunitaria',
          subtitle: 'Música en vivo, rooftop y playlists colaborativas de Spotify',
          description:
              'Encuentro presencial de la comunidad Nexus con DJs invitados, terraza abierta y check-in QR.',
          venue: 'Centro Cultural Laredo',
          zone: 'El Prado, Cochabamba',
          address: 'Av. Ballivián, El Prado, Cochabamba',
          hostName: 'Comunidad Cochabamba',
          latitude: -17.3834,
          longitude: -66.1568,
          dateDay: '28',
          dateMonth: 'NOV',
          timeLabel: '19:30',
          priceLabel: 'Gratuito',
          coverImageUrl:
              'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=1100&q=80',
          showtimes: const ['19:30', '21:00'],
          goingCount: 148,
          isGoing: true,
          isFeatured: true,
        ),
        LocalEvent(
          id: 'offline_ev_2',
          city: 'Cochabamba',
          country: 'Bolivia',
          region: 'bolivia',
          category: 'cine',
          title: 'Maratón de Cine Animado & Watch Party',
          subtitle: 'Proyección HD + debate con la tribu Anime & Manga ES',
          description:
              'Función especial con pantalla gigante, sorteos y sala de cine sincronizada en la app.',
          venue: 'Cine Center Cochabamba',
          zone: 'Av. Ramón Rivero',
          address: 'Av. Ramón Rivero, Cochabamba',
          hostName: 'Anime & Manga ES',
          latitude: -17.3765,
          longitude: -66.1489,
          dateDay: '30',
          dateMonth: 'NOV',
          timeLabel: '20:00',
          priceLabel: 'Bs. 35',
          coverImageUrl:
              'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=1100&q=80',
          cinemaFormat: 'IMAX · Subtitulada',
          showtimes: const ['18:00', '20:00', '22:15'],
          goingCount: 94,
          isGoing: false,
          isFeatured: true,
        ),
        LocalEvent(
          id: 'offline_ev_3',
          city: 'Cochabamba',
          country: 'Bolivia',
          region: 'bolivia',
          category: 'tech',
          title: 'Meetup Flutter & IA Creativa Latam',
          subtitle: 'Demos en vivo, networking y café para builders',
          description:
              'Comparte tus apps, aprende buenas prácticas de diseño móvil y conecta con desarrolladores.',
          venue: 'Hub Creativo Cala Cala',
          zone: 'Cala Cala',
          address: 'Av. América Oeste, Cochabamba',
          hostName: 'Tech & Dev Latam',
          latitude: -17.3698,
          longitude: -66.1652,
          dateDay: '05',
          dateMonth: 'DIC',
          timeLabel: '18:30',
          priceLabel: 'Gratuito',
          coverImageUrl:
              'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1100&q=80',
          showtimes: const ['18:30'],
          goingCount: 67,
          isGoing: false,
          isFeatured: false,
        ),
      ];

  Future<void> _openLocationPicker() async {
    const presets = [
      ('Cochabamba', 'Bolivia', 'bolivia'),
      ('La Paz', 'Bolivia', 'bolivia'),
      ('Santa Cruz', 'Bolivia', 'bolivia'),
      ('Buenos Aires', 'Argentina', 'latam'),
      ('Ciudad de México', 'México', 'latam'),
      ('Madrid', 'España', 'global'),
      ('Tokio', 'Japón', 'global'),
    ];
    final currentCity = widget.appState.currentUser?.city ?? 'Cochabamba';
    final picked = await showModalBottomSheet<(String, String, String)>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu ciudad',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.map((p) {
                  return StitchFilterPill(
                    label: '${p.$1}, ${p.$2}',
                    selected: currentCity.toLowerCase() == p.$1.toLowerCase(),
                    onTap: () => Navigator.pop(ctx, p),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    try {
      await widget.appState.updatePreferences(
        city: picked.$1,
        country: picked.$2,
        region: picked.$3,
      );
      if (mounted) await _load();
    } catch (_) {}
  }

  Future<LocalEvent?> _toggleRsvp(LocalEvent ev, {String? showtime}) async {
    try {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated.isGoing
                ? 'Cupo confirmado en ${updated.title}.'
                : 'Reserva cancelada.',
          ),
        ),
      );
      return updated;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
      return null;
    }
  }

  void _openEventDetail(LocalEvent ev) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LumaEventDetailScreen(
          appState: widget.appState,
          event: ev,
          onToggleRsvp: _toggleRsvp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final custom = widget.appState.customization;
    final accent = StitchColors.accent(context);
    final user = widget.appState.currentUser;
    final city = user?.city ?? 'Cochabamba';

    final heroEvent = _events.isNotEmpty
        ? _events.firstWhere((e) => e.isFeatured, orElse: () => _events.first)
        : null;
    final upcoming = heroEvent == null
        ? _events
        : _events.where((e) => e.id != heroEvent.id).toList();
    final communities = widget.appState.myCommunities.isNotEmpty
        ? widget.appState.myCommunities
        : widget.appState.exploreCommunities;

    return RefreshIndicator(
      onRefresh: _load,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
        children: [
          // 1. Clean Top Bar: City Selector + Map + Search
          Row(
            children: [
              Flexible(
                child: PressScale(
                  onTap: _openLocationPicker,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                    decoration: BoxDecoration(
                      color: StitchColors.cardBg(context),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: StitchColors.border(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_on_outlined, size: 15, color: accent),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(Icons.keyboard_arrow_down_rounded,
                            size: 17, color: cs.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Ver mapa',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EventsMapScreen(
                      appState: widget.appState,
                      events: _events,
                      onToggleRsvp: _toggleRsvp,
                    ),
                  ),
                ),
                icon: const Icon(Icons.map_outlined, size: 21),
              ),
              IconButton(
                tooltip: 'Buscar',
                onPressed: () => setState(() => _showSearch = !_showSearch),
                icon: Icon(
                  _showSearch ? Icons.close_rounded : Icons.search_rounded,
                  size: 21,
                ),
              ),
            ],
          ),
          if (_showSearch) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Buscar evento, sede o ciudad...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                ),
              ),
            ),
          ],
          SizedBox(height: custom.verticalGap),

          // 2. Only 4 Calm Filter Pills (Easy to scan, zero overwhelm)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                StitchFilterPill(
                  label: 'Para ti',
                  selected: _category == 'all' && _region == 'all',
                  onTap: () {
                    setState(() {
                      _category = 'all';
                      _region = 'all';
                    });
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Cerca',
                  selected: _region == 'bolivia',
                  onTap: () {
                    setState(() => _region = _region == 'bolivia' ? 'all' : 'bolivia');
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Anime',
                  selected: _category == 'anime',
                  onTap: () {
                    setState(() => _category = _category == 'anime' ? 'all' : 'anime');
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Tech',
                  selected: _category == 'tech',
                  onTap: () {
                    setState(() => _category = _category == 'tech' ? 'all' : 'tech');
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Cine',
                  selected: _category == 'cine',
                  onTap: () {
                    setState(() => _category = _category == 'cine' ? 'all' : 'cine');
                    _load();
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: custom.verticalGap + 4),

          // 3. Single Focused Featured Event Card
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (heroEvent != null) ...[
            PressScale(
              onTap: () => _openEventDetail(heroEvent),
              scale: 0.99,
              child: StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 196,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          EditorialCoverImage(
                            imageUrl: heroEvent.coverImageUrl,
                            category: heroEvent.category,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.35, 1.0],
                                colors: [Colors.transparent, Color(0xCC18181B)],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 14,
                            top: 14,
                            child: StitchDateSquare(
                              month: heroEvent.dateMonth,
                              day: heroEvent.dateDay,
                            ),
                          ),
                          if (!custom.focusMode && heroEvent.isGoing)
                            const Positioned(
                              right: 14,
                              top: 14,
                              child: StitchBadge(
                                label: 'Confirmado',
                                color: StitchColors.emerald,
                                showDot: true,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(custom.cardPadding + 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${heroEvent.timeLabel} · ${heroEvent.venue}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            heroEvent.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              height: 1.18,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${heroEvent.city} · ${heroEvent.priceLabel} · ${heroEvent.goingCount} asistentes',
                            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 16),
                          StitchGlowButton(
                            label: heroEvent.isGoing ? 'Ver Ticket QR' : 'Confirmar asistencia',
                            trailingIcon: heroEvent.isGoing
                                ? Icons.qr_code_2_rounded
                                : Icons.arrow_forward_rounded,
                            color: heroEvent.isGoing ? StitchColors.emerald : accent,
                            enableGlow: custom.enableGlow,
                            onPressed: () {
                              if (heroEvent.isGoing) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => CheckinPassScreen(
                                      appState: widget.appState,
                                      event: heroEvent,
                                    ),
                                  ),
                                );
                              } else {
                                _toggleRsvp(heroEvent);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: custom.verticalGap + 10),
          ] else
            StitchCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.event_outlined, size: 34, color: accent),
                  const SizedBox(height: 10),
                  const Text(
                    'No hay eventos con este filtro',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 14),
                  StitchGlowButton(
                    label: 'Crear evento',
                    enableGlow: custom.enableGlow,
                    onPressed: () async {
                      final ok = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => CreateEventScreen(appState: widget.appState),
                        ),
                      );
                      if (ok == true) _load();
                    },
                  ),
                ],
              ),
            ),

          // 4. Clean Scannable Upcoming Events List (1 tap = detail, zero icon clutter)
          if (upcoming.isNotEmpty) ...[
            const Text(
              'Próximos eventos',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
              ),
            ),
            SizedBox(height: custom.verticalGap * 0.8),
            for (final ev in upcoming.take(8)) ...[
              PressScale(
                onTap: () => _openEventDetail(ev),
                child: StitchCard(
                  padding: EdgeInsets.all(custom.cardPadding - 2),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 70,
                          height: 70,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              EditorialCoverImage(
                                imageUrl: ev.coverImageUrl,
                                category: ev.category,
                              ),
                              Positioned(
                                left: 4,
                                top: 4,
                                child: StitchDateSquare(
                                  month: ev.dateMonth,
                                  day: ev.dateDay,
                                  compact: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ev.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                letterSpacing: -0.15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${ev.venue} · ${ev.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ev.isGoing
                                  ? 'Confirmado · ${ev.timeLabel}'
                                  : '${ev.timeLabel} · ${ev.priceLabel}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ev.isGoing ? StitchColors.emerald : accent,
                              ),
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
              SizedBox(height: custom.verticalGap * 0.75),
            ],
          ],

          // 5. Optional Communities Strip (user-controlled via "Moldea tu App")
          if (!custom.focusMode &&
              custom.showCommunitiesInExplore &&
              communities.isNotEmpty) ...[
            SizedBox(height: custom.verticalGap),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tus Comunidades',
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: widget.onOpenCommunityTab,
                  child: const Text('Ver todas'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: communities.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final c = communities[i];
                  return SizedBox(
                    width: 210,
                    child: PressScale(
                      onTap: widget.onOpenCommunityTab,
                      child: StitchCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            CommunityMark(
                              iconKey: c.iconEmoji,
                              color: parseHexColor(c.primaryColor),
                              size: 40,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 13.5),
                                  ),
                                  Text(
                                    '${c.memberCount} miembros',
                                    style: TextStyle(
                                        fontSize: 11.5, color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
