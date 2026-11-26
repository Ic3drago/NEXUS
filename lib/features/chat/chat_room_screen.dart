import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../core/utils/media_uploader.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/music_equalizer.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../live/community_cinema_screen.dart';
import '../live/music_room_screen.dart';
import '../live/voice_room_screen.dart';

/// WhatsApp-grade Community Chat Room:
/// - Real-time WebSocket chat + HTTP fallback + seamless local offline persistence
/// - WhatsApp-style asymmetric bubbles, date pills (HOY / AYER), double-check read ticks
/// - Swipe-to-reply + long-press action sheet (Responder, Reaccionar, Copiar, Fijar)
/// - Floating rounded pill composer with Mic/Send morphing button + attachments sheet
/// - Integrated Voice, Cinema & Spotify Music room launchers + synchronized screening dock
class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.appState,
    required this.thread,
    required this.communityAccent,
    this.communitySubtitle,
  });

  final AppState appState;
  final ChatThread thread;
  final Color communityAccent;
  final String? communitySubtitle;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<ChatMessage> _messages = [];
  bool _loading = true;
  ChatMessage? _replyTo;
  ChatMessage? _pinnedMessage;
  bool _showStickers = false;
  bool _isSending = false;
  Timer? _typingDebounce;

  /// Reactions map: messageId -> { label: count }
  final Map<String, Map<String, int>> _reactions = {};

  late ScreeningState _screening;
  List<VoiceParticipant> _voiceRoster = [];
  bool _inVoice = false;
  bool _isMuted = false;
  double _localPositionSec = 0;
  String? _typingUser;

  StreamSubscription<Map<String, dynamic>>? _wsSub;
  RealtimeChannel? _sbChannel;
  Timer? _tickTimer;
  Timer? _typingClearTimer;
  Timer? _recordTimer;
  bool _recordingVoice = false;
  int _recordSec = 0;
  bool _uploadingImage = false;
  String? _playingVoiceMsgId;
  bool _showPlaylist = false;

  static const _reactionLabels = ['Me gusta', 'Genial', 'Aplauso', '100%'];

  static const _baseStickers = [
    'Épico',
    'Gran plan',
    'Ahí nos vemos',
    'Hype total',
    'Arte puro',
    'Buen aporte',
  ];

  static const _proStickers = [
    'Obra maestra 10/10',
    'Reseña destacada',
    'Modo Zen',
    'Increíble teoría',
    'Top del día',
    'Aprobado',
  ];

  List<String> get _stickers {
    final owned = widget.appState.currentUser?.ownedItemIds ?? const [];
    if (owned.contains('stickers_anime_pro')) {
      return [..._baseStickers, ..._proStickers];
    }
    return _baseStickers;
  }

  String get _localMsgsKey => 'reamino_wa_msgs_${widget.thread.id}';

  @override
  void initState() {
    super.initState();
    _screening = widget.thread.screening;
    _voiceRoster = List.from(widget.thread.voiceRoster);
    _localPositionSec = _screening.positionSec;

    _loadHistory();
    widget.appState.ws.joinRoom(widget.thread.id);
    _wsSub = widget.appState.ws.events.listen(_onWsEvent);

    if (SupabaseService.instance.isReady &&
        !widget.thread.id.startsWith('local_')) {
      _sbChannel = SupabaseService.instance.subscribeToThreadMessages(
        widget.thread.id,
        (incoming) {
          if (!mounted) return;
          if (!_messages.any((m) => m.id == incoming.id)) {
            setState(() => _messages.add(incoming));
            _persistLocalMessages(_messages);
            _scrollToBottom();
          }
        },
      );
    }

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_screening.active && _screening.isPlaying && mounted) {
        setState(() => _localPositionSec += 1.0);
      }
    });
  }

  @override
  void dispose() {
    if (_inVoice) {
      widget.appState.ws.send({
        'type': 'voice.leave',
        'threadId': widget.thread.id,
      });
    }
    widget.appState.ws.leaveRoom(widget.thread.id);
    _wsSub?.cancel();
    if (_sbChannel != null && SupabaseService.instance.isReady) {
      SupabaseService.instance.client.removeChannel(_sbChannel!);
    }
    _tickTimer?.cancel();
    _typingClearTimer?.cancel();
    _typingDebounce?.cancel();
    _recordTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<List<ChatMessage>> _loadLocalCachedMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localMsgsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _persistLocalMessages(List<ChatMessage> msgs) async {
    final prefs = await SharedPreferences.getInstance();
    final toSave = msgs.length > 80 ? msgs.sublist(msgs.length - 80) : msgs;
    final serialized = toSave
        .map(
          (m) => {
            'id': m.id,
            'threadId': m.threadId,
            'senderUserId': m.senderUserId,
            'senderMemberId': m.senderMemberId,
            'senderName': m.senderName,
            'senderAvatarColor': m.senderAvatarColor,
            'senderAvatarCharacter': m.senderAvatarCharacter,
            'senderFrameId': m.senderFrameId,
            'bubbleId': m.bubbleId,
            'messageType': m.messageType,
            'content': m.content,
            'mediaUrl': m.mediaUrl,
            'durationSec': m.durationSec,
            'replyToMessageId': m.replyToMessageId,
            'createdAt': m.createdAt.toIso8601String(),
          },
        )
        .toList();
    await prefs.setString(_localMsgsKey, jsonEncode(serialized));
  }

  List<ChatMessage> _starterSeedMessages() {
    final now = DateTime.now();
    return [
      ChatMessage(
        id: '${widget.thread.id}_sys_1',
        threadId: widget.thread.id,
        senderUserId: 'system',
        senderName: 'Sistema',
        senderAvatarColor: '#5B5BD6',
        messageType: 'system',
        content: 'Los mensajes de esta comunidad están activos en tiempo real.',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      ChatMessage(
        id: '${widget.thread.id}_seed_1',
        threadId: widget.thread.id,
        senderUserId: 'seed_sofia',
        senderName: 'Sofía M.',
        senderAvatarColor: '#7C83FF',
        senderAvatarCharacter: 'kitsune',
        messageType: 'text',
        content:
            '¡Hola a todos! Bienvenidos al grupo "${ReIcons.cleanLabel(widget.thread.title)}". ¿Nos organizamos aquí para el próximo encuentro?',
        createdAt: now.subtract(const Duration(minutes: 42)),
      ),
      ChatMessage(
        id: '${widget.thread.id}_seed_2',
        threadId: widget.thread.id,
        senderUserId: 'seed_mateo',
        senderName: 'Mateo R.',
        senderAvatarColor: '#10B981',
        senderAvatarCharacter: 'samurai',
        messageType: 'text',
        content:
            'De una. También podemos abrir la Sala de Música con Spotify o Cine HD desde los íconos de arriba.',
        createdAt: now.subtract(const Duration(minutes: 15)),
      ),
    ];
  }

  Future<void> _loadHistory() async {
    final localCached = await _loadLocalCachedMessages();
    if (SupabaseService.instance.isReady &&
        !widget.thread.id.startsWith('local_')) {
      try {
        final sbMsgs =
            await SupabaseService.instance.fetchChatMessages(widget.thread.id);
        if (!mounted) return;
        final merged = sbMsgs.isNotEmpty
            ? sbMsgs
            : (localCached.isNotEmpty ? localCached : _starterSeedMessages());
        setState(() {
          _messages = merged;
          _loading = false;
        });
        if (merged.isNotEmpty) _persistLocalMessages(merged);
        _scrollToBottom();
        return;
      } catch (_) {}
    }
    try {
      final res = await widget.appState.api.get(
        '/api/v1/chats/${widget.thread.id}/messages',
      );
      final list = ((res['items'] as List?) ?? const [])
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final threadMap = res['thread'] as Map?;
      if (!mounted) return;
      final merged = list.isNotEmpty ? list : localCached;
      setState(() {
        _messages = merged;
        if (threadMap != null && threadMap['screening'] is Map) {
          _screening = ScreeningState.fromJson(
            Map<String, dynamic>.from(threadMap['screening'] as Map),
          );
          _localPositionSec = _screening.positionSec;
        }
        _loading = false;
      });
      if (merged.isNotEmpty) _persistLocalMessages(merged);
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      final fallback =
          localCached.isNotEmpty ? localCached : _starterSeedMessages();
      setState(() {
        _messages = fallback;
        _loading = false;
      });
      _scrollToBottom();
    }
  }

  void _onWsEvent(Map<String, dynamic> ev) {
    if (ev['threadId'] != widget.thread.id) return;
    switch (ev['type']) {
      case 'room.joined':
        if (ev['screening'] is Map) {
          setState(() {
            _screening = ScreeningState.fromJson(
              Map<String, dynamic>.from(ev['screening'] as Map),
            );
            _localPositionSec = _screening.positionSec;
            _voiceRoster = ((ev['voiceRoster'] as List?) ?? const [])
                .map(
                  (e) => VoiceParticipant.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList();
          });
        }
        break;
      case 'chat.message':
        if (ev['message'] is Map) {
          final incoming = ChatMessage.fromJson(
            Map<String, dynamic>.from(ev['message'] as Map),
          );
          if (!_messages.any((m) => m.id == incoming.id)) {
            setState(() => _messages.add(incoming));
            _persistLocalMessages(_messages);
            _scrollToBottom();
          }
        }
        break;
      case 'chat.typing':
        final name = ev['displayName'] as String?;
        final isTyping = ev['isTyping'] == true;
        setState(() => _typingUser = isTyping ? name : null);
        _typingClearTimer?.cancel();
        if (isTyping) {
          _typingClearTimer = Timer(const Duration(seconds: 3), () {
            if (mounted) setState(() => _typingUser = null);
          });
        }
        break;
      case 'screening.state':
        if (ev['screening'] is Map) {
          setState(() {
            _screening = ScreeningState.fromJson(
              Map<String, dynamic>.from(ev['screening'] as Map),
            );
            _localPositionSec = _screening.positionSec;
          });
        }
        break;
      case 'voice.roster':
        setState(() {
          _voiceRoster = ((ev['voiceRoster'] as List?) ?? const [])
              .map(
                (e) => VoiceParticipant.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
        });
        break;
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 90,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage({
    String? customContent,
    String messageType = 'text',
    String? mediaUrl,
    int? durationSec,
  }) async {
    if (_isSending) return;
    final text = (customContent ?? _msgCtrl.text).trim();
    if (text.isEmpty && (mediaUrl == null || mediaUrl.isEmpty)) return;
    if (customContent == null) _msgCtrl.clear();

    final replyId = _replyTo?.id;
    setState(() {
      _isSending = true;
      _replyTo = null;
      _showStickers = false;
    });

    try {
      // 1. Primary cloud path: Supabase Realtime Postgres (instant across real phones!)
      if (SupabaseService.instance.isReady &&
          SupabaseService.instance.authUser != null &&
          !widget.thread.id.startsWith('local_')) {
        try {
          final user = widget.appState.currentUser;
          final saved = await SupabaseService.instance.sendChatMessage(
            threadId: widget.thread.id,
            senderName: user?.globalName ?? 'Explorador Nexus',
            senderAvatarColor: user?.avatarColor ?? '#5B5BD6',
            senderAvatarCharacter: user?.avatarCharacter ?? 'kitsune',
            content: text,
            messageType: messageType,
            mediaUrl: mediaUrl,
            durationSec: durationSec,
            replyToMessageId: replyId,
          );
          if (mounted && !_messages.any((m) => m.id == saved.id)) {
            setState(() => _messages.add(saved));
            await _persistLocalMessages(_messages);
            _scrollToBottom();
          }
          return;
        } catch (_) {}
      }

      if (widget.appState.ws.isConnected &&
          !widget.thread.id.startsWith('local_')) {
        widget.appState.ws.send({
          'type': 'chat.send',
          'threadId': widget.thread.id,
          'clientMsgId': 'c_${DateTime.now().millisecondsSinceEpoch}',
          'messageType': messageType,
          'content': text,
          'mediaUrl': ?mediaUrl,
          'durationSec': ?durationSec,
          'replyToMessageId': replyId,
        });
        return;
      }

      // Try HTTP REST endpoint; if offline/local thread, save locally
      try {
        if (!widget.thread.id.startsWith('local_')) {
          final res = await widget.appState.api.post(
            '/api/v1/chats/${widget.thread.id}/messages',
            body: {
              'content': text,
              'messageType': messageType,
              'mediaUrl': ?mediaUrl,
              'durationSec': ?durationSec,
              'replyToMessageId': replyId,
            },
          );
          final saved = ChatMessage.fromJson(
            Map<String, dynamic>.from(res['message'] as Map),
          );
          if (mounted && !_messages.any((m) => m.id == saved.id)) {
            setState(() => _messages.add(saved));
            _persistLocalMessages(_messages);
            _scrollToBottom();
          }
          return;
        }
      } catch (_) {}

      // Local optimistic + persisted message
      final user = widget.appState.currentUser;
      final localMsg = ChatMessage(
        id: 'local_msg_${DateTime.now().millisecondsSinceEpoch}',
        threadId: widget.thread.id,
        senderUserId: user?.id ?? 'me',
        senderName: user?.globalName ?? 'Tú',
        senderAvatarColor: user?.avatarColor ?? '#5B5BD6',
        senderAvatarCharacter: user?.avatarCharacter ?? 'kitsune',
        messageType: messageType,
        content: text,
        mediaUrl: mediaUrl,
        durationSec: durationSec,
        replyToMessageId: replyId,
        createdAt: DateTime.now(),
      );
      if (mounted) {
        setState(() => _messages.add(localMsg));
        await _persistLocalMessages(_messages);
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar el mensaje: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    setState(() => _uploadingImage = true);
    try {
      final url = await MediaUploader.pickAndUploadImage(widget.appState.api);
      if (url != null) {
        await _sendMessage(
          customContent: 'Imagen compartida',
          messageType: 'image',
          mediaUrl: url,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingImage = false);
    }
  }

  void _toggleVoiceNoteRecord() {
    if (_recordingVoice) {
      _recordTimer?.cancel();
      final dur = _recordSec < 1 ? 1 : _recordSec;
      setState(() {
        _recordingVoice = false;
        _recordSec = 0;
      });
      _sendMessage(
        customContent: 'Nota de voz (${dur}s)',
        messageType: 'voice_note',
        durationSec: dur,
      );
    } else {
      setState(() {
        _recordingVoice = true;
        _recordSec = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSec++);
      });
    }
  }

  void _addReaction(ChatMessage msg, String label) {
    setState(() {
      final map = _reactions.putIfAbsent(msg.id, () => {});
      map[label] = (map[label] ?? 0) + 1;
    });
  }

  void _showMessageActions(ChatMessage m) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quick reaction chips (zero Unicode emojis)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _reactionLabels
                      .map(
                        (label) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(
                              label == 'Me gusta'
                                  ? Icons.thumb_up_alt_outlined
                                  : label == 'Genial'
                                      ? Icons.auto_awesome_outlined
                                      : label == 'Aplauso'
                                          ? Icons.celebration_outlined
                                          : Icons.bolt_rounded,
                              size: 16,
                            ),
                            label: Text(label),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _addReaction(m, label);
                            },
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Responder'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _replyTo = m);
                },
              ),
              ListTile(
                leading: const Icon(Icons.push_pin_outlined),
                title: const Text('Fijar en el chat'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _pinnedMessage = m);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copiar texto'),
                onTap: () {
                  Navigator.pop(ctx);
                  Clipboard.setData(ClipboardData(text: m.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Mensaje copiado.')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAttachmentSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Compartir en el grupo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.spaceAround,
                children: [
                  _AttachOption(
                    icon: Icons.photo_library_outlined,
                    label: 'Galería',
                    color: StitchColors.indigo,
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickAndSendImage();
                    },
                  ),
                  _AttachOption(
                    icon: Icons.music_note_rounded,
                    label: 'Spotify',
                    color: const Color(0xFF1DB954),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MusicRoomScreen(
                            appState: widget.appState,
                            roomName: 'Música · ${ReIcons.cleanLabel(widget.thread.title)}',
                          ),
                        ),
                      );
                    },
                  ),
                  _AttachOption(
                    icon: Icons.theaters_rounded,
                    label: 'Cine HD',
                    color: StitchColors.gold,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CommunityCinemaScreen(
                            appState: widget.appState,
                          ),
                        ),
                      );
                    },
                  ),
                  _AttachOption(
                    icon: Icons.graphic_eq_rounded,
                    label: 'Voz',
                    color: StitchColors.emerald,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => VoiceRoomScreen(
                            appState: widget.appState,
                            communityName: ReIcons.cleanLabel(widget.thread.title),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGroupInfoSheet() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor:
                        widget.communityAccent.withValues(alpha: 0.18),
                    child: Icon(
                      Icons.groups_rounded,
                      color: widget.communityAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ReIcons.cleanLabel(widget.thread.title),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        Text(
                          widget.communitySubtitle ?? 'Grupo de comunidad',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (widget.thread.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  widget.thread.description,
                  style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 14),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.music_note_rounded,
                    color: Color(0xFF1DB954)),
                title: const Text('Abrir Sala de Música & Spotify'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MusicRoomScreen(
                        appState: widget.appState,
                        roomName: 'Música · ${ReIcons.cleanLabel(widget.thread.title)}',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.theaters_rounded,
                    color: StitchColors.gold),
                title: const Text('Abrir Sala de Cine HD'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CommunityCinemaScreen(
                        appState: widget.appState,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.ondemand_video_rounded,
                    color: widget.communityAccent),
                title: const Text('Configurar proyección en este chat'),
                onTap: () {
                  Navigator.pop(ctx);
                  _startOrEditScreeningDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _sendScreeningControl(
    String action, {
    double? pos,
    String? title,
    String? url,
  }) {
    widget.appState.ws.send({
      'type': 'screening.control',
      'threadId': widget.thread.id,
      'action': action,
      'positionSec': ?pos,
      'videoTitle': ?title,
      'videoUrl': ?url,
    });
  }

  Future<void> _startOrEditScreeningDialog() async {
    final titleCtrl = TextEditingController(
      text: _screening.videoTitle ?? 'Anime Openings 4K • Sesión Grupal',
    );
    final urlCtrl = TextEditingController(
      text: _screening.videoUrl ?? 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sala de Proyección Sincronizada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título del video / transmisión',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL de YouTube / Stream',
                ),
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
            child: const Text('Iniciar Proyección'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _sendScreeningControl(
        'set_media',
        title: titleCtrl.text.trim(),
        url: urlCtrl.text.trim(),
      );
    }
  }

  void _toggleVoiceSeat() {
    setState(() => _inVoice = !_inVoice);
    if (_inVoice) {
      widget.appState.ws.send({
        'type': 'voice.join',
        'threadId': widget.thread.id,
        'isMuted': _isMuted,
      });
    } else {
      widget.appState.ws.send({
        'type': 'voice.leave',
        'threadId': widget.thread.id,
      });
    }
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    widget.appState.ws.send({
      'type': 'voice.mute',
      'threadId': widget.thread.id,
      'isMuted': _isMuted,
    });
  }

  String _fmtSec(double s) {
    final total = s.round().clamp(0, 36000);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final sec = (total % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  String _datePillLabel(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'HOY';
    }
    final yest = now.subtract(const Duration(days: 1));
    if (local.year == yest.year &&
        local.month == yest.month &&
        local.day == yest.day) {
      return 'AYER';
    }
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final myUserId = widget.appState.currentUser?.id ?? 'me';

    final statusSubtitle = _typingUser != null
        ? '$_typingUser está escribiendo...'
        : _screening.active
            ? 'Proyección en vivo · ${_voiceRoster.length} en voz'
            : (widget.communitySubtitle != null
                ? '${widget.communitySubtitle} · En línea'
                : 'Comunidad activa · En línea');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: _showGroupInfoSheet,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor:
                      widget.communityAccent.withValues(alpha: 0.18),
                  child: Icon(
                    widget.thread.isMusicRoom
                        ? Icons.music_note_rounded
                        : widget.thread.threadType == 'private'
                            ? Icons.lock_outline_rounded
                            : Icons.groups_rounded,
                    size: 19,
                    color: widget.communityAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ReIcons.cleanLabel(widget.thread.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        statusSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _typingUser != null
                              ? StitchColors.emerald
                              : cs.onSurfaceVariant,
                          fontWeight: _typingUser != null
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Sala de Cine HD',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CommunityCinemaScreen(
                  appState: widget.appState,
                ),
              ),
            ),
            icon: const Icon(Icons.videocam_outlined, size: 22),
          ),
          IconButton(
            tooltip: _inVoice ? 'Salir de voz' : 'Llamada / Sala de Voz',
            onPressed: _toggleVoiceSeat,
            icon: Icon(
              _inVoice ? Icons.call_end_rounded : Icons.call_outlined,
              size: 21,
              color: _inVoice ? Colors.redAccent : null,
            ),
          ),
          IconButton(
            tooltip: 'Info del grupo',
            onPressed: _showGroupInfoSheet,
            icon: const Icon(Icons.info_outline_rounded, size: 21),
          ),
        ],
      ),
      body: Column(
        children: [
          // Compact Pinned Message Bar (only when pinned)
          if (_pinnedMessage != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
                border: Border(
                  bottom: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.push_pin_rounded,
                      size: 15, color: widget.communityAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_pinnedMessage!.senderName}: ${_pinnedMessage!.content}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _pinnedMessage = null),
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ],
              ),
            ),

          if (_screening.active) _buildScreeningPlayerDock(),
          if (_voiceRoster.isNotEmpty || _inVoice) _buildVoiceRosterBar(cs),

          // Messages Stream (WhatsApp clean canvas)
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      final showDatePill = i == 0 ||
                          !_isSameDay(_messages[i - 1].createdAt, m.createdAt);
                      final isMe = m.senderUserId == myUserId ||
                          m.senderUserId == 'me';

                      Widget messageWidget;
                      if (m.messageType == 'system') {
                        messageWidget = Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest
                                  .withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              m.content,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      } else {
                        messageWidget = _buildWhatsAppBubble(
                          context,
                          m,
                          isMe: isMe,
                          isDark: isDark,
                          cs: cs,
                        );
                      }

                      if (!showDatePill) return messageWidget;
                      return Column(
                        children: [
                          Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1F222A)
                                    : const Color(0xFFE7EAF2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _datePillLabel(m.createdAt),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          messageWidget,
                        ],
                      );
                    },
                  ),
          ),

          // Quoted reply bar (WhatsApp-style left color bar)
          if (_replyTo != null)
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
                border: Border(
                  left: BorderSide(color: widget.communityAccent, width: 4),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _replyTo!.senderName,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: widget.communityAccent,
                          ),
                        ),
                        Text(
                          _replyTo!.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => setState(() => _replyTo = null),
                  ),
                ],
              ),
            ),

          if (_showStickers)
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _stickers
                    .map(
                      (s) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: ActionChip(
                          label: Text(s),
                          onPressed: () => _sendMessage(
                            customContent: s,
                            messageType: 'sticker',
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

          // WhatsApp Floating Pill Composer Bar
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1A1D24)
                            : const Color(0xFFF1F3F8),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: cs.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Stickers rápidos',
                            onPressed: () =>
                                setState(() => _showStickers = !_showStickers),
                            icon: Icon(
                              Icons.sentiment_satisfied_outlined,
                              size: 22,
                              color: _showStickers
                                  ? widget.communityAccent
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                          Expanded(
                            child: _recordingVoice
                                ? Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 12),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.fiber_manual_record,
                                          color: Colors.redAccent,
                                          size: 13,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Grabando audio... ${_recordSec}s',
                                          style: const TextStyle(
                                            color: Colors.redAccent,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : TextField(
                                    controller: _msgCtrl,
                                    minLines: 1,
                                    maxLines: 4,
                                    decoration: const InputDecoration(
                                      hintText: 'Mensaje',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      if (!widget.thread.id.startsWith('local_') &&
                                          widget.appState.ws.isConnected) {
                                        _typingDebounce?.cancel();
                                        _typingDebounce = Timer(
                                          const Duration(milliseconds: 500),
                                          () {
                                            widget.appState.ws.send({
                                              'type': 'chat.typing',
                                              'threadId': widget.thread.id,
                                              'isTyping': v.trim().isNotEmpty,
                                            });
                                          },
                                        );
                                      }
                                    },
                                    onSubmitted: (_) => _sendMessage(),
                                  ),
                          ),
                          IconButton(
                            tooltip: 'Adjuntar',
                            onPressed: _uploadingImage ? null : _showAttachmentSheet,
                            icon: _uploadingImage
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    Icons.attach_file_rounded,
                                    size: 21,
                                    color: cs.onSurfaceVariant,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  // Circular Mic / Send morphing button (rebuilds ONLY this button on typing)
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _msgCtrl,
                    builder: (_, value, _) {
                      final hasText = value.text.trim().isNotEmpty;
                      return SizedBox(
                        width: 48,
                        height: 48,
                        child: Material(
                          color: _recordingVoice
                              ? Colors.redAccent
                              : widget.communityAccent,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _isSending
                                ? null
                                : (_recordingVoice
                                    ? _toggleVoiceNoteRecord
                                    : (hasText
                                        ? _sendMessage
                                        : _toggleVoiceNoteRecord)),
                            child: _isSending
                                ? const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    _recordingVoice
                                        ? Icons.send_rounded
                                        : (hasText
                                            ? Icons.send_rounded
                                            : Icons.mic_rounded),
                                    color: Colors.white,
                                    size: 21,
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWhatsAppBubble(
    BuildContext context,
    ChatMessage m, {
    required bool isMe,
    required bool isDark,
    required ColorScheme cs,
  }) {
    final quoted = m.replyToMessageId != null
        ? _messages.where((x) => x.id == m.replyToMessageId).firstOrNull
        : null;
    final customBubble = resolveChatBubbleStyle(m.bubbleId);
    final isSticker = m.messageType == 'sticker';
    final bubbleBg = isSticker
        ? widget.communityAccent.withValues(alpha: 0.22)
        : customBubble != null
            ? customBubble.bg
            : isMe
                ? widget.communityAccent
                : (isDark ? const Color(0xFF1D2028) : Colors.white);
    final bubbleTextColor = isSticker
        ? null
        : customBubble != null
            ? customBubble.text
            : isMe
                ? Colors.white
                : cs.onSurface;
    final reactions = _reactions[m.id];

    return Dismissible(
      key: ValueKey('swipe_${m.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        setState(() => _replyTo = m);
        return false;
      },
      background: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Icon(Icons.reply_rounded, color: widget.communityAccent),
        ),
      ),
      child: GestureDetector(
        onLongPress: () => _showMessageActions(m),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment:
                    isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!isMe) ...[
                    AvatarBadge(
                      name: m.senderName,
                      hexColor: m.senderAvatarColor,
                      characterId: m.senderAvatarCharacter,
                      radius: 14,
                      frameId: m.senderFrameId,
                    ),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
                      decoration: BoxDecoration(
                        color: bubbleBg,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(isMe ? 16 : 4),
                          topRight: Radius.circular(isMe ? 4 : 16),
                          bottomLeft: const Radius.circular(16),
                          bottomRight: const Radius.circular(16),
                        ),
                        border: isSticker
                            ? Border.all(color: widget.communityAccent)
                            : customBubble != null
                                ? Border.all(
                                    color: customBubble.border,
                                    width: 1.5,
                                  )
                                : (!isMe && !isDark
                                    ? Border.all(
                                        color: cs.outlineVariant
                                            .withValues(alpha: 0.4),
                                      )
                                    : null),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isMe)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                m.senderName,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: customBubble?.border ??
                                      parseHexColor(m.senderAvatarColor),
                                ),
                              ),
                            ),
                          if (quoted != null)
                            Container(
                              margin: const EdgeInsets.only(top: 2, bottom: 6),
                              padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? Colors.black.withValues(alpha: 0.22)
                                    : cs.surfaceContainerHighest
                                        .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(8),
                                border: Border(
                                  left: BorderSide(
                                    color: isMe
                                        ? Colors.white70
                                        : widget.communityAccent,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    quoted.senderName,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: isMe
                                          ? Colors.white
                                          : widget.communityAccent,
                                    ),
                                  ),
                                  Text(
                                    quoted.content,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isMe
                                          ? Colors.white70
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (m.messageType == 'image' && m.mediaUrl != null) ...[
                            EditorialCoverImage(
                              imageUrl: m.mediaUrl,
                              baseUrl: widget.appState.api.baseUrl,
                              category: 'comunidad',
                              height: 175,
                              width: 225,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            const SizedBox(height: 4),
                          ] else if (m.messageType == 'voice_note') ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setState(() {
                                      _playingVoiceMsgId =
                                          _playingVoiceMsgId == m.id
                                              ? null
                                              : m.id;
                                    });
                                  },
                                  icon: Icon(
                                    _playingVoiceMsgId == m.id
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_filled,
                                    color: bubbleTextColor ?? cs.primary,
                                  ),
                                ),
                                AnimatedEqualizer(
                                  color: bubbleTextColor ?? cs.primary,
                                  isPlaying: _playingVoiceMsgId == m.id,
                                  size: 15,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${m.durationSec ?? 5}s • Nota de voz',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: bubbleTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            Text(
                              m.content,
                              style: TextStyle(
                                fontSize: isSticker ? 17.5 : 14.5,
                                height: 1.32,
                                fontWeight: isSticker
                                    ? FontWeight.w800
                                    : FontWeight.normal,
                                color: bubbleTextColor,
                              ),
                            ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                m.createdAt
                                    .toLocal()
                                    .toString()
                                    .substring(11, 16),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isMe
                                      ? Colors.white.withValues(alpha: 0.78)
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                              if (isMe) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.done_all_rounded,
                                  size: 14,
                                  color: Color(0xFF7DD3FC),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (reactions != null && reactions.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(
                    top: 3,
                    left: isMe ? 0 : 38,
                    right: isMe ? 4 : 0,
                  ),
                  child: Wrap(
                    spacing: 5,
                    children: reactions.entries
                        .map(
                          (r) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              '${r.key} · ${r.value}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScreeningPlayerDock() {
    const mockDuration = 300.0;
    final clamped = _localPositionSec.clamp(0.0, mockDuration);
    final isMusic = widget.thread.isMusicRoom;
    final playlist = widget.thread.playlist;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF111521),
            widget.communityAccent.withValues(alpha: isMusic ? 0.36 : 0.45),
          ],
        ),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isMusic)
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.communityAccent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: AnimatedEqualizer(
                    color: Colors.white,
                    isPlaying: _screening.isPlaying,
                    size: 16,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'EN VIVO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMusic
                          ? 'SALA DE MÚSICA SINCRONIZADA'
                          : 'SALA DE PROYECCIÓN',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      _screening.videoTitle ??
                          (isMusic ? 'Música en vivo' : 'Proyección'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (isMusic && playlist.isNotEmpty)
                IconButton(
                  tooltip: 'Ver cola de pistas',
                  onPressed: () =>
                      setState(() => _showPlaylist = !_showPlaylist),
                  icon: Icon(
                    _showPlaylist
                        ? Icons.queue_music_rounded
                        : Icons.playlist_play_rounded,
                    color: Colors.white,
                  ),
                ),
              IconButton(
                tooltip: isMusic ? 'Detener música' : 'Detener proyección',
                onPressed: () => _sendScreeningControl('stop'),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white70,
                  size: 19,
                ),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                onPressed: () => _sendScreeningControl(
                  _screening.isPlaying ? 'pause' : 'play',
                  pos: _localPositionSec,
                ),
                icon: Icon(
                  _screening.isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_filled,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              if (isMusic && playlist.isNotEmpty)
                IconButton(
                  tooltip: 'Siguiente pista',
                  onPressed: () {
                    final curIdx = playlist.indexWhere(
                      (t) => t.title == (_screening.videoTitle ?? ''),
                    );
                    final next = playlist[(curIdx + 1) % playlist.length];
                    _sendScreeningControl(
                      'set_media',
                      title: next.title,
                      url: next.url,
                    );
                  },
                  icon: const Icon(
                    Icons.skip_next_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              Text(
                _fmtSec(_localPositionSec),
                style: const TextStyle(color: Colors.white70, fontSize: 11.5),
              ),
              Expanded(
                child: Slider(
                  value: clamped,
                  min: 0,
                  max: mockDuration,
                  activeColor: Colors.white,
                  inactiveColor: Colors.white24,
                  onChanged: (v) => setState(() => _localPositionSec = v),
                  onChangeEnd: (v) => _sendScreeningControl('seek', pos: v),
                ),
              ),
              const Text(
                '05:00',
                style: TextStyle(color: Colors.white54, fontSize: 11.5),
              ),
            ],
          ),
          if (isMusic && _showPlaylist && playlist.isNotEmpty) ...[
            const Divider(color: Colors.white12),
            SizedBox(
              height: 118,
              child: ListView.builder(
                itemCount: playlist.length,
                itemBuilder: (_, idx) {
                  final track = playlist[idx];
                  final isCurrent = track.title == _screening.videoTitle;
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: Icon(
                      isCurrent
                          ? Icons.graphic_eq_rounded
                          : Icons.music_note_outlined,
                      size: 18,
                      color: isCurrent ? Colors.white : Colors.white54,
                    ),
                    title: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent ? Colors.white : Colors.white70,
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                    ),
                    subtitle: Text(
                      track.artist,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    trailing: Text(
                      track.duration,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    onTap: () => _sendScreeningControl(
                      'set_media',
                      title: track.title,
                      url: track.url,
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVoiceRosterBar(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
      child: Row(
        children: [
          const Icon(
            Icons.graphic_eq_rounded,
            size: 18,
            color: Colors.greenAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _voiceRoster
                    .map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Chip(
                          avatar: AvatarBadge(
                            name: p.displayName,
                            hexColor: p.avatarColor,
                            radius: 11,
                          ),
                          label: Text(
                            p.displayName,
                            style: const TextStyle(fontSize: 12),
                          ),
                          deleteIcon: Icon(
                            p.isMuted
                                ? Icons.mic_off_rounded
                                : Icons.mic_rounded,
                            size: 14,
                            color: p.isMuted ? Colors.redAccent : Colors.green,
                          ),
                          onDeleted: () {},
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          if (_inVoice)
            IconButton.filledTonal(
              tooltip: _isMuted ? 'Activar micrófono' : 'Silenciar micrófono',
              onPressed: _toggleMute,
              icon: Icon(_isMuted ? Icons.mic_off_rounded : Icons.mic_rounded),
            ),
        ],
      ),
    );
  }
}

class _AttachOption extends StatelessWidget {
  const _AttachOption({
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
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
