import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'luma_event_detail_screen.dart';

/// Stitch Screen #5: Mapa de Eventos & Locaciones (Dark-filtered OSM + Floating Glowing Pill Pins + Event Card)
class EventsMapScreen extends StatefulWidget {
  const EventsMapScreen({
    super.key,
    required this.appState,
    required this.events,
    required this.onToggleRsvp,
  });

  final AppState appState;
  final List<LocalEvent> events;
  final Future<LocalEvent?> Function(LocalEvent event, {String? showtime}) onToggleRsvp;

  @override
  State<EventsMapScreen> createState() => _EventsMapScreenState();
}

class _EventsMapScreenState extends State<EventsMapScreen> {
  final _mapController = MapController();
  final _searchCtrl = TextEditingController();
  String _filter = 'all'; // 'all' | 'anime' | 'tech' | 'cine'
  bool _listMode = false;
  LocalEvent? _selected;

  List<LocalEvent> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return widget.events.where((e) {
      if (_filter != 'all' && e.category != _filter) return false;
      if (q.isNotEmpty &&
          !e.title.toLowerCase().contains(q) &&
          !e.venue.toLowerCase().contains(q) &&
          !e.city.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    if (widget.events.isNotEmpty) {
      _selected = widget.events.first;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectEvent(LocalEvent ev) {
    setState(() => _selected = ev);
    if (!_listMode) {
      _mapController.move(LatLng(ev.latitude, ev.longitude), 14.2);
    }
  }

  void _openDetail(LocalEvent ev) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LumaEventDetailScreen(
          appState: widget.appState,
          event: ev,
          onToggleRsvp: widget.onToggleRsvp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = _filtered;
    final active = (_selected != null && items.any((e) => e.id == _selected!.id))
        ? _selected!
        : (items.isNotEmpty ? items.first : null);
    final initialCenter = active != null
        ? LatLng(active.latitude, active.longitude)
        : const LatLng(-17.3895, -66.1568);
    final city = widget.appState.currentUser?.city ?? 'Cochabamba';

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Text('Mapa de Eventos',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
      ),
      body: Stack(
        children: [
          // 1. Live OpenStreetMap Canvas (Dark-tinted in dark mode to match Stitch #5!)
          if (!_listMode)
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: 13.4,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.reamino.amino',
                  tileBuilder: Theme.of(context).brightness == Brightness.dark
                      ? (context, tileWidget, tile) => ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              -0.78, 0, 0, 0, 215,
                              0, -0.78, 0, 0, 215,
                              0, 0, -0.74, 0, 222,
                              0, 0, 0, 1, 0,
                            ]),
                            child: tileWidget,
                          )
                      : null,
                ),
                MarkerLayer(
                  markers: items.map((ev) {
                    final isSel = active?.id == ev.id;
                    final accent = isSel
                        ? StitchColors.amber
                        : (ev.category == 'tech'
                            ? StitchColors.indigo
                            : StitchColors.gold);
                    return Marker(
                      point: LatLng(ev.latitude, ev.longitude),
                      width: isSel ? 186 : 148,
                      height: 48,
                      child: GestureDetector(
                        onTap: () => _selectEvent(ev),
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xEE18181B)
                                  : const Color(0xDD18181B),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isSel
                                    ? StitchColors.amber
                                    : accent.withValues(alpha: 0.65),
                                width: isSel ? 1.8 : 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: isSel ? 0.45 : 0.25),
                                  blurRadius: isSel ? 18 : 10,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    ev.category == 'cine'
                                        ? Icons.theaters_rounded
                                        : ev.category == 'tech'
                                            ? Icons.memory_rounded
                                            : Icons.local_cafe_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isSel ? 'Seleccionado' : ev.timeLabel,
                                        style: TextStyle(
                                          color: isSel
                                              ? StitchColors.amberLight
                                              : Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        ev.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            )
          else
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 152, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final ev = items[i];
                return PressScale(
                  onTap: () => _openDetail(ev),
                  child: StitchCard(
                    radius: 18,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: EditorialCoverImage(
                              imageUrl: ev.coverImageUrl,
                              category: ev.category,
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
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${ev.venue} · ${ev.city}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                );
              },
            ),

          // 2. Floating Top Controls (City + Mapa|Lista + Search + Filter Pills)
          Positioned(
            left: 14,
            right: 14,
            top: 10,
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xE618181B),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 15, color: StitchColors.amberLight),
                          const SizedBox(width: 6),
                          Text(
                            '$city · ${items.length} en vivo',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xE618181B),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MapToggleBtn(
                            icon: Icons.map_outlined,
                            label: 'Mapa',
                            selected: !_listMode,
                            onTap: () => setState(() => _listMode = false),
                          ),
                          _MapToggleBtn(
                            icon: Icons.view_list_rounded,
                            label: 'Lista',
                            selected: _listMode,
                            onTap: () => setState(() => _listMode = true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xE618181B),
                    hintText: 'Buscar por barrio, venue, cine o tribu...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      StitchFilterPill(
                        label: 'Hoy',
                        dotColor: StitchColors.amber,
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'Anime',
                        icon: Icons.auto_awesome_outlined,
                        selected: _filter == 'anime',
                        onTap: () => setState(() => _filter = 'anime'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'Tech & AI',
                        icon: Icons.memory_rounded,
                        selected: _filter == 'tech',
                        onTap: () => setState(() => _filter = 'tech'),
                      ),
                      const SizedBox(width: 8),
                      StitchFilterPill(
                        label: 'Salas de Cine',
                        icon: Icons.theaters_outlined,
                        selected: _filter == 'cine',
                        onTap: () => setState(() => _filter = 'cine'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Stitch Floating Bottom Event Preview Card
          if (!_listMode && active != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: StitchCard(
                  radius: 24,
                  padding: const EdgeInsets.all(14),
                  backgroundColor: const Color(0xF218181B),
                  borderColor: Colors.white.withValues(alpha: 0.12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StitchBadge(
                            label: active.category.toUpperCase(),
                            color: StitchColors.indigo,
                            solid: true,
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.directions_walk_rounded,
                              size: 13, color: Colors.white70),
                          const SizedBox(width: 3),
                          Text(
                            '1.4 km (15 min)',
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                          ),
                          const Spacer(),
                          const StitchBadge(
                            label: 'Chat abierto',
                            color: StitchColors.gold,
                            icon: Icons.chat_bubble_outline_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  EditorialCoverImage(
                                    imageUrl: active.coverImageUrl,
                                    category: active.category,
                                  ),
                                  Positioned(
                                    left: 5,
                                    top: 5,
                                    child: StitchDateSquare(
                                      month: active.dateMonth,
                                      day: active.dateDay,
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
                                  active.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${active.venue} • ${active.city}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12, color: cs.onSurfaceVariant),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${active.dateDay} ${active.dateMonth} • ${active.timeLabel}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: StitchColors.amberLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: StitchFacepile(
                              count: active.goingCount,
                              avatarRadius: 12,
                              label: 'Mateo, Sofi y ${active.goingCount} más van',
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openDetail(active),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text(
                              'Ver salón ->',
                              style: TextStyle(
                                color: StitchColors.indigoSoft,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _mapController.move(
                                  LatLng(active.latitude, active.longitude),
                                  16.0,
                                );
                              },
                              icon: const Icon(Icons.near_me_outlined, size: 17),
                              label: const Text('Cómo llegar'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: StitchGlowButton(
                              label: 'Ver Evento',
                              icon: Icons.confirmation_number_outlined,
                              height: 46,
                              onPressed: () => _openDetail(active),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapToggleBtn extends StatelessWidget {
  const _MapToggleBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? StitchColors.amber : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
