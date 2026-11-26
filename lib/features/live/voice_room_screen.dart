import 'package:material_ui/material_ui.dart';

import '../../core/widgets/character_avatar.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';

class _SoundPad {
  const _SoundPad(
    this.id,
    this.indexLabel,
    this.label,
    this.category,
    this.tag,
    this.shortcut,
    this.icon,
    this.accent,
  );
  final String id;
  final String indexLabel;
  final String label;
  final String category;
  final String tag;
  final String shortcut;
  final IconData icon;
  final Color accent;
}

const List<_SoundPad> _kSoundPads = [
  _SoundPad('clap', '#1 • 2.4s', 'Aplausos + Ovación', 'Reacciones', 'Reacción', 'T',
      Icons.celebration_rounded, StitchColors.amber),
  _SoundPad('drum', '#2 • 1.6s', 'Rimshot / Redoble', 'Reacciones', 'Reacción', 'R',
      Icons.music_note_rounded, StitchColors.gold),
  _SoundPad('spark', '#3 • 3.1s', 'Chan Chan Drama', 'Reacciones', 'Drama', 'D',
      Icons.bolt_rounded, StitchColors.amberLight),
  _SoundPad('bell', '#4 • 0.8s', 'Campana Acierto', 'Moderación', 'Acierto', 'C',
      Icons.notifications_active_rounded, StitchColors.emerald),
  _SoundPad('rain', 'LOOP • Fondo', 'Cyberpunk Rain', 'Vibes & Ambientes', 'Ambiente', 'L',
      Icons.water_drop_rounded, StitchColors.indigoSoft),
  _SoundPad('gong', '#6 • 2.0s', 'Gong 30s Turno', 'Moderación', 'Stage Host', 'G',
      Icons.timer_rounded, StitchColors.rose),
  _SoundPad('voice', 'AI Cloned • 1.9s', 'Voz Neuronal', 'Reacciones', 'Voz IA', 'W',
      Icons.smart_toy_rounded, StitchColors.indigo),
  _SoundPad('lofi', 'LOOP • Pad', 'Lo-Fi Deep Focus', 'Vibes & Ambientes', 'Foco', 'F',
      Icons.graphic_eq_rounded, StitchColors.gold),
];

/// Stitch Screen #11: Soundboard & Efectos de Voz
class SoundboardSheet extends StatefulWidget {
  const SoundboardSheet({
    super.key,
    required this.onTriggerEffect,
  });

  final void Function(String label) onTriggerEffect;

  @override
  State<SoundboardSheet> createState() => _SoundboardSheetState();
}

class _SoundboardSheetState extends State<SoundboardSheet> {
  String _category = 'Reacciones';
  String _mode = 'Speakers';
  bool _mutedFx = false;
  double _gain = 0.78;
  String _playingId = 'clap';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filtered = _category == 'Todas'
        ? _kSoundPads
        : _kSoundPads.where((p) => p.category == _category).toList();
    final activePad = _kSoundPads.firstWhere(
      (p) => p.id == _playingId,
      orElse: () => _kSoundPads.first,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Soundboard en Vivo',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                              letterSpacing: -0.2,
                            ),
                          ),
                          SizedBox(width: 8),
                          StitchBadge(
                            label: 'ON AIR',
                            color: StitchColors.amber,
                            showDot: true,
                          ),
                        ],
                      ),
                      Text(
                        'Sala: Voice Lounge • Audio HD',
                        style: TextStyle(fontSize: 11.5, color: StitchColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Mode Bar + Mute FX
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: StitchColors.subtleBg(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: StitchColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        _ModeBtn(
                          label: 'Speakers',
                          selected: _mode == 'Speakers',
                          onTap: () => setState(() => _mode = 'Speakers'),
                        ),
                        _ModeBtn(
                          label: 'DJ / Host',
                          selected: _mode == 'DJ / Host',
                          onTap: () => setState(() => _mode = 'DJ / Host'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PressScale(
                  onTap: () => setState(() => _mutedFx = !_mutedFx),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _mutedFx
                          ? StitchColors.rose
                          : StitchColors.rose.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: StitchColors.rose.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _mutedFx ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'Mute FX',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Ganancia Master FX
            StitchCard(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.volume_up_outlined,
                          size: 16, color: StitchColors.amberLight),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Ganancia Master FX',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${(_gain * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: StitchColors.amberLight,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 5,
                      activeTrackColor: StitchColors.amber,
                      thumbColor: Colors.white,
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: Slider(
                      value: _gain,
                      onChanged: (v) => setState(() => _gain = v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Now Playing Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    StitchColors.amber.withValues(alpha: 0.24),
                    StitchColors.cardBg(context),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: StitchColors.amber.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: StitchColors.amber,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(activePad.icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _mutedFx ? 'FX EN SILENCIO' : 'TRANSMITIENDO • 0:01 / 0:03',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: StitchColors.amberLight,
                          ),
                        ),
                        Text(
                          activePad.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const _AudioWaveBars(color: StitchColors.amberLight, height: 22),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Category Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cat in const [
                    'Reacciones',
                    'Vibes & Ambientes',
                    'Moderación',
                    'Todas'
                  ]) ...[
                    StitchFilterPill(
                      label: cat,
                      selected: _category == cat,
                      onTap: () => setState(() => _category = cat),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2-column Interactive Pad Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.52,
              ),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final pad = filtered[i];
                final active = _playingId == pad.id;
                return PressScale(
                  onTap: () {
                    setState(() => _playingId = pad.id);
                    if (!_mutedFx) widget.onTriggerEffect(pad.label);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: active
                          ? LinearGradient(
                              colors: [
                                pad.accent.withValues(alpha: 0.28),
                                StitchColors.cardBg(context),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: active ? null : StitchColors.cardBg(context),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: active ? pad.accent : StitchColors.border(context),
                        width: active ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: pad.accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(pad.icon, size: 18, color: pad.accent),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                pad.indexLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (active)
                              const StitchBadge(
                                label: 'LIVE',
                                color: StitchColors.amber,
                                solid: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          pad.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                active ? 'Reproduciendo' : pad.tag,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: active
                                      ? StitchColors.amberLight
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: StitchColors.subtleBg(context),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                pad.shortcut,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),

            // Biblioteca de la Tribu
            StitchCard(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.library_music_outlined,
                          size: 18, color: StitchColors.amberLight),
                      SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Biblioteca de la Tribu',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            Text(
                              '+25 clips curados por la comunidad',
                              style: TextStyle(fontSize: 11.5, color: StitchColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      StitchBadge(label: 'v2.4', color: StitchColors.indigoSoft),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      widget.onTriggerEffect('Clip de Tribu grabado (3s)');
                    },
                    icon: const Icon(Icons.mic_none_rounded,
                        size: 17, color: StitchColors.amberLight),
                    label: const Text('Grabar Clip (3s máx)'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stitch Screen #4: Sala de Voz en Vivo (Voice Lounge)
class VoiceRoomScreen extends StatefulWidget {
  const VoiceRoomScreen({
    super.key,
    required this.appState,
    this.communityName = 'AI BUILDERS & TRIBU RE:AMINO',
    this.roomTitle = 'Voice Lounge: Debatiendo Eventos, Anime & Tech 2026',
  });

  final AppState appState;
  final String communityName;
  final String roomTitle;

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  bool _micActive = true;
  bool _handRaised = false;
  String? _lastSignal;

  void _triggerSignal(String label) {
    setState(() => _lastSignal = label);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Efecto en sala: $label'),
        duration: const Duration(milliseconds: 1100),
      ),
    );
  }

  void _openSoundboard() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SoundboardSheet(onTriggerEffect: _triggerSignal),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = widget.appState.currentUser;

    final speakers = [
      (me?.globalName ?? 'Sofía R.', 'Host Principal', me?.avatarCharacter ?? 'kitsune', 'HOST', true, StitchColors.amber),
      ('Valentina T.', 'Lead Curadora', 'samurai', 'CORE TECH', true, StitchColors.indigo),
      ('Carlos M.', 'Co-Host Comunidad', 'mecha', 'SPEAKER', false, StitchColors.textMuted),
      ('Diego P.', 'Invitado Especial', 'astro', 'SPEAKER', false, StitchColors.textMuted),
    ];

    const listeners = [
      ('Camila L.', 'Amigo', 'fox'),
      ('Martín V.', 'Miembro', 'cyber'),
      ('Nico F.', 'Amigo', 'neko'),
      ('Lucía B.', 'Miembro', 'mage'),
      ('Pablo S.', 'Miembro', 'ninja'),
      ('Ana M.', 'VIP Club', 'kitsune'),
      ('Joaquín R.', 'Miembro', 'mecha'),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
        ),
        title: const StitchBadge(
          label: 'EN VIVO',
          color: StitchColors.amber,
          showDot: true,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                side: BorderSide(color: StitchColors.rose.withValues(alpha: 0.4)),
              ),
              icon: const Icon(Icons.logout_rounded, size: 15, color: StitchColors.rose),
              label: const Text(
                'Salir en silencio',
                style: TextStyle(fontSize: 12, color: StitchColors.rose),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              Row(
                children: [
                  const Icon(Icons.groups_rounded, size: 14, color: StitchColors.amberLight),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${widget.communityName.toUpperCase()} • Salón Principal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: StitchColors.amberLight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.roomTitle,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const CircleAvatar(radius: 3.5, backgroundColor: StitchColors.amber),
                  const SizedBox(width: 6),
                  const Text('4 hablando', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 12),
                  Icon(Icons.headphones_rounded, size: 14, color: cs.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text('42 escuchando', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  const SizedBox(width: 12),
                  Icon(Icons.lock_open_rounded, size: 14, color: cs.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text('Pública', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
              if (_lastSignal != null) ...[
                const SizedBox(height: 10),
                StitchBadge(
                  label: 'Último FX: $_lastSignal',
                  color: StitchColors.amber,
                  icon: Icons.graphic_eq_rounded,
                ),
              ],
              const SizedBox(height: 18),

              // Section: En el Escenario
              const Row(
                children: [
                  Text(
                    'EN EL ESCENARIO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: StitchColors.textMuted,
                    ),
                  ),
                  SizedBox(width: 8),
                  StitchBadge(label: '4', color: StitchColors.textMuted),
                  Spacer(),
                  Text(
                    '• Transmisión HD',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.amberLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 2x2 Glowing Speaker Stage Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.88,
                ),
                itemCount: speakers.length,
                itemBuilder: (_, i) {
                  final sp = speakers[i];
                  final speaking = sp.$5 && (i != 0 || _micActive);
                  return StitchCard(
                    radius: 22,
                    glowColor: speaking ? StitchColors.amber : null,
                    borderColor: speaking
                        ? StitchColors.amber.withValues(alpha: 0.45)
                        : null,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: speaking
                                      ? StitchColors.amber
                                      : StitchColors.border(context),
                                  width: speaking ? 2.4 : 1.2,
                                ),
                              ),
                              child: CharacterAvatar(characterId: sp.$3, radius: 32),
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: speaking
                                      ? StitchColors.amber
                                      : StitchColors.overlay,
                                  border: Border.all(
                                    color: StitchColors.cardBg(context),
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  speaking ? Icons.mic_rounded : Icons.mic_off_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          sp.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          sp.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        if (speaking)
                          const _AudioWaveBars(color: StitchColors.amber, height: 14)
                        else
                          const SizedBox(height: 14),
                        const SizedBox(height: 8),
                        StitchBadge(label: sp.$4, color: sp.$6),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Raised Hand Queue Card
              StitchCard(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.front_hand_rounded,
                            size: 16, color: StitchColors.amber),
                        const SizedBox(width: 8),
                        const Text(
                          'PIDIENDO LA PALABRA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(width: 8),
                        StitchBadge(
                          label: '${_handRaised ? 4 : 3}',
                          color: StitchColors.amber,
                        ),
                        const Spacer(),
                        const Text(
                          'Gestionar turno',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: StitchColors.amberLight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (_handRaised && me != null)
                          _HandAvatar(name: 'Tú', charId: me.avatarCharacter, mins: 'Ahora'),
                        const _HandAvatar(name: 'Elena K.', charId: 'kitsune', mins: 'Hace 1m'),
                        const _HandAvatar(name: 'Andrés G.', charId: 'samurai', mins: 'Hace 3m'),
                        if (!_handRaised)
                          const _HandAvatar(name: 'Kenji N.', charId: 'mecha', mins: 'Hace 4m'),
                        Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: StitchColors.subtleBg(context),
                                shape: BoxShape.circle,
                                border: Border.all(color: StitchColors.border(context)),
                              ),
                              child: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                            ),
                            const SizedBox(height: 4),
                            const Text('Invitar', style: TextStyle(fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Oyentes en la sala
              const Row(
                children: [
                  Text(
                    'OYENTES EN LA SALA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: StitchColors.textMuted,
                    ),
                  ),
                  SizedBox(width: 8),
                  StitchBadge(label: '38', color: StitchColors.textMuted),
                ],
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.78,
                ),
                itemCount: listeners.length + 1,
                itemBuilder: (_, i) {
                  if (i == listeners.length) {
                    return Column(
                      children: [
                        CircleAvatar(
                          radius: 23,
                          backgroundColor: StitchColors.subtleBg(context),
                          child: const Text(
                            '+31',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: StitchColors.amberLight,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('Ver todos', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    );
                  }
                  final item = listeners[i];
                  return Column(
                    children: [
                      CharacterAvatar(characterId: item.$3, radius: 23),
                      const SizedBox(height: 4),
                      Text(
                        item.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        item.$2,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          color: item.$2 == 'VIP Club'
                              ? StitchColors.indigoSoft
                              : item.$2 == 'Amigo'
                                  ? StitchColors.amberLight
                                  : cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),

              // Quick Reactions Pill
              StitchCard(
                radius: 999,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Reaccionar:',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    for (final r in const [
                      (Icons.local_fire_department_rounded, StitchColors.amber, 'Fuego'),
                      (Icons.celebration_rounded, StitchColors.gold, 'Aplausos'),
                      (Icons.lightbulb_rounded, StitchColors.amberLight, 'Gran idea'),
                      (Icons.rocket_launch_rounded, StitchColors.indigoSoft, 'Hype'),
                      (Icons.favorite_rounded, StitchColors.rose, 'Me encanta'),
                    ])
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _triggerSignal(r.$3),
                        icon: Icon(r.$1, color: r.$2, size: 20),
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Stitch Floating Glass Voice Control Dock with Centered Glowing EN VIVO Mic
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xEC18181B),
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Levantar mano',
                      onPressed: () => setState(() => _handRaised = !_handRaised),
                      style: IconButton.styleFrom(
                        backgroundColor: _handRaised
                            ? StitchColors.amber.withValues(alpha: 0.24)
                            : StitchColors.subtleBg(context),
                      ),
                      icon: Icon(
                        _handRaised ? Icons.front_hand_rounded : Icons.front_hand_outlined,
                        color: _handRaised ? StitchColors.amber : Colors.white,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Soundboard',
                      onPressed: _openSoundboard,
                      style: IconButton.styleFrom(backgroundColor: StitchColors.subtleBg(context)),
                      icon: const Icon(Icons.graphic_eq_rounded, color: StitchColors.amberLight),
                    ),
                    PressScale(
                      onTap: () => setState(() => _micActive = !_micActive),
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: _micActive
                              ? const LinearGradient(
                                  colors: [StitchColors.amber, Color(0xFFEA580C)],
                                )
                              : null,
                          color: _micActive ? null : StitchColors.overlay,
                          boxShadow: _micActive
                              ? [
                                  BoxShadow(
                                    color: StitchColors.amber.withValues(alpha: 0.5),
                                    blurRadius: 20,
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _micActive ? Icons.mic_rounded : Icons.mic_off_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                            Text(
                              _micActive ? 'EN VIVO' : 'MUTE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Chat de sala',
                      onPressed: () => _triggerSignal('Chat de sala activo'),
                      style: IconButton.styleFrom(backgroundColor: StitchColors.subtleBg(context)),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Salir en silencio',
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(backgroundColor: StitchColors.subtleBg(context)),
                      icon: const Icon(Icons.call_end_rounded, color: StitchColors.rose),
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

class _ModeBtn extends StatelessWidget {
  const _ModeBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? StitchColors.overlay : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _HandAvatar extends StatelessWidget {
  const _HandAvatar({
    required this.name,
    required this.charId,
    required this.mins,
  });

  final String name;
  final String charId;
  final String mins;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            CharacterAvatar(characterId: charId, radius: 22),
            const Positioned(
              right: -2,
              top: -2,
              child: CircleAvatar(
                radius: 9,
                backgroundColor: StitchColors.amber,
                child: Icon(Icons.front_hand_rounded, size: 11, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        Text(mins, style: const TextStyle(fontSize: 9.5, color: StitchColors.amberLight)),
      ],
    );
  }
}

class _AudioWaveBars extends StatelessWidget {
  const _AudioWaveBars({required this.color, this.height = 16});

  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ratios = [0.45, 0.9, 0.65, 1.0, 0.5];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final r in ratios)
          Container(
            width: 3,
            height: height * r,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
