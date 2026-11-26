import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// 07_ACM_Panel: Moderation reports queue, Community Theme customizer, Real-time Broadcasts & Immutable Mod Logs
class AcmPanelScreen extends StatefulWidget {
  const AcmPanelScreen({
    super.key,
    required this.appState,
    required this.community,
    required this.myProfile,
  });

  final AppState appState;
  final Community community;
  final CommunityProfile myProfile;

  @override
  State<AcmPanelScreen> createState() => _AcmPanelScreenState();
}

class _AcmPanelScreenState extends State<AcmPanelScreen> {
  List<ModReport> _reports = [];
  List<ModLogEntry> _logs = [];
  List<BroadcastItem> _broadcasts = [];
  bool _loading = true;

  // Theme customization state
  late String _primaryColor;
  late String _accentColor;
  late TextEditingController _taglineCtrl;
  late TextEditingController _bannerCtrl;

  // Broadcast form
  final _bcTitleCtrl = TextEditingController();
  final _bcMsgCtrl = TextEditingController();

  static const _swatches = [
    '#6C5CE7',
    '#00B894',
    '#E17055',
    '#0984E3',
    '#FF4081',
    '#F39C12',
    '#2D3436',
    '#00CEC9',
  ];

  @override
  void initState() {
    super.initState();
    _primaryColor = widget.community.primaryColor;
    _accentColor = widget.community.accentColor;
    _taglineCtrl = TextEditingController(text: widget.community.tagline);
    _bannerCtrl = TextEditingController(text: widget.community.bannerUrl ?? '');
    _loadAll();
  }

  @override
  void dispose() {
    _taglineCtrl.dispose();
    _bannerCtrl.dispose();
    _bcTitleCtrl.dispose();
    _bcMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    try {
      final res = await Future.wait([
        widget.appState.api.get('/api/v1/communities/${widget.community.id}/acm/reports'),
        widget.appState.api.get('/api/v1/communities/${widget.community.id}/acm/logs'),
        widget.appState.api.get('/api/v1/communities/${widget.community.id}/broadcasts'),
      ]);
      if (!mounted) return;
      setState(() {
        _reports = ((res[0]['reports'] as List?) ?? const [])
            .map((e) => ModReport.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _logs = ((res[1]['logs'] as List?) ?? const [])
            .map((e) => ModLogEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _broadcasts = ((res[2]['broadcasts'] as List?) ?? const [])
            .map((e) => BroadcastItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _executeAction({
    required String actionType,
    required String targetType,
    required String targetId,
    String? reportId,
    required String reason,
  }) async {
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/acm/actions',
        body: {
          'actionType': actionType,
          'targetType': targetType,
          'targetId': targetId,
          'reportId': ?reportId,
          'reason': reason,
        },
      );
      await _loadAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Acción "$actionType" registrada en auditoría ACM.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _saveTheme() async {
    try {
      await widget.appState.api.patch(
        '/api/v1/communities/${widget.community.id}/acm/theme',
        body: {
          'primaryColor': _primaryColor,
          'accentColor': _accentColor,
          'tagline': _taglineCtrl.text.trim(),
          'bannerUrl': _bannerCtrl.text.trim().isEmpty ? null : _bannerCtrl.text.trim(),
        },
      );
      await _loadAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tema y estética de la comunidad actualizados.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _sendBroadcast() async {
    if (_bcTitleCtrl.text.trim().isEmpty || _bcMsgCtrl.text.trim().isEmpty) return;
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/acm/broadcasts',
        body: {
          'title': _bcTitleCtrl.text.trim(),
          'message': _bcMsgCtrl.text.trim(),
        },
      );
      _bcTitleCtrl.clear();
      _bcMsgCtrl.clear();
      await _loadAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Broadcast enviado en tiempo real a toda la comunidad.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Panel ACM • Moderación'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.flag_rounded), text: 'Reportes'),
              Tab(icon: Icon(Icons.palette_rounded), text: 'Estética'),
              Tab(icon: Icon(Icons.campaign_rounded), text: 'Broadcast'),
              Tab(icon: Icon(Icons.history_edu_rounded), text: 'Auditoría'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildReportsTab(),
                  _buildThemeTab(),
                  _buildBroadcastTab(),
                  _buildLogsTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildReportsTab() {
    if (_reports.isEmpty) {
      return const Center(child: Text('No hay reportes pendientes en la comunidad.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _reports.length,
      itemBuilder: (_, i) {
        final r = _reports[i];
        final isOpen = r.status == 'open';
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Chip(
                      label: Text('${r.targetType.toUpperCase()} • ${r.status.toUpperCase()}'),
                      visualDensity: VisualDensity.compact,
                    ),
                    const Spacer(),
                    Text(
                      r.createdAt.toLocal().toString().substring(0, 16),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  r.targetTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text('Motivo: ${r.reason}'),
                Text(
                  'Reportado por: ${r.reporterNickname}',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
                ),
                if (isOpen) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (r.targetType == 'post') ...[
                        FilledButton.tonal(
                          onPressed: () => _executeAction(
                            actionType: 'approve_wiki',
                            targetType: 'post',
                            targetId: r.targetId,
                            reportId: r.id,
                            reason: 'Wiki aprobada al Catálogo Dorado',
                          ),
                          child: const Text('Aprobar Wiki'),
                        ),
                        FilledButton.tonal(
                          onPressed: () => _executeAction(
                            actionType: 'feature_post',
                            targetType: 'post',
                            targetId: r.targetId,
                            reportId: r.id,
                            reason: 'Destacado desde cola ACM',
                          ),
                          child: const Text('Destacar Post'),
                        ),
                      ],
                      if (r.targetType == 'member') ...[
                        FilledButton.tonal(
                          onPressed: () => _executeAction(
                            actionType: 'warn_member',
                            targetType: 'member',
                            targetId: r.targetId,
                            reportId: r.id,
                            reason: r.reason,
                          ),
                          child: const Text('Advertencia'),
                        ),
                        FilledButton.tonal(
                          onPressed: () => _executeAction(
                            actionType: 'hide_profile',
                            targetType: 'member',
                            targetId: r.targetId,
                            reportId: r.id,
                            reason: r.reason,
                          ),
                          child: const Text('Ocultar Perfil'),
                        ),
                      ],
                      OutlinedButton(
                        onPressed: () => _executeAction(
                          actionType: 'dismiss_report',
                          targetType: 'report',
                          targetId: r.id,
                          reason: 'Descartado por Staff',
                        ),
                        child: const Text('Descartar'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!widget.myProfile.isLeader)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('Solo los Líderes pueden guardar cambios de tema y branding.'),
            ),
          ),
        const SizedBox(height: 8),
        const Text('Color Principal del Tema', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _swatches
              .map(
                (hex) => GestureDetector(
                  onTap: () => setState(() => _primaryColor = hex),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: parseHexColor(hex),
                      shape: BoxShape.circle,
                      border: _primaryColor == hex
                          ? Border.all(color: Colors.white, width: 3.5)
                          : null,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        const Text('Color de Acento', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _swatches
              .map(
                (hex) => GestureDetector(
                  onTap: () => setState(() => _accentColor = hex),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: parseHexColor(hex),
                      shape: BoxShape.circle,
                      border: _accentColor == hex
                          ? Border.all(color: Colors.white, width: 3)
                          : null,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _taglineCtrl,
          decoration: const InputDecoration(labelText: 'Lema de la Comunidad (Tagline)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bannerCtrl,
          decoration: const InputDecoration(labelText: 'URL del Banner de Cabecera'),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: widget.myProfile.isLeader ? _saveTheme : null,
          icon: const Icon(Icons.save_rounded),
          label: const Text('Aplicar Tema en Vivo'),
        ),
      ],
    );
  }

  Widget _buildBroadcastTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enviar Broadcast en Tiempo Real',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bcTitleCtrl,
                  decoration: const InputDecoration(labelText: 'Título de la notificación'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bcMsgCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Mensaje para toda la comunidad'),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _sendBroadcast,
                  icon: const Icon(Icons.campaign_rounded),
                  label: const Text('Transmitir Broadcast'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Historial de Broadcasts', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ..._broadcasts.map(
          (b) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.notifications_active_rounded),
              title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(b.message),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogsTab() {
    if (_logs.isEmpty) {
      return const Center(child: Text('Sin registros de auditoría todavía.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: _logs.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final l = _logs[i];
        return ListTile(
          leading: const Icon(Icons.verified_user_outlined),
          title: Text('${l.actorNickname} → ${l.actionType}'),
          subtitle: Text('${l.targetType}:${l.targetId} • ${l.reason}'),
          trailing: Text(
            l.createdAt.toLocal().toString().substring(11, 16),
            style: const TextStyle(fontSize: 11.5),
          ),
        );
      },
    );
  }
}
