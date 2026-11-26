import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/music_equalizer.dart';
import '../../core/widgets/press_scale.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../acm/acm_panel_screen.dart';
import '../chat/chat_room_screen.dart';
import '../content/blog_detail_screen.dart';
import '../content/blog_editor_screen.dart';
import '../content/wiki_detail_screen.dart';
import '../content/wiki_editor_screen.dart';
import '../profile/community_profile_screen.dart';
import '../quizzes/quiz_editor_screen.dart';
import '../quizzes/quiz_play_screen.dart';
import '../shared_folder/shared_folder_screen.dart';
import '../store/store_screen.dart';
import 'widgets/amino_drawer.dart';
import 'widgets/post_card.dart';

/// 02_Comunidad_Home — Distilled & Quiet Community Experience (4 clean tabs, zero clutter)
/// Tabs: Inicio (Destacados · Recientes · Encuestas) | Chats | Wiki | Más (Quizzes · Carpeta)
class CommunityShellScreen extends StatefulWidget {
  const CommunityShellScreen({
    super.key,
    required this.appState,
    required this.initialCommunity,
  });

  final AppState appState;
  final Community initialCommunity;

  @override
  State<CommunityShellScreen> createState() => _CommunityShellScreenState();
}

class _CommunityShellScreenState extends State<CommunityShellScreen>
    with SingleTickerProviderStateMixin {
  late Community _community;
  CommunityProfile? _myProfile;
  late TabController _tabCtrl;

  bool _checkingIn = false;
  String _homeFeedFilter = 'featured'; // 'featured' | 'latest' | 'polls'
  String _moreSection = 'quizzes'; // 'quizzes' | 'folder'

  final Map<String, List<PostItem>> _feeds = {
    'featured': [],
    'latest': [],
    'wikis': [],
    'polls': [],
  };
  final Map<String, String?> _cursors = {};
  final Map<String, bool> _loadingFeed = {};

  List<ChatThread> _chats = [];
  List<ChatThread> _invitations = [];
  String _chatFilter = 'public'; // 'public' | 'private' | 'invites'
  bool _loadingChats = true;

  List<QuizSummary> _quizzes = [];
  bool _loadingQuizzes = true;

  @override
  void initState() {
    super.initState();
    _community = widget.initialCommunity;
    _myProfile = widget.initialCommunity.myProfile;
    _tabCtrl = TabController(length: 4, vsync: this);
    _refreshCommunityData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshCommunityData() async {
    await Future.wait([
      _loadCommunityMeta(),
      _loadFeed('featured', reset: true),
      _loadFeed('latest', reset: true),
      _loadFeed('wikis', reset: true),
      _loadFeed('polls', reset: true),
      _loadChats(),
      _loadQuizzes(),
    ]);
  }

  Future<void> _loadCommunityMeta() async {
    try {
      final res = await widget.appState.api.get('/api/v1/communities/${_community.id}');
      final updated = Community.fromJson(Map<String, dynamic>.from(res['community'] as Map));
      if (mounted) {
        setState(() {
          _community = updated;
          _myProfile = updated.myProfile ?? _myProfile;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadFeed(String tab, {bool reset = false}) async {
    if (_loadingFeed[tab] == true) return;
    setState(() => _loadingFeed[tab] = true);
    try {
      final cursor = reset ? null : _cursors[tab];
      final res = await widget.appState.api.get(
        '/api/v1/communities/${_community.id}/feed',
        query: {
          'tab': tab,
          'limit': '10',
          'cursor': ?cursor,
        },
      );
      final items = ((res['items'] as List?) ?? const [])
          .map((e) => PostItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        if (reset) {
          _feeds[tab] = items;
        } else {
          _feeds[tab] = [...(_feeds[tab] ?? const []), ...items];
        }
        _cursors[tab] = res['nextCursor'] as String?;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingFeed[tab] = false);
    }
  }

  Future<void> _loadChats() async {
    setState(() => _loadingChats = true);
    try {
      final results = await Future.wait([
        widget.appState.api.get('/api/v1/communities/${_community.id}/chats'),
        widget.appState.api.get('/api/v1/communities/${_community.id}/chats/invitations'),
      ]);
      final list = ((results[0]['threads'] as List?) ?? const [])
          .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final invs = ((results[1]['invitations'] as List?) ?? const [])
          .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted) {
        setState(() {
          _chats = list;
          _invitations = invs;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingChats = false);
    }
  }

  Future<void> _loadQuizzes() async {
    setState(() => _loadingQuizzes = true);
    try {
      final res = await widget.appState.api.get('/api/v1/communities/${_community.id}/quizzes');
      final list = ((res['items'] as List?) ?? const [])
          .map((e) => QuizSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted) setState(() => _quizzes = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingQuizzes = false);
    }
  }

  Future<void> _performCheckIn() async {
    setState(() => _checkingIn = true);
    try {
      final res = await widget.appState.api.post('/api/v1/communities/${_community.id}/checkin');
      final prof = CommunityProfile.fromJson(Map<String, dynamic>.from(res['profile'] as Map));
      final bal = (res['coinBalance'] as num?)?.toInt();
      if (bal != null) widget.appState.updateCoinBalance(bal);
      if (!mounted) return;
      setState(() => _myProfile = prof);
      final already = res['alreadyCheckedIn'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            already
                ? 'Check-In de hoy ya registrado (Racha ${prof.checkinStreak} días).'
                : 'Check-In completado: +${res['repAwarded']} REP y +${res['coinsAwarded']} monedas (Racha ${prof.checkinStreak}d).',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _checkingIn = false);
    }
  }

  Future<void> _openPost(PostItem post) async {
    if (_myProfile == null) return;
    if (post.postType == 'wiki') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WikiDetailScreen(
            appState: widget.appState,
            community: _community,
            myProfile: _myProfile!,
            initialWiki: post,
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BlogDetailScreen(
            appState: widget.appState,
            community: _community,
            myProfile: _myProfile!,
            initialPost: post,
          ),
        ),
      );
    }
    await _refreshCommunityData();
  }

  Future<void> _toggleLike(PostItem post) async {
    try {
      await widget.appState.api.post('/api/v1/communities/${_community.id}/posts/${post.id}/like');
      await Future.wait([
        _loadFeed('featured', reset: true),
        _loadFeed('latest', reset: true),
        _loadFeed('wikis', reset: true),
        _loadFeed('polls', reset: true),
      ]);
    } catch (_) {}
  }

  Future<void> _votePoll(PostItem post, String optionId) async {
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${_community.id}/posts/${post.id}/vote',
        body: {'optionId': optionId},
      );
      await Future.wait([
        _loadFeed('featured', reset: true),
        _loadFeed('latest', reset: true),
        _loadFeed('polls', reset: true),
      ]);
    } catch (_) {}
  }

  Future<void> _openProfile(String memberId) async {
    if (_myProfile == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommunityProfileScreen(
          appState: widget.appState,
          community: _community,
          memberId: memberId,
          myProfile: _myProfile!,
        ),
      ),
    );
    await _loadCommunityMeta();
  }

  Future<void> _openStore() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoreScreen(
          appState: widget.appState,
          community: _community,
        ),
      ),
    );
    await _loadCommunityMeta();
  }

  Future<void> _openComposeSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Crear', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text('Blog'),
                subtitle: const Text('Formato [B][C][I][U][S] e imágenes'),
                onTap: () => Navigator.pop(ctx, 'blog'),
              ),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Entrada Wiki'),
                subtitle: const Text('Ficha enciclopédica exportable a .md'),
                onTap: () => Navigator.pop(ctx, 'wiki'),
              ),
              ListTile(
                leading: const Icon(Icons.poll_outlined),
                title: const Text('Encuesta'),
                subtitle: const Text('Votación en vivo para la comunidad'),
                onTap: () => Navigator.pop(ctx, 'poll'),
              ),
              ListTile(
                leading: const Icon(Icons.quiz_outlined),
                title: const Text('Quiz contrarreloj'),
                subtitle: const Text('Preguntas con ranking'),
                onTap: () => Navigator.pop(ctx, 'quiz'),
              ),
              ListTile(
                leading: const Icon(Icons.forum_outlined),
                title: const Text('Chat público o proyección'),
                onTap: () => Navigator.pop(ctx, 'chat'),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Chat privado'),
                onTap: () => Navigator.pop(ctx, 'private_chat'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == null || !mounted) return;
    if (choice == 'blog' || choice == 'poll') {
      final created = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => BlogEditorScreen(
            appState: widget.appState,
            community: _community,
            initialPostType: choice,
          ),
        ),
      );
      if (created == true) await _refreshCommunityData();
    } else if (choice == 'wiki') {
      final created = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => WikiEditorScreen(
            appState: widget.appState,
            community: _community,
          ),
        ),
      );
      if (created == true) await _refreshCommunityData();
    } else if (choice == 'quiz') {
      final created = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => QuizEditorScreen(
            appState: widget.appState,
            community: _community,
          ),
        ),
      );
      if (created == true) {
        await _loadQuizzes();
        setState(() => _moreSection = 'quizzes');
        _tabCtrl.animateTo(3);
      }
    } else if (choice == 'chat') {
      await _showCreateChatDialog();
    } else if (choice == 'private_chat') {
      await _showCreatePrivateChatDialog();
    }
  }

  Future<void> _showCreateChatDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var startScreening = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Nuevo chat público'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Título de la sala'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activar sala de proyección'),
                  value: startScreening,
                  onChanged: (v) => setDlg(() => startScreening = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || titleCtrl.text.trim().length < 3) return;
    await widget.appState.api.post(
      '/api/v1/communities/${_community.id}/chats',
      body: {
        'title': titleCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'startScreening': startScreening,
      },
    );
    await _loadChats();
    _tabCtrl.animateTo(1);
  }

  Future<void> _showCreatePrivateChatDialog() async {
    final res = await widget.appState.api.get('/api/v1/communities/${_community.id}/members');
    final members = ((res['members'] as List?) ?? const [])
        .map((e) => CommunityProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((m) => m.id != _myProfile?.id)
        .toList();

    if (!mounted) return;
    final selected = <String>{};
    final titleCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Nuevo chat privado'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título del grupo (opcional)',
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: members
                        .map(
                          (m) => CheckboxListTile(
                            value: selected.contains(m.id),
                            title: Text(ReIcons.cleanLabel(m.nickname)),
                            subtitle: Text('${m.roleLabel} · Nv.${m.level}'),
                            onChanged: (v) => setDlg(() {
                              if (v == true) {
                                selected.add(m.id);
                              } else {
                                selected.remove(m.id);
                              }
                            }),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text('Invitar (${selected.length})'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || selected.isEmpty) return;

    try {
      final created = await widget.appState.api.post(
        '/api/v1/communities/${_community.id}/chats/private',
        body: {
          'title': titleCtrl.text.trim(),
          'participantMemberIds': selected.toList(),
        },
      );
      await _loadChats();
      if (!mounted) return;
      final thread = ChatThread.fromJson(Map<String, dynamic>.from(created['thread'] as Map));
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            appState: widget.appState,
            thread: thread,
            communityAccent: calmAccent(
              parseHexColor(_community.primaryColor),
              brightness: Theme.of(context).brightness,
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _respondInvite(ChatThread thread, String action) async {
    try {
      await widget.appState.api.post(
        '/api/v1/chats/${thread.id}/invitation/respond',
        body: {'action': action},
      );
      await _loadChats();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'accept'
                  ? 'Invitación aceptada. Ya disponible en Privados.'
                  : 'Invitación rechazada.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openAcm() async {
    if (_myProfile == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AcmPanelScreen(
          appState: widget.appState,
          community: _community,
          myProfile: _myProfile!,
        ),
      ),
    );
    await _refreshCommunityData();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = calmAccent(parseHexColor(_community.primaryColor), brightness: brightness);
    final dynamicTheme = AppTheme.buildTheme(
      brightness: brightness,
      seedColor: parseHexColor(_community.primaryColor),
      secondaryAccent: parseHexColor(_community.accentColor),
    );

    final liveBc = widget.appState.latestLiveBroadcast;
    final showLiveBc = liveBc != null && liveBc.communityId == _community.id;

    return Theme(
      data: dynamicTheme,
      child: Scaffold(
        drawer: _myProfile == null
            ? null
            : AminoDrawer(
                community: _community,
                profile: _myProfile!,
                checkingIn: _checkingIn,
                onCheckIn: _performCheckIn,
                onOpenProfile: () {
                  Navigator.pop(context);
                  _openProfile(_myProfile!.id);
                },
                onOpenAcm: () {
                  Navigator.pop(context);
                  _openAcm();
                },
                onComposeBlog: () {
                  Navigator.pop(context);
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => BlogEditorScreen(
                            appState: widget.appState,
                            community: _community,
                          ),
                        ),
                      )
                      .then((_) => _refreshCommunityData());
                },
                onComposeWiki: () {
                  Navigator.pop(context);
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => WikiEditorScreen(
                            appState: widget.appState,
                            community: _community,
                          ),
                        ),
                      )
                      .then((_) => _refreshCommunityData());
                },
                onOpenStore: () {
                  Navigator.pop(context);
                  _openStore();
                },
                onBackToGlobal: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
              ),
        appBar: AppBar(
          titleSpacing: 4,
          title: Row(
            children: [
              CommunityMark(
                iconKey: _community.iconEmoji,
                category: _community.category,
                color: accent,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _community.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${_community.memberCount} miembros',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: dynamicTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            if (_myProfile?.isStaff == true)
              IconButton(
                tooltip: 'Panel ACM',
                onPressed: _openAcm,
                icon: const Icon(Icons.admin_panel_settings_outlined, size: 21),
              ),
            if (_myProfile != null)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GestureDetector(
                  onTap: () => _openProfile(_myProfile!.id),
                  child: AvatarBadge(
                    name: _myProfile!.nickname,
                    hexColor: _myProfile!.avatarColor,
                    characterId: _myProfile!.avatarCharacter,
                    isPremium: _myProfile!.isPremium,
                    radius: 15,
                    frameId: _myProfile!.equippedFrameId,
                  ),
                ),
              ),
          ],
          bottom: TabBar(
            controller: _tabCtrl,
            dividerColor: dynamicTheme.dividerTheme.color,
            indicatorColor: accent,
            labelColor: accent,
            unselectedLabelColor: dynamicTheme.colorScheme.onSurfaceVariant,
            labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            tabs: [
              const Tab(text: 'Inicio'),
              Tab(
                text: _invitations.isEmpty ? 'Chats' : 'Chats (${_invitations.length})',
              ),
              const Tab(text: 'Wiki'),
              const Tab(text: 'Más'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (showLiveBc)
              MaterialBanner(
                backgroundColor: accent.withValues(alpha: 0.1),
                leading: Icon(Icons.campaign_outlined, color: accent, size: 20),
                content: Text(
                  '${ReIcons.cleanLabel(liveBc.title)} · ${liveBc.message}',
                  style: const TextStyle(fontSize: 13),
                ),
                actions: [
                  TextButton(
                    onPressed: widget.appState.clearLiveBroadcast,
                    child: const Text('Entendido'),
                  ),
                ],
              ),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildUnifiedHomeTab(),
                  _buildChatsTab(accent),
                  _buildFeedList('wikis'),
                  _buildMoreTab(accent),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.small(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          tooltip: 'Publicar',
          onPressed: _openComposeSheet,
          child: const Icon(Icons.add_rounded),
        ),
      ),
    );
  }

  Widget _buildUnifiedHomeTab() {
    final accent = calmAccent(
      parseHexColor(_community.primaryColor),
      brightness: Theme.of(context).brightness,
    );
    final today = DateTime.now().toUtc();
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final canCheckIn = _myProfile != null && _myProfile!.lastCheckinDay != todayKey;
    final liveMusicRoom = _chats.where((c) => c.isMusicRoom && c.screening.active).firstOrNull;

    return Column(
      children: [
        if (_community.bannerUrl != null && _community.bannerUrl!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 82,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    EditorialCoverImage(
                      imageUrl: _community.bannerUrl,
                      baseUrl: widget.appState.api.baseUrl,
                      category: _community.category,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Color(0xE80A0C12), Color(0x990A0C12)],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _community.tagline,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canCheckIn) ...[
                            const SizedBox(width: 10),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              onPressed: _checkingIn ? null : _performCheckIn,
                              child: const Text('Check-In'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (liveMusicRoom != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: PressScale(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatRoomScreen(
                    appState: widget.appState,
                    thread: liveMusicRoom,
                    communityAccent: accent,
                  ),
                ),
              ),
              scale: 0.985,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.18),
                      Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
                    ],
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.34)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: AnimatedEqualizer(
                        color: accent,
                        isPlaying: liveMusicRoom.screening.isPlaying,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SALA DE MÚSICA EN VIVO',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: accent,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            liveMusicRoom.screening.videoTitle ?? liveMusicRoom.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Escuchar',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 17, color: accent),
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'featured', label: Text('Destacados')),
                ButtonSegment(value: 'latest', label: Text('Recientes')),
                ButtonSegment(value: 'polls', label: Text('Encuestas')),
              ],
              selected: {_homeFeedFilter},
              onSelectionChanged: (s) => setState(() => _homeFeedFilter = s.first),
            ),
          ),
        ),
        Expanded(child: _buildFeedList(_homeFeedFilter)),
      ],
    );
  }

  Widget _buildFeedList(String tab) {
    final items = _feeds[tab] ?? const [];
    final loading = _loadingFeed[tab] == true;
    final hasMore = _cursors[tab] != null;

    if (loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => _loadFeed(tab, reset: true),
      child: items.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 80),
                Center(child: Text('No hay publicaciones aquí todavía.')),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: items.length + (hasMore ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == items.length) {
                  return Center(
                    child: TextButton(
                      onPressed: loading ? null : () => _loadFeed(tab),
                      child: const Text('Cargar más'),
                    ),
                  );
                }
                final post = items[i];
                return PostCard(
                  post: post,
                  baseUrl: widget.appState.api.baseUrl,
                  onTap: () => _openPost(post),
                  onLike: () => _toggleLike(post),
                  onAuthorTap: post.author != null ? () => _openProfile(post.author!.id) : null,
                  onVotePoll: post.postType == 'poll'
                      ? (optId) => _votePoll(post, optId)
                      : null,
                );
              },
            ),
    );
  }

  Widget _buildChatsTab(Color accent) {
    if (_loadingChats) return const Center(child: CircularProgressIndicator());
    final publicChats = _chats.where((c) => c.threadType == 'public').toList();
    final privateChats = _chats.where((c) => c.threadType == 'private').toList();

    return RefreshIndicator(
      onRefresh: _loadChats,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(value: 'public', label: Text('Públicos')),
              ButtonSegment(value: 'private', label: Text('Privados (${privateChats.length})')),
              ButtonSegment(
                value: 'invites',
                label: Text('Invit. (${_invitations.length})'),
              ),
            ],
            selected: {_chatFilter},
            onSelectionChanged: (s) => setState(() => _chatFilter = s.first),
          ),
          const SizedBox(height: 12),
          if (_chatFilter == 'private')
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: _showCreatePrivateChatDialog,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Nuevo chat privado'),
              ),
            ),
          if (_chatFilter == 'invites') ...[
            if (_invitations.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: Text('Sin invitaciones pendientes.')),
              )
            else
              for (final inv in _invitations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ReIcons.cleanLabel(inv.title),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(inv.description, style: const TextStyle(fontSize: 13)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              FilledButton(
                                onPressed: () => _respondInvite(inv, 'accept'),
                                child: const Text('Aceptar'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => _respondInvite(inv, 'decline'),
                                child: const Text('Rechazar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ] else ...[
            for (final t in (_chatFilter == 'public' ? publicChats : privateChats))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PressScale(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatRoomScreen(
                        appState: widget.appState,
                        thread: t,
                        communityAccent: accent,
                        communitySubtitle: _community.name,
                      ),
                    ),
                  ),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: (t.isMusicRoom
                                  ? accent
                                  : t.screening.active
                                      ? Colors.redAccent
                                      : accent)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: t.isMusicRoom
                            ? AnimatedEqualizer(
                                color: accent,
                                isPlaying: t.screening.isPlaying,
                                size: 16,
                              )
                            : Icon(
                                t.threadType == 'private'
                                    ? Icons.lock_outline_rounded
                                    : t.screening.active
                                        ? Icons.live_tv_rounded
                                        : Icons.forum_outlined,
                                size: 20,
                                color: t.screening.active ? Colors.redAccent : accent,
                              ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              ReIcons.cleanLabel(t.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                            ),
                          ),
                          if (t.isMusicRoom && t.screening.active)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'MÚSICA',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          else if (t.screening.active)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'EN VIVO',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        t.lastMessage != null
                            ? '${ReIcons.cleanLabel(t.lastMessage!.senderName)}: ${ReIcons.cleanLabel(t.lastMessage!.content)}'
                            : t.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, size: 19),
                    ),
                  ),
                ),
              ),
            if ((_chatFilter == 'public' ? publicChats : privateChats).isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: Text('No hay salas en esta sección.')),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildMoreTab(Color accent) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'quizzes', label: Text('Quizzes')),
                ButtonSegment(value: 'folder', label: Text('Carpeta compartida')),
              ],
              selected: {_moreSection},
              onSelectionChanged: (s) => setState(() => _moreSection = s.first),
            ),
          ),
        ),
        Expanded(
          child: _moreSection == 'quizzes'
              ? _buildQuizzesList(accent)
              : SharedFolderTab(appState: widget.appState, community: _community),
        ),
      ],
    );
  }

  Widget _buildQuizzesList(Color accent) {
    if (_loadingQuizzes) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _loadQuizzes,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          if (_quizzes.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: Text('No hay quizzes todavía.')),
            )
          else
            for (final q in _quizzes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(Icons.quiz_outlined, color: accent, size: 21),
                    ),
                    title: Text(q.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${q.questionCount} preguntas · ${q.playsCount} partidas · Top ${q.topScore} pts',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => QuizPlayScreen(
                              appState: widget.appState,
                              community: _community,
                              quizSummary: q,
                            ),
                          ),
                        );
                        await _loadQuizzes();
                      },
                      child: const Text('Jugar'),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
