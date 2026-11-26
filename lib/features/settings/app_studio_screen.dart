import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';
import '../billing/premium_checkout_screen.dart';

class _PalettePreset {
  const _PalettePreset(this.name, this.hex, this.proOnly);
  final String name;
  final String hex;
  final bool proOnly;
}

const List<_PalettePreset> _kPalettes = [
  _PalettePreset('Ámbar Nexus', '#F97316', false),
  _PalettePreset('Índigo', '#6366F1', false),
  _PalettePreset('Esmeralda', '#10B981', true),
  _PalettePreset('Sakura', '#EC4899', true),
  _PalettePreset('Oro Real', '#D9A441', true),
  _PalettePreset('Grafito', '#A1A1AA', true),
];

/// "Moldea tu App" — Suscripción Pro Personalization Studio.
/// Lets subscribers reshape accent palette, card geometry, spacing density,
/// startup home tab, distraction-free Focus Mode, and visible modules live.
class AppStudioScreen extends StatefulWidget {
  const AppStudioScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<AppStudioScreen> createState() => _AppStudioScreenState();
}

class _AppStudioScreenState extends State<AppStudioScreen> {
  late AppCustomization _draft;
  late ThemeMode _draftThemeMode;

  @override
  void initState() {
    super.initState();
    _draft = widget.appState.customization;
    _draftThemeMode = widget.appState.themeMode;
  }

  bool get _isPro => widget.appState.currentUser?.isPremium == true;

  bool get _usesProFeature {
    final palette = _kPalettes.firstWhere(
      (p) => p.hex == _draft.accentHex,
      orElse: () => _kPalettes.first,
    );
    return palette.proOnly ||
        _draft.cardRadius != 20.0 ||
        _draft.density != 'balanced' ||
        _draft.startupTab != 0 ||
        !_draft.enableGlow;
  }

  Future<void> _applyChanges() async {
    if (_usesProFeature && !_isPro) {
      final unlocked = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PremiumCheckoutScreen(appState: widget.appState),
        ),
      );
      if (unlocked != true || !mounted) return;
    }
    await widget.appState.setThemeMode(_draftThemeMode);
    await widget.appState.updateCustomization(_draft);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tu diseño personalizado fue aplicado.')),
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _draft = const AppCustomization();
      _draftThemeMode = ThemeMode.dark;
    });
    await widget.appState.setThemeMode(ThemeMode.dark);
    await widget.appState.updateCustomization(const AppCustomization());
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final previewAccent = _draft.accentColor;
    final isDarkPreview = _draftThemeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Moldea tu App',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [
          TextButton(
            onPressed: _resetDefaults,
            child: const Text('Restablecer'),
          ),
        ],
      ),
      bottomNavigationBar: StitchStickyGlassBar(
        child: StitchGlowButton(
          label: (_usesProFeature && !_isPro)
              ? 'Desbloquear y Aplicar con Pro'
              : 'Aplicar Diseño',
          icon: (_usesProFeature && !_isPro)
              ? Icons.workspace_premium_rounded
              : Icons.check_rounded,
          color: previewAccent,
          enableGlow: _draft.enableGlow,
          onPressed: _applyChanges,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 1. Live Interactive Preview Canvas
          Container(
            padding: EdgeInsets.all(_draft.cardPadding),
            decoration: BoxDecoration(
              color: isDarkPreview ? const Color(0xFF0F0F11) : const Color(0xFFF5F6FA),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: previewAccent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: previewAccent,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded,
                          size: 14, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Vista previa en vivo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: isDarkPreview ? Colors.white : const Color(0xFF111318),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StitchBadge(
                      label: _isPro ? 'PRO ACTIVO' : 'MODO PRUEBA',
                      color: _isPro ? StitchColors.emerald : StitchColors.gold,
                    ),
                  ],
                ),
                SizedBox(height: _draft.verticalGap * 0.7),
                Container(
                  padding: EdgeInsets.all(_draft.cardPadding),
                  decoration: BoxDecoration(
                    color: isDarkPreview ? const Color(0xFF18181B) : Colors.white,
                    borderRadius: BorderRadius.circular(_draft.cardRadius),
                    border: Border.all(
                      color: isDarkPreview
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.07),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!_draft.focusMode) ...[
                        StitchBadge(label: 'DESTACADO', color: previewAccent),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        'Anime & Tech Salon',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: isDarkPreview ? Colors.white : const Color(0xFF111318),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Jueves · 19:00 · Cochabamba',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDarkPreview ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 38,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: previewAccent,
                          borderRadius: BorderRadius.circular(
                            (_draft.cardRadius * 0.7).clamp(6, 16),
                          ),
                          boxShadow: _draft.enableGlow
                              ? [
                                  BoxShadow(
                                    color: previewAccent.withValues(alpha: 0.35),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Confirmar asistencia',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // 2. Paleta de Color Global
          const _StudioHeading('1. Paleta y acento', 'Cambia la energía de toda la app'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _kPalettes.map((p) {
              final selected = _draft.accentHex == p.hex;
              final c = parseHexColor(p.hex);
              return PressScale(
                onTap: () => setState(() => _draft = _draft.copyWith(accentHex: p.hex)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? c.withValues(alpha: 0.16) : StitchColors.cardBg(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? c : StitchColors.border(context),
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Text(p.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      if (p.proOnly && !_isPro) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.lock_outline_rounded,
                            size: 13, color: StitchColors.gold),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),

          // 3. Forma, Fondo y Densidad
          const _StudioHeading('2. Forma y comodidad visual', 'Adapta tarjetas y espacios a tu vista'),
          const SizedBox(height: 10),
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fondo visual',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Obsidiana Oscuro',
                        icon: Icons.dark_mode_outlined,
                        selected: _draftThemeMode == ThemeMode.dark,
                        onTap: () => setState(() => _draftThemeMode = ThemeMode.dark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Editorial Claro',
                        icon: Icons.light_mode_outlined,
                        selected: _draftThemeMode == ThemeMode.light,
                        onTap: () => setState(() => _draftThemeMode = ThemeMode.light),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Redondez de tarjetas',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Editorial',
                        selected: _draft.cardRadius == 20.0,
                        onTap: () => setState(() => _draft = _draft.copyWith(cardRadius: 20.0)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Clásica',
                        selected: _draft.cardRadius == 14.0,
                        onTap: () => setState(() => _draft = _draft.copyWith(cardRadius: 14.0)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Afilada',
                        selected: _draft.cardRadius == 6.0,
                        onTap: () => setState(() => _draft = _draft.copyWith(cardRadius: 6.0)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Espaciado y lectura',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Amplio (Zen)',
                        selected: _draft.density == 'zen',
                        onTap: () => setState(() => _draft = _draft.copyWith(density: 'zen')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Normal',
                        selected: _draft.density == 'balanced',
                        onTap: () => setState(() => _draft = _draft.copyWith(density: 'balanced')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StitchFilterPill(
                        label: 'Compacto',
                        selected: _draft.density == 'compact',
                        onTap: () => setState(() => _draft = _draft.copyWith(density: 'compact')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // 4. Moldear Inicio y Distractores
          const _StudioHeading('3. Pantalla inicial y enfoque', 'Decide qué ver y qué ocultar'),
          const SizedBox(height: 10),
          StitchCard(
            radius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Al abrir la app, empezar en:',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    (0, 'Explorar'),
                    (1, 'Mis Eventos'),
                    (2, 'Comunidades'),
                    (3, 'Perfil'),
                  ].map((item) {
                    return StitchFilterPill(
                      label: item.$2,
                      selected: _draft.startupTab == item.$1,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(startupTab: item.$1),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Modo Enfoque (Cero distractores)',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: const Text('Oculta etiquetas secundarias y bloques promocionales'),
                  value: _draft.focusMode,
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(focusMode: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar Salas en Vivo (Voz y Cine)'),
                  subtitle: const Text('Visible en la pestaña de Comunidades'),
                  value: _draft.showLiveStrip,
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(showLiveStrip: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar Comunidades en Explorar'),
                  subtitle: const Text('Agrega tus tribus al final del feed de eventos'),
                  value: _draft.showCommunitiesInExplore,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(showCommunitiesInExplore: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Brillo suave en botones principales'),
                  subtitle: const Text('Desactívalo para un estilo minimalista plano'),
                  value: _draft.enableGlow,
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(enableGlow: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioHeading extends StatelessWidget {
  const _StudioHeading(this.title, this.subtitle);
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
