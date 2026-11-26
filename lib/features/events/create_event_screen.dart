import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/supabase_service.dart';
import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/osm_venue_map.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';

class _CoverVibe {
  const _CoverVibe(this.id, this.name, this.subtitle, this.imageUrl, this.colors);
  final String id;
  final String name;
  final String subtitle;
  final String imageUrl;
  final List<Color> colors;
}

const List<_CoverVibe> _kCoverVibes = [
  _CoverVibe(
    'sunset',
    'Sunset Vibe',
    'Atmósfera Sunset Aurora',
    'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1200&q=80',
    [Color(0xFFEA580C), Color(0xFF9A3412), Color(0xFF3B0764)],
  ),
  _CoverVibe(
    'violet',
    'Neo Violet',
    'Atmósfera Cyber Salon',
    'https://images.unsplash.com/photo-1542051841857-5f90071e7989?auto=format&fit=crop&w=1200&q=80',
    [Color(0xFF6366F1), Color(0xFF4338CA), Color(0xFF18181B)],
  ),
  _CoverVibe(
    'minimal',
    'Minimal Dark',
    'Atmósfera Editorial Cine',
    'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=1200&q=80',
    [Color(0xFF27272A), Color(0xFF18181B), Color(0xFF0F0F11)],
  ),
];

/// Stitch Screen #3: Crear Evento (Luma Full-Screen Creation Studio)
class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _titleCtrl = TextEditingController();
  final _venueCtrl = TextEditingController(text: 'FEICOBOL Centro de Convenciones');
  final _cityCtrl = TextEditingController(text: 'Cochabamba');
  final _countryCtrl = TextEditingController(text: 'Bolivia');
  final _dayCtrl = TextEditingController(text: '24');
  final _monthCtrl = TextEditingController(text: 'NOV');
  final _timeCtrl = TextEditingController(text: '19:00');
  final _endTimeCtrl = TextEditingController(text: '22:30');
  final _capacityCtrl = TextEditingController(text: '120');
  final _priceCtrl = TextEditingController(text: 'Gratuito');
  final _descCtrl = TextEditingController();

  int _vibeIdx = 0;
  String _category = 'tech';
  bool _isVirtual = false;
  bool _requireApproval = true;
  bool _isPaid = false;
  bool _saving = false;
  Uint8List? _pickedCoverBytes;
  String? _pickedCoverName;

  final List<String> _questions = [
    '¿Cuál es tu rol o comunidad principal?',
    'Link a tu perfil o portafolio (Opcional)',
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _venueCtrl.dispose();
    _cityCtrl.dispose();
    _countryCtrl.dispose();
    _dayCtrl.dispose();
    _monthCtrl.dispose();
    _timeCtrl.dispose();
    _endTimeCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickEventCover() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        imageQuality: 82,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedCoverBytes = bytes;
        _pickedCoverName = picked.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo seleccionar la imagen: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final title = _titleCtrl.text.trim();
    final venue = _venueCtrl.text.trim();
    if (title.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe un título de al menos 3 caracteres.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      String coverUrl = _kCoverVibes[_vibeIdx].imageUrl;
      if (_pickedCoverBytes != null && SupabaseService.instance.isReady) {
        final uploaded = await SupabaseService.instance.uploadEventCover(
          _pickedCoverBytes!,
          _pickedCoverName ?? 'event_cover.jpg',
        );
        if (uploaded != null && uploaded.isNotEmpty) {
          coverUrl = uploaded;
        }
      }

      if (SupabaseService.instance.isReady &&
          SupabaseService.instance.authUser != null) {
        await SupabaseService.instance.createEvent(
          category: _category,
          region: _isVirtual ? 'global' : 'bolivia',
          city: _isVirtual ? 'Online' : _cityCtrl.text.trim(),
          country: _isVirtual ? 'Global' : _countryCtrl.text.trim(),
          title: title,
          subtitle: _descCtrl.text.trim().isNotEmpty
              ? _descCtrl.text.trim()
              : 'Encuentro comunitario en NEXUS',
          description: _descCtrl.text.trim(),
          venue: _isVirtual ? 'Sala Virtual NEXUS' : venue,
          zone: _isVirtual
              ? 'Streaming HD'
              : '${_cityCtrl.text.trim()}, ${_countryCtrl.text.trim()}',
          dateDay: _dayCtrl.text.trim(),
          dateMonth: _monthCtrl.text.trim().toUpperCase(),
          timeLabel: _timeCtrl.text.trim(),
          priceLabel: _isPaid ? _priceCtrl.text.trim() : 'Gratuito',
          coverImageUrl: coverUrl,
          showtimes: _category == 'cine'
              ? [_timeCtrl.text.trim(), '21:15']
              : [_timeCtrl.text.trim()],
        );
      } else {
        await widget.appState.api.post(
          '/api/v1/events',
          body: {
            'category': _category,
            'region': _isVirtual ? 'global' : 'bolivia',
            'city': _isVirtual ? 'Online' : _cityCtrl.text.trim(),
            'country': _isVirtual ? 'Global' : _countryCtrl.text.trim(),
            'title': title,
            'subtitle': _descCtrl.text.trim().isNotEmpty
                ? _descCtrl.text.trim()
                : 'Encuentro comunitario en NEXUS',
            'description': _descCtrl.text.trim(),
            'venue': _isVirtual ? 'Sala Virtual NEXUS' : venue,
            'zone': _isVirtual
                ? 'Streaming HD'
                : '${_cityCtrl.text.trim()}, ${_countryCtrl.text.trim()}',
            'dateDay': _dayCtrl.text.trim(),
            'dateMonth': _monthCtrl.text.trim().toUpperCase(),
            'timeLabel': _timeCtrl.text.trim(),
            'priceLabel': _isPaid ? _priceCtrl.text.trim() : 'Gratuito',
            'coverImageUrl': coverUrl,
            if (_category == 'cine') 'showtimes': [_timeCtrl.text.trim(), '21:15'],
          },
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Evento publicado en la agenda.')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al publicar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addQuestion() async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva pregunta de registro'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ej: ¿Traerás cosplay o laptop?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );
    if (added != null && added.isNotEmpty) {
      setState(() => _questions.add(added));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final vibe = _kCoverVibes[_vibeIdx];
    final user = widget.appState.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Crear Evento',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Publicar',
              expand: false,
              height: 36,
              busy: _saving,
              onPressed: _saving ? null : _submit,
            ),
          ),
        ],
      ),
      bottomNavigationBar: StitchStickyGlassBar(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: StitchColors.cardBg(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: StitchColors.border(context)),
              ),
              child: const Icon(Icons.visibility_outlined, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StitchGlowButton(
                label: 'Crear Evento',
                icon: Icons.rocket_launch_rounded,
                busy: _saving,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 1. Portada del Evento (Procedural Aurora + Cover Photo)
          Row(
            children: [
              const Expanded(
                child: Text(
                  'PORTADA DEL EVENTO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: StitchColors.textMuted,
                  ),
                ),
              ),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      size: 13, color: StitchColors.amberLight),
                  SizedBox(width: 4),
                  Text(
                    'Portada NEXUS',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.amberLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: vibe.colors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                  if (_pickedCoverBytes != null)
                    Image.memory(
                      _pickedCoverBytes!,
                      fit: BoxFit.cover,
                    )
                  else
                    Opacity(
                      opacity: 0.45,
                      child: Image.network(
                        vibe.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: StitchBadge(
                      label: 'Ratio 16:9 Optimizado',
                      color: StitchColors.amber,
                      showDot: true,
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 14,
                    right: 14,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ESTILO PROCEDURAL',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: Colors.white70,
                                ),
                              ),
                              Text(
                                vibe.subtitle,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PressScale(
                          onTap: _pickEventCover,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined,
                                    size: 14, color: Colors.white),
                                SizedBox(width: 5),
                                Text(
                                  'Cambiar',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _kCoverVibes.length; i++) ...[
                  StitchFilterPill(
                    label: _kCoverVibes[i].name,
                    dotColor: _kCoverVibes[i].colors.first,
                    selected: _vibeIdx == i,
                    onTap: () => setState(() => _vibeIdx = i),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 2. Core Details Card
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NOMBRE DEL EVENTO',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: StitchColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'Ej: Tech Meetup & Founders Brunch',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dayCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Día',
                          prefixIcon: Icon(Icons.calendar_today_rounded, size: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _monthCtrl,
                        decoration: const InputDecoration(labelText: 'Mes'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _timeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Inicio',
                          prefixIcon: Icon(Icons.schedule_rounded, size: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _endTimeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Fin',
                          prefixIcon: Icon(Icons.schedule_outlined, size: 16),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'MODALIDAD',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: StitchColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Presencial',
                        icon: Icons.location_on_outlined,
                        selected: !_isVirtual,
                        onTap: () => setState(() => _isVirtual = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Virtual / Online',
                        icon: Icons.videocam_outlined,
                        selected: _isVirtual,
                        onTap: () => setState(() => _isVirtual = true),
                      ),
                    ),
                  ],
                ),
                if (!_isVirtual) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _venueCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Venue / Dirección',
                      prefixIcon: Icon(Icons.place_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: OsmVenueMap(
                      latitude: -17.3895,
                      longitude: -66.1568,
                      venueName: _venueCtrl.text.trim(),
                      address: '${_cityCtrl.text.trim()}, ${_countryCtrl.text.trim()}',
                      height: 132,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: const [
                    DropdownMenuItem(value: 'tech', child: Text('Tech & AI')),
                    DropdownMenuItem(value: 'anime', child: Text('Anime & Convención')),
                    DropdownMenuItem(value: 'cine', child: Text('Sala de Cine')),
                    DropdownMenuItem(value: 'evento', child: Text('Salón / Comunidad')),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? 'tech'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción del evento',
                    hintText: 'Cuenta qué vivirán los asistentes...',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Capacidad y Entradas
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.confirmation_number_outlined,
                        size: 18, color: StitchColors.amber),
                    SizedBox(width: 8),
                    Text('Capacidad y Entradas',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aprobación de invitados',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Revisión manual de perfiles previa al acceso'),
                  value: _requireApproval,
                  onChanged: (v) => setState(() => _requireApproval = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _capacityCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Capacidad máx.',
                          suffixText: 'pers.',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 15),
                        decoration: BoxDecoration(
                          color: StitchColors.subtleBg(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StitchColors.border(context)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                              child: Text('Lista de espera',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            ),
                            CircleAvatar(radius: 4, backgroundColor: StitchColors.emerald),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Gratuito',
                        selected: !_isPaid,
                        onTap: () => setState(() => _isPaid = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'De pago',
                        selected: _isPaid,
                        onTap: () => setState(() => _isPaid = true),
                      ),
                    ),
                  ],
                ),
                if (_isPaid) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _priceCtrl,
                    decoration: const InputDecoration(labelText: 'Precio de entrada (Ej: Bs. 45)'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Preguntas de Registro
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.assignment_outlined,
                        size: 18, color: StitchColors.indigoSoft),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Preguntas de Registro',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                    TextButton(
                      onPressed: _addQuestion,
                      child: const Text(
                        '+ Añadir',
                        style: TextStyle(
                            color: StitchColors.amberLight,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _questions.length; i++) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: StitchColors.subtleBg(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.drag_indicator_rounded,
                            size: 16, color: StitchColors.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _questions[i],
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _questions.removeAt(i)),
                          icon: const Icon(Icons.close_rounded, size: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Anfitrión & Vista Previa en vivo
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CharacterAvatar(
                  characterId: user?.avatarCharacter ?? 'kitsune',
                  radius: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user?.globalName ?? 'Anfitrión'} (Tú)',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      Text(
                        'Host principal • ${user?.email ?? 'reamino.app'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const StitchBadge(label: 'Organizador', color: StitchColors.amber),
              ],
            ),
          ),
          const SizedBox(height: 14),
          StitchCard(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(colors: vibe.colors),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_dayCtrl.text} ${_monthCtrl.text.toUpperCase()} • ${_timeCtrl.text}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: StitchColors.amberLight,
                        ),
                      ),
                      Text(
                        _titleCtrl.text.trim().isEmpty
                            ? 'Vista previa en vivo de tu evento'
                            : _titleCtrl.text.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      Text(
                        '${_isVirtual ? 'Sala Virtual' : _venueCtrl.text.trim()} • ${_capacityCtrl.text} cupos',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const PressScale(
                  onTap: null,
                  child: StitchBadge(label: 'En vivo', color: StitchColors.emerald, showDot: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
