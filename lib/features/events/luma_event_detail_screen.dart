import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/osm_venue_map.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'checkin_pass_screen.dart';

/// Stitch Screen #7: Detalle del Evento (Luma Editorial Detail + Live OSM + Calendar Sync)
class LumaEventDetailScreen extends StatefulWidget {
  const LumaEventDetailScreen({
    super.key,
    required this.appState,
    required this.event,
    required this.onToggleRsvp,
  });

  final AppState appState;
  final LocalEvent event;
  final Future<LocalEvent?> Function(LocalEvent event, {String? showtime}) onToggleRsvp;

  @override
  State<LumaEventDetailScreen> createState() => _LumaEventDetailScreenState();
}

class _LumaEventDetailScreenState extends State<LumaEventDetailScreen> {
  late LocalEvent _ev;
  bool _submitting = false;
  bool _bookmarked = false;
  bool _followingHost = false;

  @override
  void initState() {
    super.initState();
    _ev = widget.event;
  }

  Future<void> _handleRsvp({String? showtime}) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final updated = await widget.onToggleRsvp(_ev, showtime: showtime);
      if (mounted && updated != null) {
        setState(() => _ev = updated);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _openCalendarSyncSheet() {
    final cs = Theme.of(context).colorScheme;
    final icsUrl =
        '${widget.appState.api.baseUrl}${_ev.icsPath ?? '/api/v1/events/${_ev.id}/calendar.ics'}';
    final gcalUrl = _ev.googleCalendarUrl ?? '';
    final osmUrl = _ev.osmUrl ??
        'https://www.openstreetmap.org/?mlat=${_ev.latitude}&mlon=${_ev.longitude}#map=16/${_ev.latitude}/${_ev.longitude}';

    showModalBottomSheet<void>(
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
                'Sincronizar calendario y mapa',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Agrega "${_ev.title}" a tu agenda o abre su ubicación OpenStreetMap.',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: StitchColors.amber.withValues(alpha: 0.16),
                  child: const Icon(Icons.event_available_rounded,
                      color: StitchColors.amber, size: 20),
                ),
                title: const Text('Google Calendar',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Copiar enlace directo con horario y sede'),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: gcalUrl));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace de Google Calendar copiado.')),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: StitchColors.indigo.withValues(alpha: 0.16),
                  child: const Icon(Icons.calendar_month_outlined,
                      color: StitchColors.indigoSoft, size: 20),
                ),
                title: const Text('Archivo .ics (Apple / Outlook)',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('URL estándar RFC 5545 iCalendar'),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: icsUrl));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace .ics copiado.')),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: StitchColors.emerald.withValues(alpha: 0.16),
                  child: const Icon(Icons.map_outlined,
                      color: StitchColors.emerald, size: 20),
                ),
                title: const Text('Abrir en OpenStreetMap',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${_ev.venue} · ${_ev.city}'),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: osmUrl));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Coordenadas OpenStreetMap copiadas.')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final categoryLabel = switch (_ev.category) {
      'tech' => 'SALON & TECH MEETUP',
      'cine' => 'SALA DE CINE',
      'anime' => 'ANIME & POP CULTURE',
      _ => 'SALON & MEETUP',
    };
    final spotsLeft = (160 - _ev.goingCount).clamp(6, 48);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const StitchSparkMark(size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Detalle del Evento',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Compartir',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '${_ev.title} — ${_ev.venue}'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Enlace del evento copiado.')),
              );
            },
            icon: const Icon(Icons.ios_share_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Calendario',
            onPressed: _openCalendarSyncSheet,
            icon: const Icon(Icons.event_repeat_rounded, size: 20),
          ),
        ],
      ),
      bottomNavigationBar: StitchStickyGlassBar(
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _ev.priceLabel.toLowerCase().contains('grat')
                              ? 'Entrada Libre'
                              : _ev.priceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '• ACTIVO',
                        style: TextStyle(
                          color: StitchColors.amberLight,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _ev.isGoing ? 'Tu cupo está confirmado' : 'Confirmación instantánea',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: _ev.isGoing
                  ? StitchGlowButton(
                      label: 'Ver Ticket QR',
                      icon: Icons.qr_code_2_rounded,
                      color: StitchColors.emerald,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CheckinPassScreen(
                            appState: widget.appState,
                            event: _ev,
                          ),
                        ),
                      ),
                    )
                  : StitchGlowButton(
                      label: 'Solicitar Invitación',
                      trailingIcon: Icons.arrow_forward_rounded,
                      busy: _submitting,
                      onPressed: () => _handleRsvp(),
                    ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 1. Stitch Editorial Hero Media Banner
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  EditorialCoverImage(
                    imageUrl: _ev.coverImageUrl,
                    category: _ev.category,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.55, 1.0],
                        colors: [
                          Color(0x550F0F11),
                          Color(0x220F0F11),
                          Color(0xDC0F0F11),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: StitchBadge(
                      label: _ev.isGoing ? 'CONFIRMADO' : 'QUEDAN $spotsLeft CUPOS',
                      color: _ev.isGoing ? StitchColors.emerald : StitchColors.amber,
                      showDot: true,
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 12,
                    child: PressScale(
                      onTap: () => setState(() => _bookmarked = !_bookmarked),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Icon(
                          _bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                          size: 18,
                          color: _bookmarked ? StitchColors.amber : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        categoryLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // 2. Date Metadata, Title & Description
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded,
                  size: 14, color: StitchColors.amberLight),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${_ev.dateDay} ${_ev.dateMonth} • ${_ev.timeLabel} · ${_ev.city}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: StitchColors.amberLight,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _ev.title,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _ev.description.isNotEmpty ? _ev.description : _ev.subtitle,
            style: TextStyle(fontSize: 14, height: 1.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 16),

          // 3. Stitch 3-Pill Quick Action Bar (Calendario | Invitar | Anfitrión)
          Row(
            children: [
              Expanded(
                child: _QuickActionPill(
                  icon: Icons.event_available_outlined,
                  label: 'Calendario',
                  onTap: _openCalendarSyncSheet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionPill(
                  icon: Icons.send_outlined,
                  label: 'Invitar',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: 'Te invito a ${_ev.title} en ${_ev.venue}!'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Invitación copiada al portapapeles.')),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionPill(
                  icon: Icons.mail_outline_rounded,
                  label: 'Anfitrión',
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Anfitrión: ${_ev.hostName}')),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. Host Card
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const CharacterAvatar(characterId: 'kitsune', radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _ev.hostName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                      Text(
                        'Comunidad Curada • ${_ev.city}',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () => setState(() => _followingHost = !_followingHost),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    backgroundColor: _followingHost
                        ? StitchColors.amber.withValues(alpha: 0.16)
                        : null,
                  ),
                  child: Text(
                    _followingHost ? 'Siguiendo' : 'Seguir',
                    style: TextStyle(
                      fontSize: 12,
                      color: _followingHost ? StitchColors.amberLight : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 5. Confirmed Attendees Card
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(radius: 4, backgroundColor: StitchColors.amber),
                    const SizedBox(width: 8),
                    Text(
                      '${_ev.goingCount} confirmados',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    const Spacer(),
                    Text(
                      'Capacidad: ${_ev.goingCount + spotsLeft}',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                StitchFacepile(
                  count: _ev.goingCount,
                  avatarRadius: 16,
                  characters: const ['kitsune', 'samurai', 'mecha', 'astro'],
                  label: 'Martina S., Lucas M. y ${_ev.goingCount} miembros más',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Cinema Showtimes (if applicable)
          if (_ev.showtimes.isNotEmpty) ...[
            const Text(
              'HORARIOS DE FUNCIÓN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: StitchColors.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _ev.showtimes.map((st) {
                final active = _ev.myShowtime == st;
                return StitchFilterPill(
                  label: st,
                  selected: active,
                  icon: Icons.theaters_outlined,
                  onTap: () => _handleRsvp(showtime: st),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],

          // 6. LUGAR DEL ENCUENTRO (Live OpenStreetMap + Address)
          const Text(
            'LUGAR DEL ENCUENTRO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: StitchColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          StitchCard(
            radius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OsmVenueMap(
                  latitude: _ev.latitude,
                  longitude: _ev.longitude,
                  venueName: _ev.venue,
                  address: _ev.address.isNotEmpty ? _ev.address : _ev.zone,
                  height: 185,
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: StitchColors.amber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.location_on_outlined,
                            color: StitchColors.amberLight, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _ev.venue,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              _ev.address.isNotEmpty ? _ev.address : '${_ev.zone}, ${_ev.city}',
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Acceso con Pase Digital QR',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: StitchColors.amberLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 7. CRONOGRAMA DE LA NOCHE
          Row(
            children: [
              const Expanded(
                child: Text(
                  'CRONOGRAMA DE LA NOCHE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: StitchColors.textMuted,
                  ),
                ),
              ),
              Text(
                '3.5 Horas',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: StitchColors.amberLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _TimelineRow(
                  time: _ev.timeLabel,
                  title: 'Check-in & Bienvenida',
                  subtitle: 'Acreditación QR en puerta, networking inicial y bienvenida.',
                  active: true,
                ),
                const SizedBox(height: 14),
                const _TimelineRow(
                  time: '+40 min',
                  title: 'Sesión Principal & Showcase',
                  subtitle: 'Presentaciones en vivo, comunidad invitada y Q&A abierto.',
                ),
                const SizedBox(height: 14),
                const _TimelineRow(
                  time: '+1h 30m',
                  title: 'Open Salon & Comunidad',
                  subtitle: 'Espacio relajado para conectar con miembros, creadores y tribus.',
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 8. PAUTAS PARA EL INGRESO
          const Text(
            'PAUTAS PARA EL INGRESO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: StitchColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _RuleRow(
                  icon: Icons.qr_code_2_rounded,
                  title: 'Pase Digital QR Obligatorio',
                  subtitle: 'Al confirmar obtendrás tu pase QR en la pestaña Mis Eventos.',
                ),
                const SizedBox(height: 14),
                _RuleRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Capacidad Limitada',
                  subtitle: 'El ingreso es por orden de llegada hasta completar aforo.',
                ),
              ],
            ),
          ),
          if (_ev.isGoing) ...[
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: _submitting ? null : () => _handleRsvp(),
                child: const Text(
                  'Cancelar mi asistencia',
                  style: TextStyle(color: StitchColors.rose, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: StitchColors.cardBg(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StitchColors.border(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: StitchColors.amberLight),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.time,
    required this.title,
    required this.subtitle,
    this.active = false,
    this.isLast = false,
  });

  final String time;
  final String title;
  final String subtitle;
  final bool active;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? StitchColors.amber : cs.outlineVariant,
              ),
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 44,
                color: cs.outlineVariant,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? StitchColors.amberLight : cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: StitchColors.subtleBg(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: StitchColors.amberLight),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}
