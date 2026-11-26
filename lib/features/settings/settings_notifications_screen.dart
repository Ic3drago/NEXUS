import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';
import '../onboarding/onboarding_screen.dart';
import 'app_studio_screen.dart';
import 'integrations_keys_screen.dart';

/// Stitch Screen #10: Ajustes y Notificaciones
class SettingsNotificationsScreen extends StatefulWidget {
  const SettingsNotificationsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<SettingsNotificationsScreen> createState() =>
      _SettingsNotificationsScreenState();
}

class _SettingsNotificationsScreenState
    extends State<SettingsNotificationsScreen> {
  bool _pauseAll = false;
  String _pauseDuration = '2h'; // '1h' | '2h' | 'tomorrow'
  bool _liveVoiceAlerts = true;
  bool _flashEvents = true;
  bool _chatMentions = true;
  bool _nearbyGeofence = true;

  bool _joinMuted = true;
  bool _aiNoiseCancel = true;
  double _soundboardVol = 0.8;
  bool _autoPlayWatchParty = true;

  bool _autoCheckinProximity = true;
  bool _showVenuePresence = true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = widget.appState.currentUser!;
    final handle = '@${user.globalName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Ajustes y Notificaciones',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
        children: [
          // 1. Identity Header Card + 3-stat bar
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    AvatarBadge(
                      name: user.globalName,
                      hexColor: user.avatarColor,
                      characterId: user.avatarCharacter,
                      isPremium: user.isPremium,
                      frameId: user.equippedFrameId,
                      radius: 26,
                    ),
                    const SizedBox(width: 12),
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
                                      fontWeight: FontWeight.w800, fontSize: 15.5),
                                ),
                              ),
                              const SizedBox(width: 6),
                              StitchBadge(
                                label: user.isPremium ? 'NEXUS PRO' : 'EXPLORADOR',
                                color: StitchColors.gold,
                              ),
                            ],
                          ),
                          Text(handle,
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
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
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('Gestionar ID', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: StitchColors.subtleBg(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const _MiniStat(value: '12 POAPs', label: 'COLECCIONADOS'),
                      _MiniStat(value: '${user.coinBalance}', label: 'KARMA / COINS'),
                      _MiniStat(
                        value: '${widget.appState.myCommunities.length} Tribus',
                        label: 'ACTIVAS',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Integraciones y API Keys (Configuración / Desarrollador)
          StitchCard(
            radius: 20,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.vpn_key_outlined,
                    color: StitchColors.accent(context),
                  ),
                  title: const Text(
                    'Integraciones y API Keys',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Credenciales de conexión y llaves de desarrollador',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const IntegrationsKeysScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.workspace_premium_rounded,
                    color: StitchColors.gold,
                  ),
                  title: const Text(
                    'Simular cuenta Premium (Pruebas)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Activa descargas offline de música y funciones Pro para probar',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: widget.appState.isPremiumActive,
                  onChanged: (v) async {
                    await widget.appState.toggleDemoPremium(v);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 2. Notificaciones y Alertas
          const _SectionHeader(
            icon: Icons.notifications_active_outlined,
            title: 'Notificaciones y Alertas',
            tag: 'COMUNIDAD',
          ),
          const SizedBox(height: 8),
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pausar todas las notificaciones',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('Modo Deep Work & Concentración'),
                  value: _pauseAll,
                  onChanged: (v) => setState(() => _pauseAll = v),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 15, color: cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text('Temporizador de Pausa',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                    for (final opt in const [('1h', '1h'), ('2h', '2h'), ('tomorrow', 'Mañana')]) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: StitchFilterPill(
                          label: opt.$2,
                          selected: _pauseDuration == opt.$1,
                          onTap: () => setState(() => _pauseDuration = opt.$1),
                        ),
                      ),
                    ],
                  ],
                ),
                const Divider(height: 22),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Salas de Voz en Vivo'),
                  subtitle: const Text('Avisar cuando hosts abran espacio'),
                  value: _liveVoiceAlerts,
                  onChanged: (v) => setState(() => _liveVoiceAlerts = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Eventos Relámpago y RSVPs'),
                  subtitle: const Text('Cupos limitados y aperturas inmediatas'),
                  value: _flashEvents,
                  onChanged: (v) => setState(() => _flashEvents = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Menciones y Respuestas en Chat'),
                  subtitle: const Text('Hilos de debate y timestamps en cine'),
                  value: _chatMentions,
                  onChanged: (v) => setState(() => _chatMentions = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Eventos Presenciales Cercanos'),
                  subtitle: const Text('Alertas por geolocalización (< 3 km)'),
                  value: _nearbyGeofence,
                  onChanged: (v) => setState(() => _nearbyGeofence = v),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: StitchColors.subtleBg(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CANALES DE ENTREGA HABILITADOS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: StitchColors.textMuted,
                        ),
                      ),
                      SizedBox(height: 8),
                      _ChannelRow(
                          icon: Icons.smartphone_rounded,
                          label: 'Notificaciones Push',
                          status: 'Activo',
                          color: StitchColors.emerald),
                      SizedBox(height: 6),
                      _ChannelRow(
                          icon: Icons.calendar_today_rounded,
                          label: 'iCal / Google Calendar Sync',
                          status: 'Conectado',
                          color: StitchColors.indigoSoft),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3. Salas de Audio, Cine & Live
          const _SectionHeader(
            icon: Icons.surround_sound_outlined,
            title: 'Salas de Audio, Cine & Live',
            tag: 'EXPERIENCIA',
          ),
          const SizedBox(height: 8),
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Entrar en Silencio por Defecto'),
                  subtitle: const Text('Unirse con el micrófono desactivado'),
                  value: _joinMuted,
                  onChanged: (v) => setState(() => _joinMuted = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Supresión de Ruido IA (CRISP)'),
                  subtitle: const Text('Aislamiento acústico en tiempo real'),
                  value: _aiNoiseCancel,
                  onChanged: (v) => setState(() => _aiNoiseCancel = v),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Efectos de Audio del Soundboard',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    ),
                    Text(
                      '${(_soundboardVol * 100).round()}%',
                      style: const TextStyle(
                        color: StitchColors.amberLight,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _soundboardVol,
                  activeColor: StitchColors.amber,
                  onChanged: (v) => setState(() => _soundboardVol = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-play en Watch Parties'),
                  subtitle: const Text('Sincronizar stream de cine al conectarse'),
                  value: _autoPlayWatchParty,
                  onChanged: (v) => setState(() => _autoPlayWatchParty = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 4. Privacidad & Presencia
          const _SectionHeader(
            icon: Icons.location_searching_rounded,
            title: 'Privacidad & Presencia',
            tag: 'GEOFENCE',
          ),
          const SizedBox(height: 8),
          StitchCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Check-in Automático de Proximidad'),
                  subtitle: const Text('Autovalidación en tótems BLE / NFC'),
                  value: _autoCheckinProximity,
                  onChanged: (v) => setState(() => _autoCheckinProximity = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar Presencia en Venue'),
                  subtitle: const Text('Aparecer en el radar de amigos del evento'),
                  value: _showVenuePresence,
                  onChanged: (v) => setState(() => _showVenuePresence = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 5. Preferencias del Sistema
          const _SectionHeader(
            icon: Icons.tune_rounded,
            title: 'Preferencias del Sistema',
            tag: 'AJUSTES',
          ),
          const SizedBox(height: 8),
          StitchCard(
            radius: 22,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.palette_outlined,
                      color: StitchColors.accent(context)),
                  title: const Text('Moldea tu App (Estudio Pro)'),
                  subtitle: const Text('Colores, redondez, inicio y Modo Enfoque'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AppStudioScreen(appState: widget.appState),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.school_outlined,
                      color: StitchColors.indigoSoft),
                  title: const Text('Repetir guía interactiva (Coach Marks)'),
                  subtitle: const Text('Vuelve a mostrar el recorrido con opción de omitir'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await widget.appState.replayCoachMarks();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.dark_mode_outlined, color: StitchColors.amberLight),
                  title: const Text('Tema Visual'),
                  subtitle: Text(
                    widget.appState.themeMode == ThemeMode.dark
                        ? 'Dark Luma (Luminescent Glow)'
                        : 'Light Editorial',
                  ),
                  trailing: Switch(
                    value: widget.appState.themeMode == ThemeMode.dark,
                    onChanged: (_) async {
                      await widget.appState.toggleThemeMode();
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.dns_outlined, color: StitchColors.indigoSoft),
                  title: const Text('Servidor Backend'),
                  subtitle: Text(widget.appState.api.baseUrl),
                  trailing: const StitchBadge(label: 'Online', color: StitchColors.emerald),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Logout Button
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              widget.appState.logout();
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              side: BorderSide(color: StitchColors.rose.withValues(alpha: 0.4)),
              foregroundColor: StitchColors.rose,
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Cerrar Sesión'),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Re:Amino Luma Edition • v2.4.1',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.tag,
  });

  final IconData icon;
  final String title;
  final String tag;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: StitchColors.amber),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        Text(
          tag,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: StitchColors.amberLight,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: StitchColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.icon,
    required this.label,
    required this.status,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: StitchColors.amberLight),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5))),
        StitchBadge(label: status, color: color, showDot: true),
      ],
    );
  }
}
