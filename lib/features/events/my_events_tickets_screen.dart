import 'package:material_ui/material_ui.dart';

import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'checkin_pass_screen.dart';
import 'create_event_screen.dart';
import 'luma_event_detail_screen.dart';

/// Calm, distraction-free Mis Eventos & Tickets screen (Stitch #15 refined).
class MyEventsTicketsScreen extends StatefulWidget {
  const MyEventsTicketsScreen({
    super.key,
    required this.appState,
    required this.events,
    required this.onRefresh,
    required this.onToggleRsvp,
  });

  final AppState appState;
  final List<LocalEvent> events;
  final Future<void> Function() onRefresh;
  final Future<LocalEvent?> Function(LocalEvent event, {String? showtime}) onToggleRsvp;

  @override
  State<MyEventsTicketsScreen> createState() => _MyEventsTicketsScreenState();
}

class _MyEventsTicketsScreenState extends State<MyEventsTicketsScreen> {
  String _segment = 'upcoming'; // 'upcoming' | 'hosting' | 'past'

  void _openPass(LocalEvent ev) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckinPassScreen(
          appState: widget.appState,
          event: ev,
          onOpenEventDetail: () => _openDetail(ev),
        ),
      ),
    );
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
    final custom = widget.appState.customization;
    final accent = StitchColors.accent(context);
    final userName = widget.appState.currentUser?.globalName ?? '';
    final going = widget.events.where((e) => e.isGoing).toList();
    final hosting = widget.events
        .where((e) =>
            e.hostName.toLowerCase().contains(userName.toLowerCase().split(' ').first) ||
            e.isFeatured)
        .toList();

    final heroTicket = going.isNotEmpty
        ? going.first
        : (widget.events.isNotEmpty ? widget.events.first : null);
    final listItems = _segment == 'hosting'
        ? hosting
        : _segment == 'past'
            ? widget.events.reversed.take(4).toList()
            : going.length > 1
                ? going.sublist(1)
                : widget.events.where((e) => e.id != heroTicket?.id).take(3).toList();

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
        children: [
          // 1. Clean 3-tab Segmented Bar
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: StitchColors.cardBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StitchColors.border(context)),
            ),
            child: Row(
              children: [
                _SegTab(
                  label: 'Próximos',
                  selected: _segment == 'upcoming',
                  onTap: () => setState(() => _segment = 'upcoming'),
                ),
                _SegTab(
                  label: 'Organizo',
                  selected: _segment == 'hosting',
                  onTap: () => setState(() => _segment = 'hosting'),
                ),
                _SegTab(
                  label: 'Pasados',
                  selected: _segment == 'past',
                  onTap: () => setState(() => _segment = 'past'),
                ),
              ],
            ),
          ),
          SizedBox(height: custom.verticalGap + 4),

          // 2. Contextual Primary Block (Only show what belongs to the selected tab!)
          if (_segment == 'upcoming' && heroTicket != null) ...[
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 148,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        EditorialCoverImage(
                          imageUrl: heroTicket.coverImageUrl,
                          category: heroTicket.category,
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xDC18181B)],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 14,
                          top: 14,
                          child: StitchDateSquare(
                            month: heroTicket.dateMonth,
                            day: heroTicket.dateDay,
                          ),
                        ),
                        Positioned(
                          right: 14,
                          top: 14,
                          child: StitchBadge(
                            label: heroTicket.isGoing ? 'Confirmado' : 'Disponible',
                            color: heroTicket.isGoing ? StitchColors.emerald : accent,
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
                          heroTicket.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${heroTicket.venue} · ${heroTicket.timeLabel}',
                          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: StitchGlowButton(
                                label: 'Ver Ticket QR',
                                icon: Icons.qr_code_2_rounded,
                                height: 46,
                                enableGlow: custom.enableGlow,
                                onPressed: () => _openPass(heroTicket),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: OutlinedButton(
                                onPressed: () => _openDetail(heroTicket),
                                child: const Text('Detalles'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: custom.verticalGap + 8),
          ],

          if (_segment == 'hosting') ...[
            StitchCard(
              padding: EdgeInsets.all(custom.cardPadding + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _MetricBox(label: 'Activos', value: '${hosting.length}'),
                      const SizedBox(width: 10),
                      _MetricBox(
                        label: 'Registros',
                        value: '${widget.events.fold<int>(0, (s, e) => s + e.goingCount)}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  StitchGlowButton(
                    label: 'Crear nuevo evento',
                    icon: Icons.add_rounded,
                    enableGlow: custom.enableGlow,
                    onPressed: () async {
                      final ok = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => CreateEventScreen(appState: widget.appState),
                        ),
                      );
                      if (ok == true) await widget.onRefresh();
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: custom.verticalGap + 8),
          ],

          // 3. Clean Event List
          if (listItems.isNotEmpty) ...[
            Text(
              _segment == 'hosting'
                  ? 'Tus eventos publicados'
                  : _segment == 'past'
                      ? 'Historial reciente'
                      : 'Más en tu agenda',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: custom.verticalGap * 0.75),
            for (final ev in listItems) ...[
              PressScale(
                onTap: () => ev.isGoing ? _openPass(ev) : _openDetail(ev),
                child: StitchCard(
                  padding: EdgeInsets.all(custom.cardPadding - 2),
                  child: Row(
                    children: [
                      StitchDateSquare(
                        month: ev.dateMonth,
                        day: ev.dateDay,
                        compact: true,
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
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${ev.venue} · ${ev.timeLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        ev.isGoing
                            ? Icons.qr_code_2_rounded
                            : Icons.chevron_right_rounded,
                        size: 20,
                        color: ev.isGoing ? accent : cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: custom.verticalGap * 0.7),
            ],
          ],
        ],
      ),
    );
  }
}

class _SegTab extends StatelessWidget {
  const _SegTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? StitchColors.subtleBg(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? cs.onSurface : cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StitchColors.subtleBg(context),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(value,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
