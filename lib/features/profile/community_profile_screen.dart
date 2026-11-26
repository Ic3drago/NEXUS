import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/character_avatar.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../chat/chat_room_screen.dart';

/// 06_Perfil_Aislado: Community-scoped isolated profile (posts, wikis, wall, titles, REP/level, follow, edit, block/report)
class CommunityProfileScreen extends StatefulWidget {
  const CommunityProfileScreen({
    super.key,
    required this.appState,
    required this.community,
    required this.memberId,
    required this.myProfile,
  });

  final AppState appState;
  final Community community;
  final String memberId;
  final CommunityProfile myProfile;

  @override
  State<CommunityProfileScreen> createState() => _CommunityProfileScreenState();
}

class _CommunityProfileScreenState extends State<CommunityProfileScreen> {
  CommunityProfile? _profile;
  List<Map<String, dynamic>> _posts = [];
  List<CommentItem> _wall = [];
  bool _isSelf = false;
  bool _loading = true;
  final _wallCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _wallCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await widget.appState.api
          .get('/api/v1/communities/${widget.community.id}/members/${widget.memberId}');
      if (!mounted) return;
      setState(() {
        _profile = CommunityProfile.fromJson(Map<String, dynamic>.from(res['profile'] as Map));
        _posts = ((res['posts'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _wall = ((res['wall'] as List?) ?? const [])
            .map((e) => CommentItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _isSelf = res['isSelf'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow() async {
    try {
      await widget.appState.api
          .post('/api/v1/communities/${widget.community.id}/members/${widget.memberId}/follow');
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _editIsolatedProfile() async {
    if (_profile == null) return;
    final nickCtrl = TextEditingController(text: _profile!.nickname);
    final bioCtrl = TextEditingController(text: _profile!.bio);
    var color = _profile!.avatarColor;
    var character = _profile!.avatarCharacter;
    const palette = ['#6C5CE7', '#00B894', '#E17055', '#0984E3', '#FF4081', '#F39C12'];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Editar Perfil Aislado'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estos cambios aplican SOLO dentro de "${widget.community.name}".',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Text('Personaje en esta comunidad',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kCharacterPresets.map((preset) {
                    final active = character == preset.id;
                    return GestureDetector(
                      onTap: () => setDlgState(() => character = preset.id),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active ? preset.accent : Colors.transparent,
                            width: 2.2,
                          ),
                        ),
                        child: CharacterAvatar(characterId: preset.id, radius: 18),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nickCtrl,
                  decoration: const InputDecoration(labelText: 'Apodo en esta comunidad'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bioCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Biografía'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: palette
                      .map(
                        (hex) => GestureDetector(
                          onTap: () => setDlgState(() => color = hex),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: parseHexColor(hex),
                              shape: BoxShape.circle,
                              border: color == hex
                                  ? Border.all(color: Colors.white, width: 3)
                                  : null,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;

    await widget.appState.api.patch(
      '/api/v1/communities/${widget.community.id}/members/me',
      body: {
        'nickname': nickCtrl.text.trim(),
        'bio': bioCtrl.text.trim(),
        'avatarColor': color,
        'avatarCharacter': character,
      },
    );
    await _load();
  }

  Future<void> _postWall() async {
    final text = _wallCtrl.text.trim();
    if (text.isEmpty) return;
    _wallCtrl.clear();
    await widget.appState.api.post(
      '/api/v1/communities/${widget.community.id}/members/${widget.memberId}/wall',
      body: {'body': text},
    );
    await _load();
  }

  Future<void> _reportMember() async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reportar Perfil al Staff ACM'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Motivo del reporte'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Reportar'),
          ),
        ],
      ),
    );
    if (reason == null || reason.length < 3) return;
    await widget.appState.api.post(
      '/api/v1/communities/${widget.community.id}/reports',
      body: {
        'targetType': 'member',
        'targetId': widget.memberId,
        'reason': reason,
      },
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perfil reportado al equipo ACM.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = calmAccent(
      parseHexColor(widget.community.primaryColor),
      brightness: Theme.of(context).brightness,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_profile?.nickname ?? 'Perfil Aislado'),
        actions: [
          if (_isSelf)
            IconButton(
              tooltip: 'Editar perfil aislado',
              onPressed: _editIsolatedProfile,
              icon: const Icon(Icons.edit_rounded),
            )
          else
            IconButton(
              tooltip: 'Reportar perfil',
              onPressed: _reportMember,
              icon: const Icon(Icons.flag_outlined),
            ),
        ],
      ),
      body: _loading || _profile == null
          ? const Center(child: CircularProgressIndicator())
          : DefaultTabController(
              length: 2,
              child: NestedScrollView(
                headerSliverBuilder: (_, _) => [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                          color: Theme.of(context).cardTheme.color,
                          child: Column(
                            children: [
                              AvatarBadge(
                                name: _profile!.nickname,
                                hexColor: _profile!.avatarColor,
                                characterId: _profile!.avatarCharacter,
                                isPremium: _profile!.isPremium,
                                radius: 36,
                                level: _profile!.level,
                                frameId: _profile!.equippedFrameId,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                ReIcons.cleanLabel(_profile!.nickname),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                '${_profile!.roleLabel} en ${widget.community.name}',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              if (_profile!.titles.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: _profile!.titles.map((t) {
                                    final c = calmAccent(
                                      parseHexColor(t.color),
                                      brightness: Theme.of(context).brightness,
                                    );
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: c.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: c.withValues(alpha: 0.32)),
                                      ),
                                      child: Text(
                                        ReIcons.cleanLabel(t.label),
                                        style: TextStyle(
                                          color: c,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                              if (_profile!.bio.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _profile!.bio,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  _statCol(context, '${_profile!.rep}', 'REP'),
                                  _statCol(context, 'Nv.${_profile!.level}', 'Nivel'),
                                  _statCol(context, '${_profile!.checkinStreak}d', 'Racha'),
                                  _statCol(context, '${_profile!.followersCount}', 'Seguidores'),
                                ],
                              ),
                              if (!_isSelf) ...[
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 10,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: _toggleFollow,
                                      icon: Icon(
                                        _profile!.isFollowing
                                            ? Icons.check_rounded
                                            : Icons.person_add_alt_1_outlined,
                                        size: 18,
                                      ),
                                      label: Text(_profile!.isFollowing ? 'Siguiendo' : 'Seguir'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          final res = await widget.appState.api.post(
                                            '/api/v1/communities/${widget.community.id}/chats/private',
                                            body: {
                                              'participantMemberIds': [widget.memberId],
                                            },
                                          );
                                          final thread = ChatThread.fromJson(
                                            Map<String, dynamic>.from(res['thread'] as Map),
                                          );
                                          if (!context.mounted) return;
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => ChatRoomScreen(
                                                appState: widget.appState,
                                                thread: thread,
                                                communityAccent: primary,
                                              ),
                                            ),
                                          );
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(content: Text('$e')));
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.mail_outline_rounded, size: 18),
                                      label: const Text('Chat privado'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const TabBar(
                          tabs: [
                            Tab(text: 'Publicaciones & Wikis'),
                            Tab(text: 'Muro'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    _posts.isEmpty
                        ? const Center(child: Text('Aún no tiene publicaciones en esta comunidad.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: _posts.length,
                            itemBuilder: (_, i) {
                              final p = _posts[i];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  leading: Icon(
                                    p['postType'] == 'wiki'
                                        ? Icons.menu_book_rounded
                                        : p['postType'] == 'poll'
                                            ? Icons.poll_rounded
                                            : Icons.article_rounded,
                                    color: primary,
                                  ),
                                  title: Text(
                                    (p['title'] as String?) ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  subtitle: Text(
                                    '${p['likesCount']} me gusta · ${p['commentsCount']} comentarios · ${p['propsTotal']} props',
                                  ),
                                ),
                              );
                            },
                          ),
                    Column(
                      children: [
                        Expanded(
                          child: _wall.isEmpty
                              ? const Center(child: Text('Muro vacío. ¡Deja un saludo!'))
                              : ListView.builder(
                                  padding: const EdgeInsets.all(14),
                                  itemCount: _wall.length,
                                  itemBuilder: (_, i) {
                                    final c = _wall[i];
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      child: ListTile(
                                        leading: c.author != null
                                            ? AvatarBadge(
                                                name: c.author!.nickname,
                                                hexColor: c.author!.avatarColor,
                                                radius: 16,
                                              )
                                            : null,
                                        title: Text(
                                          c.author?.nickname ?? 'Miembro',
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        subtitle: Text(c.body),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _wallCtrl,
                                  decoration: const InputDecoration(
                                    hintText: 'Firmar este muro...',
                                    isDense: true,
                                  ),
                                  onSubmitted: (_) => _postWall(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                onPressed: _postWall,
                                icon: const Icon(Icons.send_rounded),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _statCol(BuildContext context, String val, String label) => Column(
        children: [
          Text(
            val,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
          ),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      );
}
