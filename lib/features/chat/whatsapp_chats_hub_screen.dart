import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../live/community_cinema_screen.dart';
import '../live/music_room_screen.dart';
import '../live/voice_room_screen.dart';
import 'chat_room_screen.dart';

/// Unified WhatsApp-style Community & Group Chats Hub.
/// Supports:
/// - WhatsApp Communities grouping (expandable community headers + Announcements + subgroups)
/// - Unified Chats inbox with search, filter pills (Todos, No leídos, Comunidades, Grupos, Privados)
/// - Pinning, muting, unread counts, timestamps & double-check delivery ticks
/// - Real backend sync + WebSocket updates + seamless local persistence fallback for offline APK testing
class WhatsAppChatsHubScreen extends StatefulWidget {
  const WhatsAppChatsHubScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  final AppState appState;

  /// When true, renders without its own Scaffold/AppBar so it can live cleanly inside a tab.
  final bool embedded;

  @override
  State<WhatsAppChatsHubScreen> createState() => _WhatsAppChatsHubScreenState();
}

class _HubChatEntry {
  _HubChatEntry({
    required this.thread,
    required this.communityName,
    required this.communityIconKey,
    required this.communityCategory,
    required this.accentColor,
    required this.isAnnouncement,
    required this.lastActivity,
    required this.previewText,
    required this.previewIsMine,
    this.unreadCount = 0,
    this.isPinned = false,
    this.isMuted = false,
  });

  final ChatThread thread;
  final String communityName;
  final String communityIconKey;
  final String communityCategory;
  final Color accentColor;
  final bool isAnnouncement;
  final DateTime lastActivity;
  final String previewText;
  final bool previewIsMine;
  final int unreadCount;
  final bool isPinned;
  final bool isMuted;

  _HubChatEntry copyWith({
    int? unreadCount,
    bool? isPinned,
    bool? isMuted,
    String? previewText,
    DateTime? lastActivity,
    bool? previewIsMine,
  }) {
    return _HubChatEntry(
      thread: thread,
      communityName: communityName,
      communityIconKey: communityIconKey,
      communityCategory: communityCategory,
      accentColor: accentColor,
      isAnnouncement: isAnnouncement,
      lastActivity: lastActivity ?? this.lastActivity,
      previewText: previewText ?? this.previewText,
      previewIsMine: previewIsMine ?? this.previewIsMine,
      unreadCount: unreadCount ?? this.unreadCount,
      isPinned: isPinned ?? this.isPinned,
      isMuted: isMuted ?? this.isMuted,
    );
  }
}

class _WhatsAppChatsHubScreenState extends State<WhatsAppChatsHubScreen> {
  static const _metaPrefsKey = 'reamino_wa_chat_meta_v1';
  static const _localThreadsPrefsKey = 'reamino_wa_local_threads_v1';

  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String _filter = 'all'; // 'all' | 'unread' | 'communities' | 'groups' | 'private'
  List<_HubChatEntry> _entries = [];
  final Set<String> _expandedCommunities = {};
  final Set<String> _pinnedIds = {};
  final Set<String> _mutedIds = {};
  final Set<String> _readIds = {};
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  RealtimeChannel? _sbThreadsChannel;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _wsSub = widget.appState.ws.events.listen((ev) {
      if (ev['type'] == 'chat.message' && mounted) {
        _loadAll(silent: true);
      }
    });
    if (SupabaseService.instance.isReady) {
      _sbThreadsChannel = SupabaseService.instance.subscribeToThreads(() {
        if (mounted) _loadAll(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    if (_sbThreadsChannel != null && SupabaseService.instance.isReady) {
      SupabaseService.instance.client.removeChannel(_sbThreadsChannel!);
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMetaPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_metaPrefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _pinnedIds
        ..clear()
        ..addAll(List<String>.from((decoded['pinned'] as List?) ?? const []));
      _mutedIds
        ..clear()
        ..addAll(List<String>.from((decoded['muted'] as List?) ?? const []));
      _readIds
        ..clear()
        ..addAll(List<String>.from((decoded['read'] as List?) ?? const []));
    } catch (_) {}
  }

  Future<void> _saveMetaPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _metaPrefsKey,
      jsonEncode({
        'pinned': _pinnedIds.toList(),
        'muted': _mutedIds.toList(),
        'read': _readIds.toList(),
      }),
    );
  }

  Future<List<Map<String, dynamic>>> _loadLocalThreads() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localThreadsPrefsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalThread(Map<String, dynamic> threadMap) async {
    final existing = await _loadLocalThreads();
    existing.insert(0, threadMap);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localThreadsPrefsKey, jsonEncode(existing));
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    await _loadMetaPrefs();

    final myUserId = widget.appState.currentUser?.id ?? '';
    final communities = <String, Community>{
      for (final c in widget.appState.myCommunities) c.id: c,
      for (final c in widget.appState.exploreCommunities) c.id: c,
    };
    final built = <_HubChatEntry>[];
    final seenIds = <String>{};

    // 0. Primary source: Supabase Cloud Community Chats (works on any phone 4G/5G/Wi-Fi!)
    if (SupabaseService.instance.isReady) {
      try {
        final sbRows = await SupabaseService.instance.fetchChatThreads();
        for (final r in sbRows) {
          final id = (r['id'] as String?) ?? '';
          if (id.isEmpty || !seenIds.add(id)) continue;
          final title = (r['title'] as String?) ?? 'Grupo';
          final desc = (r['description'] as String?) ?? '';
          final preview = (r['last_message_preview'] as String?) ?? '';
          final lastSender = (r['last_sender_name'] as String?) ?? '';
          final commName = (r['community_name'] as String?) ?? 'Comunidad Nexus';
          final accentHex = (r['accent_color'] as String?) ?? '#5B5BD6';
          final lastAt =
              DateTime.tryParse((r['last_message_at'] as String?) ?? '') ??
                  DateTime.now();
          final thread = ChatThread(
            id: id,
            communityId: r['community_id'] as String?,
            title: title,
            description: desc,
            threadType: (r['thread_type'] as String?) ?? 'public',
            roomMode: (r['room_mode'] as String?) ?? 'chat',
            screening: const ScreeningState(
              active: false,
              isPlaying: false,
              positionSec: 0,
            ),
            voiceRoster: const [],
            messageCount: 1,
          );
          built.add(
            _HubChatEntry(
              thread: thread,
              communityName: commName,
              communityIconKey: 'forum',
              communityCategory: 'Comunidad',
              accentColor: parseHexColor(accentHex),
              isAnnouncement: r['is_announcement'] == true,
              lastActivity: lastAt,
              previewText: preview.isNotEmpty
                  ? (lastSender.isNotEmpty ? '$lastSender: $preview' : preview)
                  : (desc.isNotEmpty ? desc : 'Toca para chatear en vivo'),
              previewIsMine: lastSender == widget.appState.currentUser?.globalName,
              unreadCount: _readIds.contains(id) ? 0 : 1,
              isPinned: _pinnedIds.contains(id) || r['is_announcement'] == true,
              isMuted: _mutedIds.contains(id),
            ),
          );
        }
      } catch (_) {}
    }

    // 1. Fetch real threads for all joined communities (if Dart backend is also active)
    final targetCommunities = widget.appState.myCommunities.isNotEmpty
        ? widget.appState.myCommunities
        : communities.values.take(4).toList();

    await Future.wait(
      targetCommunities.map((comm) async {
        try {
          final res = await widget.appState.api.get(
            '/api/v1/communities/${comm.id}/chats',
          );
          final threads = ((res['threads'] as List?) ?? const [])
              .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          final accent = parseHexColor(comm.primaryColor);
          for (final t in threads) {
            if (!seenIds.add(t.id)) continue;
            final last = t.lastMessage;
            final isMine = last != null && last.senderUserId == myUserId;
            final titleLower = t.title.toLowerCase();
            final isAnn = titleLower.contains('aviso') ||
                titleLower.contains('anuncio') ||
                titleLower.contains('general');
            final unread = _readIds.contains(t.id) || isMine
                ? 0
                : (t.messageCount > 0 ? (t.messageCount.clamp(1, 9)) : 0);
            built.add(
              _HubChatEntry(
                thread: t,
                communityName: comm.name,
                communityIconKey: comm.iconEmoji,
                communityCategory: comm.category,
                accentColor: accent,
                isAnnouncement: isAnn,
                lastActivity: last?.createdAt ?? DateTime.now(),
                previewText: last != null
                    ? (isMine
                        ? ReIcons.cleanLabel(last.content)
                        : '${ReIcons.cleanLabel(last.senderName)}: ${ReIcons.cleanLabel(last.content)}')
                    : (t.description.isNotEmpty
                        ? t.description
                        : 'Toca para conversar con la comunidad'),
                previewIsMine: isMine,
                unreadCount: unread,
                isPinned: _pinnedIds.contains(t.id),
                isMuted: _mutedIds.contains(t.id),
              ),
            );
          }
        } catch (_) {}
      }),
    );

    // 2. Fetch global community chats
    try {
      final res = await widget.appState.api.get('/api/v1/chats/global');
      final threads = ((res['threads'] as List?) ?? const [])
          .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      for (final t in threads) {
        if (!seenIds.add(t.id)) continue;
        final last = t.lastMessage;
        final isMine = last != null && last.senderUserId == myUserId;
        built.add(
          _HubChatEntry(
            thread: t,
            communityName: 'NEXUS Global',
            communityIconKey: 'sparkles',
            communityCategory: 'Global',
            accentColor: StitchColors.indigo,
            isAnnouncement: false,
            lastActivity: last?.createdAt ?? DateTime.now(),
            previewText: last != null
                ? '${ReIcons.cleanLabel(last.senderName)}: ${ReIcons.cleanLabel(last.content)}'
                : t.description,
            previewIsMine: isMine,
            unreadCount: _readIds.contains(t.id) || isMine ? 0 : 2,
            isPinned: _pinnedIds.contains(t.id),
            isMuted: _mutedIds.contains(t.id),
          ),
        );
      }
    } catch (_) {}

    // 3. Merge locally created groups (works seamlessly offline on APK too!)
    final localRaw = await _loadLocalThreads();
    for (final item in localRaw) {
      final id = (item['id'] as String?) ?? '';
      if (id.isEmpty || !seenIds.add(id)) continue;
      final thread = ChatThread(
        id: id,
        communityId: item['communityId'] as String?,
        title: (item['title'] as String?) ?? 'Grupo',
        description: (item['description'] as String?) ?? '',
        threadType: (item['threadType'] as String?) ?? 'public',
        screening: const ScreeningState(active: false, isPlaying: false, positionSec: 0),
        voiceRoster: const [],
        messageCount: 1,
      );
      built.add(
        _HubChatEntry(
          thread: thread,
          communityName: (item['communityName'] as String?) ?? 'Mis Grupos',
          communityIconKey: 'forum',
          communityCategory: 'Comunidad',
          accentColor: parseHexColor((item['accentHex'] as String?) ?? '#5B5BD6'),
          isAnnouncement: item['isAnnouncement'] == true,
          lastActivity:
              DateTime.tryParse((item['createdAt'] as String?) ?? '') ?? DateTime.now(),
          previewText: (item['preview'] as String?) ?? 'Grupo creado · Envía el primer mensaje',
          previewIsMine: true,
          unreadCount: 0,
          isPinned: _pinnedIds.contains(id),
          isMuted: _mutedIds.contains(id),
        ),
      );
    }

    // 4. Fallback seed chats if device has zero backend connection so APK never opens empty
    if (built.isEmpty) {
      final now = DateTime.now();
      final fallbackSeed = [
        _HubChatEntry(
          thread: ChatThread(
            id: 'local_cbba_avisos',
            communityId: 'comm_cbba',
            title: 'Avisos • Comunidad Cochabamba',
            description: 'Anuncios oficiales de meetups, conciertos y entradas',
            threadType: 'public',
            screening: const ScreeningState(active: false, isPlaying: false, positionSec: 0),
            voiceRoster: const [],
            messageCount: 3,
          ),
          communityName: 'Comunidad Cochabamba',
          communityIconKey: 'city',
          communityCategory: 'Eventos',
          accentColor: StitchColors.indigo,
          isAnnouncement: true,
          lastActivity: now.subtract(const Duration(minutes: 6)),
          previewText: 'Staff NEXUS: Este sábado abrimos check-in QR a las 18:30',
          previewIsMine: false,
          unreadCount: _readIds.contains('local_cbba_avisos') ? 0 : 2,
          isPinned: true,
        ),
        _HubChatEntry(
          thread: ChatThread(
            id: 'local_cbba_general',
            communityId: 'comm_cbba',
            title: 'Chat General • Salidas y Planes',
            description: 'Coordina transporte, puntos de encuentro y fotos del evento',
            threadType: 'public',
            screening: const ScreeningState(active: false, isPlaying: false, positionSec: 0),
            voiceRoster: const [],
            messageCount: 14,
          ),
          communityName: 'Comunidad Cochabamba',
          communityIconKey: 'city',
          communityCategory: 'Eventos',
          accentColor: StitchColors.indigo,
          isAnnouncement: false,
          lastActivity: now.subtract(const Duration(minutes: 18)),
          previewText: 'Sofía: ¿Quién sale desde la plaza Colón para el recital?',
          previewIsMine: false,
          unreadCount: _readIds.contains('local_cbba_general') ? 0 : 5,
          isPinned: _pinnedIds.contains('local_cbba_general'),
        ),
        _HubChatEntry(
          thread: ChatThread(
            id: 'local_anime_manga',
            communityId: 'comm_anime',
            title: 'Club Manga & Cine Nocturno',
            description: 'Debate de capítulos, recomendaciones y watch party',
            threadType: 'public',
            screening: const ScreeningState(active: false, isPlaying: false, positionSec: 0),
            voiceRoster: const [],
            messageCount: 9,
          ),
          communityName: 'Anime & Manga Bolivia',
          communityIconKey: 'sparkles',
          communityCategory: 'Anime',
          accentColor: StitchColors.amber,
          isAnnouncement: false,
          lastActivity: now.subtract(const Duration(hours: 1)),
          previewText: 'Kenji: Ya subí el enlace gratuito del nuevo volumen a Biblioteca',
          previewIsMine: false,
          unreadCount: _readIds.contains('local_anime_manga') ? 0 : 1,
          isPinned: _pinnedIds.contains('local_anime_manga'),
        ),
        _HubChatEntry(
          thread: ChatThread(
            id: 'local_music_spotify',
            communityId: 'comm_music',
            title: 'Playlist & Spotify Live',
            description: 'Comparte links de Spotify para sonar en la sala de música',
            threadType: 'public',
            roomMode: 'music',
            screening: const ScreeningState(active: false, isPlaying: false, positionSec: 0),
            voiceRoster: const [],
            messageCount: 6,
          ),
          communityName: 'Música & DJs',
          communityIconKey: 'music',
          communityCategory: 'Música',
          accentColor: const Color(0xFF1DB954),
          isAnnouncement: false,
          lastActivity: now.subtract(const Duration(hours: 3)),
          previewText: 'Mateo: Agregué una playlist indie de Spotify para hoy',
          previewIsMine: false,
          unreadCount: 0,
          isPinned: _pinnedIds.contains('local_music_spotify'),
        ),
      ];
      built.addAll(fallbackSeed);
    }

    // Sort: pinned first, then live, then newest
    built.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      if (a.thread.screening.active != b.thread.screening.active) {
        return a.thread.screening.active ? -1 : 1;
      }
      return b.lastActivity.compareTo(a.lastActivity);
    });

    if (_expandedCommunities.isEmpty && built.isNotEmpty) {
      _expandedCommunities.addAll(built.map((e) => e.communityName).take(2));
    }

    if (mounted) {
      setState(() {
        _entries = built;
        _loading = false;
      });
    }
  }

  Future<void> _openEntry(_HubChatEntry entry) async {
    _readIds.add(entry.thread.id);
    await _saveMetaPrefs();
    if (mounted) {
      setState(() {
        _entries = _entries
            .map((e) => e.thread.id == entry.thread.id ? e.copyWith(unreadCount: 0) : e)
            .toList();
      });
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          appState: widget.appState,
          thread: entry.thread,
          communityAccent: entry.accentColor,
          communitySubtitle: entry.communityName,
        ),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _showChatOptions(_HubChatEntry entry) async {
    final pinned = _pinnedIds.contains(entry.thread.id);
    final muted = _mutedIds.contains(entry.thread.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  ReIcons.cleanLabel(entry.thread.title),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              ListTile(
                leading: Icon(pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
                title: Text(pinned ? 'Desfijar chat' : 'Fijar arriba'),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (pinned) {
                    _pinnedIds.remove(entry.thread.id);
                  } else {
                    _pinnedIds.add(entry.thread.id);
                  }
                  await _saveMetaPrefs();
                  _loadAll(silent: true);
                },
              ),
              ListTile(
                leading: Icon(
                  muted
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                ),
                title: Text(muted ? 'Activar notificaciones' : 'Silenciar notificaciones'),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (muted) {
                    _mutedIds.remove(entry.thread.id);
                  } else {
                    _mutedIds.add(entry.thread.id);
                  }
                  await _saveMetaPrefs();
                  _loadAll(silent: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.mark_chat_read_outlined),
                title: const Text('Marcar como leído'),
                onTap: () async {
                  Navigator.pop(ctx);
                  _readIds.add(entry.thread.id);
                  await _saveMetaPrefs();
                  _loadAll(silent: true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showNewGroupDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final communities = widget.appState.myCommunities;
    String? selectedCommunityId = communities.isNotEmpty ? communities.first.id : null;
    String threadType = 'public';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Nuevo grupo de comunidad'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (communities.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: selectedCommunityId,
                    decoration: const InputDecoration(labelText: 'Comunidad'),
                    items: communities
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDlg(() => selectedCommunityId = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del grupo',
                    hintText: 'Ej: After del concierto, Debate semanal...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Descripción breve',
                    hintText: '¿De qué trata este grupo?',
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'public', label: Text('Grupo abierto')),
                    ButtonSegment(value: 'private', label: Text('Privado')),
                  ],
                  selected: {threadType},
                  onSelectionChanged: (s) => setDlg(() => threadType = s.first),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Crear grupo'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || titleCtrl.text.trim().length < 3) return;
    final title = titleCtrl.text.trim();
    final desc = descCtrl.text.trim();
    final selectedComm =
        communities.where((c) => c.id == selectedCommunityId).firstOrNull;

    var createdRemotely = false;
    if (SupabaseService.instance.isReady &&
        SupabaseService.instance.authUser != null) {
      try {
        await SupabaseService.instance.createChatThread(
          communityId: selectedComm?.id,
          communityName: selectedComm?.name ?? 'Mis Grupos',
          accentColor: selectedComm?.primaryColor ?? '#5B5BD6',
          title: title,
          description: desc,
          threadType: threadType,
        );
        createdRemotely = true;
      } catch (_) {}
    } else if (selectedComm != null && threadType == 'public') {
      try {
        await widget.appState.api.post(
          '/api/v1/communities/${selectedComm.id}/chats',
          body: {'title': title, 'description': desc},
        );
        createdRemotely = true;
      } catch (_) {}
    }

    if (!createdRemotely) {
      await _saveLocalThread({
        'id': 'local_grp_${DateTime.now().millisecondsSinceEpoch}',
        'communityId': selectedComm?.id,
        'communityName': selectedComm?.name ?? 'Mis Grupos',
        'accentHex': selectedComm?.primaryColor ?? '#5B5BD6',
        'title': title,
        'description': desc,
        'threadType': threadType,
        'preview': desc.isNotEmpty ? desc : 'Grupo creado · Listo para chatear',
        'createdAt': DateTime.now().toIso8601String(),
      });
    }

    await _loadAll();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Grupo "$title" creado.')),
      );
    }
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final isToday = local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    if (isToday) {
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day) {
      return 'Ayer';
    }
    return '${local.day}/${local.month}';
  }

  List<_HubChatEntry> get _filteredEntries {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _entries.where((e) {
      if (q.isNotEmpty) {
        final match = e.thread.title.toLowerCase().contains(q) ||
            e.communityName.toLowerCase().contains(q) ||
            e.previewText.toLowerCase().contains(q);
        if (!match) return false;
      }
      return switch (_filter) {
        'unread' => e.unreadCount > 0,
        'groups' => e.thread.threadType == 'public',
        'private' => e.thread.threadType == 'private',
        _ => true,
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final unreadTotal = _entries.fold<int>(0, (sum, e) => sum + e.unreadCount);

    final body = RefreshIndicator(
      onRefresh: _loadAll,
      color: accent,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                14,
                widget.embedded ? 8 : 10,
                14,
                widget.embedded ? 110 : 92,
              ),
              children: [
                // Search bar (WhatsApp Meta-style pill)
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar chats, grupos o comunidades...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),

                // WhatsApp-style horizontal filter pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      StitchFilterPill(
                        label: 'Todos',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 7),
                      StitchFilterPill(
                        label: unreadTotal > 0 ? 'No leídos ($unreadTotal)' : 'No leídos',
                        selected: _filter == 'unread',
                        onTap: () => setState(() => _filter = 'unread'),
                      ),
                      const SizedBox(width: 7),
                      StitchFilterPill(
                        label: 'Comunidades',
                        icon: Icons.groups_outlined,
                        selected: _filter == 'communities',
                        onTap: () => setState(() => _filter = 'communities'),
                      ),
                      const SizedBox(width: 7),
                      StitchFilterPill(
                        label: 'Grupos',
                        selected: _filter == 'groups',
                        onTap: () => setState(() => _filter = 'groups'),
                      ),
                      const SizedBox(width: 7),
                      StitchFilterPill(
                        label: 'Privados',
                        selected: _filter == 'private',
                        onTap: () => setState(() => _filter = 'private'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Quick Live Rooms strip (Voz / Cine / Música Spotify)
                if (_filter == 'all' && _searchCtrl.text.trim().isEmpty) ...[
                  Row(
                    children: [
                      _QuickLiveChip(
                        icon: Icons.graphic_eq_rounded,
                        label: 'Sala Voz',
                        color: accent,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => VoiceRoomScreen(appState: widget.appState),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickLiveChip(
                        icon: Icons.theaters_rounded,
                        label: 'Cine HD',
                        color: StitchColors.gold,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                CommunityCinemaScreen(appState: widget.appState),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickLiveChip(
                        icon: Icons.music_note_rounded,
                        label: 'Spotify',
                        color: const Color(0xFF1DB954),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MusicRoomScreen(appState: widget.appState),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // Mode A: WhatsApp Communities Grouped View
                if (_filter == 'communities')
                  ..._buildCommunitiesGroupedView(cs, accent)
                else ...[
                  // Mode B: Unified WhatsApp Chats Inbox
                  if (_filteredEntries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Column(
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 40,
                            color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Sin conversaciones en este filtro.',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final entry in _filteredEntries)
                      _WhatsAppChatRow(
                        entry: entry,
                        timeLabel: _formatTime(entry.lastActivity),
                        onTap: () => _openEntry(entry),
                        onLongPress: () => _showChatOptions(entry),
                      ),
                ],
              ],
            ),
    );

    if (widget.embedded) {
      return Stack(
        children: [
          body,
          Positioned(
            right: 16,
            bottom: 92,
            child: FloatingActionButton.extended(
              heroTag: 'wa_new_group_embedded',
              backgroundColor: accent,
              foregroundColor: Colors.white,
              onPressed: _showNewGroupDialog,
              icon: const Icon(Icons.add_comment_rounded, size: 20),
              label: const Text(
                'Nuevo grupo',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chats y Comunidades',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17.5),
            ),
            Text(
              '${_entries.length} grupos activos',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Nuevo grupo',
            onPressed: _showNewGroupDialog,
            icon: const Icon(Icons.add_comment_outlined, size: 21),
          ),
        ],
      ),
      body: body,
      floatingActionButton: FloatingActionButton(
        heroTag: 'wa_new_group_fab',
        backgroundColor: accent,
        foregroundColor: Colors.white,
        tooltip: 'Nuevo grupo de comunidad',
        onPressed: _showNewGroupDialog,
        child: const Icon(Icons.chat_rounded),
      ),
    );
  }

  List<Widget> _buildCommunitiesGroupedView(ColorScheme cs, Color accent) {
    final grouped = <String, List<_HubChatEntry>>{};
    for (final e in _filteredEntries) {
      grouped.putIfAbsent(e.communityName, () => []).add(e);
    }
    if (grouped.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Text(
              'No se encontraron comunidades.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
        ),
      ];
    }

    return [
      for (final mapEntry in grouped.entries) ...[
        StitchCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() {
                    if (_expandedCommunities.contains(mapEntry.key)) {
                      _expandedCommunities.remove(mapEntry.key);
                    } else {
                      _expandedCommunities.add(mapEntry.key);
                    }
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      CommunityMark(
                        iconKey: mapEntry.value.first.communityIconKey,
                        category: mapEntry.value.first.communityCategory,
                        color: mapEntry.value.first.accentColor,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              mapEntry.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '${mapEntry.value.length} grupos en esta comunidad',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        _expandedCommunities.contains(mapEntry.key)
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (_expandedCommunities.contains(mapEntry.key)) ...[
                Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.35)),
                for (final chat in mapEntry.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _WhatsAppChatRow(
                      entry: chat,
                      compact: true,
                      timeLabel: _formatTime(chat.lastActivity),
                      onTap: () => _openEntry(chat),
                      onLongPress: () => _showChatOptions(chat),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}

class _QuickLiveChip extends StatelessWidget {
  const _QuickLiveChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhatsAppChatRow extends StatelessWidget {
  const _WhatsAppChatRow({
    required this.entry,
    required this.timeLabel,
    required this.onTap,
    required this.onLongPress,
    this.compact = false,
  });

  final _HubChatEntry entry;
  final String timeLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final isLive = entry.thread.screening.active;
    final isMusic = entry.thread.isMusicRoom;
    final isPrivate = entry.thread.threadType == 'private';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 4,
          vertical: compact ? 9 : 10,
        ),
        child: Row(
          children: [
            // Circular WhatsApp-style group avatar with live dot
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: compact ? 44 : 50,
                  height: compact ? 44 : 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (entry.isAnnouncement
                            ? StitchColors.emerald
                            : isMusic
                                ? const Color(0xFF1DB954)
                                : entry.accentColor)
                        .withValues(alpha: 0.16),
                    border: Border.all(
                      color: (entry.isAnnouncement
                              ? StitchColors.emerald
                              : entry.accentColor)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    entry.isAnnouncement
                        ? Icons.campaign_rounded
                        : isMusic
                            ? Icons.music_note_rounded
                            : isPrivate
                                ? Icons.lock_outline_rounded
                                : Icons.groups_rounded,
                    size: compact ? 20 : 23,
                    color: entry.isAnnouncement
                        ? StitchColors.emerald
                        : isMusic
                            ? const Color(0xFF1DB954)
                            : entry.accentColor,
                  ),
                ),
                if (isLive || entry.unreadCount > 0)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: isLive ? Colors.redAccent : StitchColors.emerald,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),

            // Title + community tag + preview line
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ReIcons.cleanLabel(entry.thread.title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: entry.unreadCount > 0
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: entry.unreadCount > 0
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: entry.unreadCount > 0
                              ? StitchColors.emerald
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (entry.previewIsMine) ...[
                        const Icon(
                          Icons.done_all_rounded,
                          size: 15,
                          color: Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          compact
                              ? entry.previewText
                              : '${entry.communityName} · ${entry.previewText}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: entry.unreadCount > 0
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                            fontWeight: entry.unreadCount > 0
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (entry.isMuted)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.notifications_off_outlined,
                            size: 15,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      if (entry.isPinned)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      if (isLive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'VIVO',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.redAccent,
                            ),
                          ),
                        )
                      else if (entry.unreadCount > 0)
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${entry.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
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
