import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';

/// Stitch Screen #14: Crear Tribu & Comunidad Privada (Full-Screen Social Architecture Studio)
class CreateTribeScreen extends StatefulWidget {
  const CreateTribeScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<CreateTribeScreen> createState() => _CreateTribeScreenState();
}

class _CreateTribeScreenState extends State<CreateTribeScreen> {
  final _nameCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _welcomeCtrl = TextEditingController(
    text: '¡Bienvenid@ a la mesa! Preséntate en #general y revisa los próximos eventos.',
  );

  String _category = 'Anime y Manga';
  String _selectedIconKey = 'torii';
  String _selectedColor = '#F97316';
  String _privacyMode = 'application'; // 'application' | 'open' | 'stealth'
  String _economyMode = 'free'; // 'free' | 'sub' | 'poap'
  bool _geofenceLocal = true;
  bool _modVoice = true;
  bool _modCinema = true;
  bool _modEvents = true;
  bool _modForums = false;
  bool _agreed = true;
  bool _saving = false;

  final Set<String> _tags = {'#Anime', '#Tech'};
  static const _swatches = ['#F97316', '#6366F1', '#D9A441', '#10B981', '#E8799B'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _tagCtrl.dispose();
    _descCtrl.dispose();
    _welcomeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe un nombre de al menos 3 caracteres.')),
      );
      return;
    }
    if (!_agreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Acepta el acuerdo de convivencia para continuar.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.appState.createCommunity(
        name: _nameCtrl.text.trim(),
        tagline: _tagCtrl.text.trim().isNotEmpty
            ? _tagCtrl.text.trim()
            : 'Comunidad curada en Re:Amino',
        description: _descCtrl.text.trim(),
        category: _category,
        primaryColor: _selectedColor,
        accentColor: _selectedColor,
        iconEmoji: _selectedIconKey,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tribu lanzada. Ya tienes acceso al Panel ACM.')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = parseHexColor(_selectedColor);
    final rawName = _nameCtrl.text.trim();
    final slug = (rawName.isEmpty ? 'mi-tribu' : rawName)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
        title: const Text('Crear Tribu',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Crear',
              expand: false,
              height: 36,
              busy: _saving,
              onPressed: _submit,
            ),
          ),
        ],
      ),
      bottomNavigationBar: StitchStickyGlassBar(
        child: StitchGlowButton(
          label: 'Lanzar Tribu en Re:Amino',
          icon: Icons.local_fire_department_rounded,
          busy: _saving,
          onPressed: _submit,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
        children: [
          // Progress Bar
          const Row(
            children: [
              Text(
                'PASO 1 DE 2 • ARQUITECTURA SOCIAL',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: StitchColors.amberLight,
                ),
              ),
              Spacer(),
              Text(
                '90% Completado',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: StitchColors.amberLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: 0.9,
              minHeight: 5,
              backgroundColor: StitchColors.subtleBg(context),
              color: StitchColors.amber,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Funda tu espacio exclusivo',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4),
          ),
          const SizedBox(height: 4),
          Text(
            'Elige la identidad y la energía para tus eventos, salas de voz y experiencias comunitarias.',
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),

          // Luminous Cover Preview Card
          Container(
            height: 158,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.55),
                  const Color(0xFF18181B),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Portada luminosa',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    CommunityMark(iconKey: _selectedIconKey, color: accent, size: 54),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rawName.isEmpty ? 'Nombre de tu Tribu' : rawName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            'reamino.app/tribu/$slug',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: StitchColors.amberLight,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 1. Identidad & Enlace Único
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.badge_outlined, size: 17, color: StitchColors.amber),
                    SizedBox(width: 8),
                    Text('Identidad & Enlace Único',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nameCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la Tribu',
                    hintText: 'Ej: Design Systems Lab LATAM',
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: StitchColors.subtleBg(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: StitchColors.border(context)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'reamino.app/tribu/$slug',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const StitchBadge(
                        label: 'Disponible',
                        color: StitchColors.emerald,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Manifiesto o propósito',
                    hintText: '¿Qué une a los miembros de esta tribu?',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Categoría principal'),
                  items: const [
                    DropdownMenuItem(value: 'Anime y Manga', child: Text('Anime y Manga')),
                    DropdownMenuItem(value: 'Arte y Diseño', child: Text('Arte y Diseño')),
                    DropdownMenuItem(value: 'Tecnología', child: Text('Tecnología')),
                    DropdownMenuItem(value: 'Videojuegos', child: Text('Videojuegos')),
                    DropdownMenuItem(value: 'Roleplay', child: Text('Roleplay')),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    '#Anime',
                    '#Design',
                    '#Tech',
                    '#CineClub',
                    '#Indie',
                    '#Gaming',
                  ].map((tag) {
                    final sel = _tags.contains(tag);
                    return StitchFilterPill(
                      label: tag,
                      selected: sel,
                      onTap: () => setState(() {
                        if (sel) {
                          _tags.remove(tag);
                        } else {
                          _tags.add(tag);
                        }
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ReIcons.communityIcons
                      .map(
                        (item) => StitchFilterPill(
                          label: item.label,
                          icon: item.icon,
                          selected: _selectedIconKey == item.id,
                          onTap: () => setState(() => _selectedIconKey = item.id),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Acento:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    for (final hex in _swatches)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedColor = hex),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: parseHexColor(hex),
                              shape: BoxShape.circle,
                              border: _selectedColor == hex
                                  ? Border.all(color: Colors.white, width: 2.5)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Privacidad & Protocolo de Acceso
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 17, color: StitchColors.amber),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Privacidad & Protocolo de Acceso',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                    Text('PASO CLAVE',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: StitchColors.amberLight)),
                  ],
                ),
                const SizedBox(height: 12),
                _PrivacyOptionCard(
                  icon: Icons.how_to_reg_rounded,
                  title: 'Con Postulación & Filtro',
                  badge: 'Recomendado',
                  subtitle: 'Los solicitantes responden 1-2 preguntas antes de recibir su pase.',
                  selected: _privacyMode == 'application',
                  onTap: () => setState(() => _privacyMode = 'application'),
                ),
                const SizedBox(height: 8),
                _PrivacyOptionCard(
                  icon: Icons.public_rounded,
                  title: 'Abierta & Pública',
                  subtitle: 'Indexable en el radar global. Cualquier miembro puede sumarse.',
                  selected: _privacyMode == 'open',
                  onTap: () => setState(() => _privacyMode = 'open'),
                ),
                const SizedBox(height: 8),
                _PrivacyOptionCard(
                  icon: Icons.visibility_off_outlined,
                  title: 'Oculta & Stealth',
                  subtitle: 'Solo por invitación directa con enlace o token privado.',
                  selected: _privacyMode == 'stealth',
                  onTap: () => setState(() => _privacyMode = 'stealth'),
                ),
                const Divider(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Geocerca Local (Ciudad)',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: const Text('Prioriza creadores situados a menos de 45 km'),
                  value: _geofenceLocal,
                  onChanged: (v) => setState(() => _geofenceLocal = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Módulos Activos de la Tribu
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Módulos Activos de la Tribu',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Salas de Voz 24/7 & Soundboard'),
                  subtitle: const Text('Audio stages y cola de micro abierto'),
                  value: _modVoice,
                  onChanged: (v) => setState(() => _modVoice = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cine Comunitario & Watch Parties'),
                  subtitle: const Text('Proyecciones sincronizadas y chat en vivo'),
                  value: _modCinema,
                  onChanged: (v) => setState(() => _modCinema = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Eventos Presenciales & Tótem QR'),
                  subtitle: const Text('Pases digitales con check-in rápido'),
                  value: _modEvents,
                  onChanged: (v) => setState(() => _modEvents = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Foros Temáticos & Wikis'),
                  subtitle: const Text('Tablero social con insignias de reputación'),
                  value: _modForums,
                  onChanged: (v) => setState(() => _modForums = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Membresía & Economía
          Row(
            children: [
              _EconomyTile(
                icon: Icons.eco_outlined,
                title: 'Libre',
                subtitle: '100% Gratuito',
                color: StitchColors.emerald,
                selected: _economyMode == 'free',
                onTap: () => setState(() => _economyMode = 'free'),
              ),
              const SizedBox(width: 8),
              _EconomyTile(
                icon: Icons.credit_card_rounded,
                title: 'Suscripción',
                subtitle: 'VIP Fan Club',
                color: StitchColors.gold,
                selected: _economyMode == 'sub',
                onTap: () => setState(() => _economyMode = 'sub'),
              ),
              const SizedBox(width: 8),
              _EconomyTile(
                icon: Icons.diamond_outlined,
                title: 'POAP / Pase',
                subtitle: 'Insignia Exclusiva',
                color: StitchColors.indigoSoft,
                selected: _economyMode == 'poap',
                onTap: () => setState(() => _economyMode = 'poap'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 5. Bienvenida & Acuerdo
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _welcomeCtrl,
                  decoration: const InputDecoration(labelText: 'Mensaje automático de bienvenida'),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: StitchColors.amber,
                  value: _agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? true),
                  title: const Text(
                    'Acepto cultivar un ambiente seguro, curar con respeto y seguir las guías comunitarias.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyOptionCard extends StatelessWidget {
  const _PrivacyOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? StitchColors.amber.withValues(alpha: 0.12)
              : StitchColors.subtleBg(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? StitchColors.amber : StitchColors.border(context),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: selected ? StitchColors.amber : cs.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        StitchBadge(label: badge!, color: StitchColors.amber, solid: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? StitchColors.amber : cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _EconomyTile extends StatelessWidget {
  const _EconomyTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: PressScale(
        onTap: onTap,
        child: StitchCard(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          borderColor: selected ? color : null,
          child: Column(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
