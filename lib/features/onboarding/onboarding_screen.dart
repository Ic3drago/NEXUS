import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/press_scale.dart';
import '../../state/app_state.dart';

class _InterestOption {
  const _InterestOption(this.label, this.subtitle, this.icon);
  final String label;
  final String subtitle;
  final IconData icon;
}

class _CityPreset {
  const _CityPreset({
    required this.city,
    required this.country,
    required this.region,
    required this.tag,
  });
  final String city;
  final String country;
  final String region;
  final String tag;
}

const List<_InterestOption> _kInterests = [
  _InterestOption(
    'Anime & Manga',
    'Estrenos, teorías y convenciones',
    Icons.auto_awesome_outlined,
  ),
  _InterestOption(
    'Tecnología & Dev',
    'Flutter, IA, startups y meetups',
    Icons.terminal_rounded,
  ),
  _InterestOption(
    'Arte Digital & OC',
    'Ilustración, diseño y portafolios',
    Icons.brush_outlined,
  ),
  _InterestOption(
    'Música Lo-Fi & OST',
    'Salas de escucha y anisong',
    Icons.headphones_rounded,
  ),
  _InterestOption(
    'Cine & Estrenos',
    'Salas VIP, funciones y reseñas',
    Icons.local_movies_outlined,
  ),
  _InterestOption(
    'Roleplay & Fantasía',
    'Historias colaborativas y lore',
    Icons.shield_outlined,
  ),
  _InterestOption(
    'Videojuegos',
    'Torneos, RPGs e indies',
    Icons.sports_esports_outlined,
  ),
  _InterestOption(
    'Cosplay & Cultura',
    'Eventos, diseño y fotografía',
    Icons.camera_alt_outlined,
  ),
];

const List<_CityPreset> _kCityPresets = [
  _CityPreset(
    city: 'Cochabamba',
    country: 'Bolivia',
    region: 'bolivia',
    tag: 'Eventos, Tech & Cines',
  ),
  _CityPreset(
    city: 'La Paz',
    country: 'Bolivia',
    region: 'bolivia',
    tag: 'Bolivia · Altura',
  ),
  _CityPreset(
    city: 'Santa Cruz',
    country: 'Bolivia',
    region: 'bolivia',
    tag: 'Bolivia · Oriente',
  ),
  _CityPreset(
    city: 'Buenos Aires',
    country: 'Argentina',
    region: 'latam',
    tag: 'Argentina Comic-Con',
  ),
  _CityPreset(
    city: 'Ciudad de México',
    country: 'México',
    region: 'latam',
    tag: 'La Mole & AniMole',
  ),
  _CityPreset(
    city: 'Barcelona',
    country: 'España',
    region: 'global',
    tag: 'Manga Barcelona',
  ),
  _CityPreset(
    city: 'Tokio',
    country: 'Japón',
    region: 'global',
    tag: 'Jump Festa & Akihabara',
  ),
];

const List<String> _kColorSwatches = [
  '#5B5BD6',
  '#0D9488',
  '#E8799B',
  '#D97706',
  '#2563EB',
  '#6366F1',
];

/// Account Onboarding & Preferences Customizer:
/// Step 1: Character Avatar & Accent Color
/// Step 2: Personal Interests (powers global event recommendations)
/// Step 3: Location / City (powers local event suggestions)
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.appState,
    this.isEditing = false,
  });

  final AppState appState;
  final bool isEditing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  bool _saving = false;
  String? _error;

  late String _selectedCharacter;
  late String _selectedColor;
  late Set<String> _selectedInterests;
  late String _city;
  late String _country;
  late String _region;

  late final TextEditingController _cityCtrl;
  late final TextEditingController _countryCtrl;

  @override
  void initState() {
    super.initState();
    final user = widget.appState.currentUser;
    _selectedCharacter = user?.avatarCharacter ?? 'kitsune';
    _selectedColor = user?.avatarColor ?? '#5B5BD6';
    _selectedInterests = {
      if (user != null && user.interests.isNotEmpty)
        ...user.interests
      else ...[
        'Anime & Manga',
        'Tecnología & Dev',
        'Cine & Estrenos',
      ],
    };
    _city = ReIcons.cleanLabel(user?.city ?? '', fallback: 'Cochabamba');
    _country = ReIcons.cleanLabel(user?.country ?? '', fallback: 'Bolivia');
    _region = user?.region ?? 'bolivia';
    _cityCtrl = TextEditingController(text: _city);
    _countryCtrl = TextEditingController(text: _country);
  }

  @override
  void dispose() {
    _cityCtrl.dispose();
    _countryCtrl.dispose();
    super.dispose();
  }

  void _selectPresetCity(_CityPreset preset) {
    setState(() {
      _city = preset.city;
      _country = preset.country;
      _region = preset.region;
      _cityCtrl.text = preset.city;
      _countryCtrl.text = preset.country;
    });
  }

  Future<void> _finish() async {
    final finalCity = ReIcons.cleanLabel(
      _cityCtrl.text,
      fallback: 'Cochabamba',
    );
    final finalCountry = ReIcons.cleanLabel(
      _countryCtrl.text,
      fallback: 'Bolivia',
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.appState.updatePreferences(
        avatarCharacter: _selectedCharacter,
        avatarColor: _selectedColor,
        interests: _selectedInterests.toList(),
        city: finalCity,
        country: finalCountry,
        region: _region,
        onboardingCompleted: true,
        triggerWelcome: !widget.isEditing,
      );
      if (!mounted) return;
      if (widget.isEditing) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Personaje, gustos y ubicación actualizados.'),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = widget.appState.currentUser;
    final stepTitles = const [
      (
        'Elige tu personaje',
        'Tu identidad visual en perfiles, chats y salas en vivo.',
      ),
      (
        'Tus intereses',
        'Usaremos tus gustos para recomendarte comunidades y eventos globales.',
      ),
      (
        'Tu ubicación',
        'Priorizamos eventos cerca de ti y mantenemos búsqueda global activa.',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: widget.isEditing ? const CloseButton() : null,
        title: Text(
          widget.isEditing ? 'Personalizar perfil' : 'Configura tu espacio',
        ),
        actions: [
          if (!widget.isEditing)
            TextButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      await widget.appState.skipOnboarding();
                    },
              child: const Text('Omitir'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Clean 3-segment step progress indicator
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: List.generate(3, (i) {
                  final active = i <= _step;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      height: 4,
                      margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                      decoration: BoxDecoration(
                        color: active
                            ? cs.primary
                            : cs.outlineVariant.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                child: ListView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Text(
                      'PASO ${_step + 1} DE 3',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: cs.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      stepTitles[_step].$1,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stepTitles[_step].$2,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: cs.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: cs.onErrorContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (_step == 0)
                      _buildCharacterStep(
                        cs,
                        ReIcons.cleanLabel(
                          user?.globalName ?? '',
                          fallback: 'Explorer',
                        ),
                        user?.isPremium ?? false,
                      ),
                    if (_step == 1) _buildInterestsStep(cs),
                    if (_step == 2) _buildLocationStep(cs),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    OutlinedButton(
                      onPressed: _saving ? null : () => setState(() => _step--),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Atrás'),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving
                          ? null
                          : () {
                              if (_step == 1 && _selectedInterests.length < 2) {
                                setState(() {
                                  _error = 'Selecciona al menos 2 intereses para personalizar tus recomendaciones.';
                                });
                                return;
                              }
                              setState(() => _error = null);
                              if (_step < 2) {
                                setState(() => _step++);
                              } else {
                                _finish();
                              }
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: _saving
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.onPrimary,
                              ),
                            )
                          : Text(
                              _step < 2
                                  ? 'Continuar'
                                  : widget.isEditing
                                  ? 'Guardar cambios'
                                  : 'Entrar a Nexus',
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterStep(
    ColorScheme cs,
    String displayName,
    bool isPremium,
  ) {
    final activePreset = characterPresetById(_selectedCharacter);
    final brightness = Theme.of(context).brightness;
    final pillAccent = calmAccent(activePreset.accent, brightness: brightness);
    final cardBg = Theme.of(context).cardTheme.color ?? cs.surface;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final tileExtent = (68 * textScale).ceilToDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Hero Preview Card
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              children: [
                AvatarBadge(
                  name: displayName,
                  hexColor: _selectedColor,
                  characterId: _selectedCharacter,
                  isPremium: isPremium,
                  radius: 42,
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: pillAccent.withValues(
                      alpha: brightness == Brightness.light ? 0.10 : 0.14,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: pillAccent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    '${activePreset.name} · ${activePreset.role}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: pillAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: tileExtent,
          ),
          itemCount: kCharacterPresets.length,
          itemBuilder: (_, i) {
            final preset = kCharacterPresets[i];
            final selected = _selectedCharacter == preset.id;
            final tileAccent = calmAccent(preset.accent, brightness: brightness);
            return PressScale(
              onTap: () => setState(() => _selectedCharacter = preset.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? tileAccent.withValues(alpha: 0.12)
                      : cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? tileAccent
                        : cs.outlineVariant.withValues(alpha: 0.6),
                    width: selected ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    CharacterAvatar(characterId: preset.id, radius: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            preset.role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'Color de aura',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: _kColorSwatches.map((hex) {
            final color = parseHexColor(hex);
            final selected = _selectedColor.toLowerCase() == hex.toLowerCase();
            return GestureDetector(
              onTap: () => setState(() => _selectedColor = hex),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: cs.onSurface, width: 2.5)
                      : null,
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: color.computeLuminance() > 0.30
                            ? const Color(0xFF111318)
                            : Colors.white,
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildInterestsStep(ColorScheme cs) {
    final cardBg = Theme.of(context).cardTheme.color ?? cs.surface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_selectedInterests.length} seleccionados · mínimo 2',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: cs.primary,
          ),
        ),
        const SizedBox(height: 12),
        ..._kInterests.map((opt) {
          final selected = _selectedInterests.contains(opt.label);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PressScale(
              onTap: () {
                setState(() {
                  if (selected && _selectedInterests.length > 2) {
                    _selectedInterests.remove(opt.label);
                  } else if (!selected) {
                    _selectedInterests.add(opt.label);
                  }
                  _error = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? cs.primary.withValues(alpha: 0.12)
                      : cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? cs.primary
                        : cs.outlineVariant.withValues(alpha: 0.6),
                    width: selected ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: selected
                            ? cs.primary.withValues(alpha: 0.2)
                            : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        opt.icon,
                        size: 20,
                        color: selected ? cs.primary : cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            opt.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: selected ? cs.primary : cs.outline,
                      size: 21,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildLocationStep(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ciudades destacadas',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _kCityPresets.map((preset) {
            final selected = _city.toLowerCase() == preset.city.toLowerCase();
            return ChoiceChip(
              avatar: Icon(
                preset.region == 'bolivia'
                    ? Icons.location_on_outlined
                    : Icons.public_rounded,
                size: 16,
              ),
              label: Text('${preset.city}, ${preset.country}'),
              selected: selected,
              onSelected: (_) => _selectPresetCity(preset),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        const Text(
          'O escribe tu ciudad',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ciudad',
                  prefixIcon: Icon(Icons.location_city_outlined, size: 19),
                ),
                onChanged: (v) => setState(() => _city = v.trim()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _countryCtrl,
                decoration: const InputDecoration(
                  labelText: 'País',
                  prefixIcon: Icon(Icons.flag_outlined, size: 19),
                ),
                onChanged: (v) {
                  _country = v.trim();
                  final lower = _country.toLowerCase();
                  if (lower.contains('bolivia')) {
                    _region = 'bolivia';
                  } else if (lower.contains('argentina') ||
                      lower.contains('méxico') ||
                      lower.contains('mexico') ||
                      lower.contains('chile') ||
                      lower.contains('perú') ||
                      lower.contains('peru') ||
                      lower.contains('colombia')) {
                    _region = 'latam';
                  } else {
                    _region = 'global';
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.travel_explore_rounded, color: cs.primary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Filtraremos eventos sugeridos cerca de ${ReIcons.cleanLabel(_cityCtrl.text, fallback: 'tu ciudad')} y mantendremos un carrusel de recomendaciones globales según tus gustos.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
