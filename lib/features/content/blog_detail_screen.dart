import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bcuis_parser.dart';
import '../../core/utils/media_uploader.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../profile/community_profile_screen.dart';

/// 03_Blog_Reader: Full [BCUIS] reader + Likes + ACID Props (Coins) + Comments + Export .md + Report
class BlogDetailScreen extends StatefulWidget {
  const BlogDetailScreen({
    super.key,
    required this.appState,
    required this.community,
    required this.myProfile,
    required this.initialPost,
  });

  final AppState appState;
  final Community community;
  final CommunityProfile myProfile;
  final PostItem initialPost;

  @override
  State<BlogDetailScreen> createState() => _BlogDetailScreenState();
}

class _BlogDetailScreenState extends State<BlogDetailScreen> {
  late PostItem _post;
  List<CommentItem> _comments = [];
  bool _loadingComments = true;
  final _commentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _loadDetails();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    try {
      final results = await Future.wait([
        widget.appState.api.get('/api/v1/communities/${widget.community.id}/posts/${_post.id}'),
        widget.appState.api
            .get('/api/v1/communities/${widget.community.id}/posts/${_post.id}/comments'),
      ]);
      if (!mounted) return;
      setState(() {
        _post = PostItem.fromJson(Map<String, dynamic>.from(results[0]['post'] as Map));
        _comments = ((results[1]['items'] as List?) ?? const [])
            .map((e) => CommentItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _loadingComments = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  Future<void> _toggleLike() async {
    try {
      await widget.appState.api
          .post('/api/v1/communities/${widget.community.id}/posts/${_post.id}/like');
      await _loadDetails();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _givePropsDialog() async {
    int selectedAmount = 10;
    const presets = [5, 10, 25, 50, 100];
    final confirmed = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dar Props (Bonos de Monedas)',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Tu saldo actual: ${widget.appState.currentUser?.coinBalance ?? 0} Monedas',
                style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: presets
                    .map(
                      (amt) => ChoiceChip(
                        avatar: const Icon(Icons.monetization_on_rounded,
                            size: 16, color: Colors.amber),
                        label: Text('$amt'),
                        selected: selectedAmount == amt,
                        onSelected: (_) => setSheetState(() => selectedAmount = amt),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, selectedAmount),
                icon: const Icon(Icons.volunteer_activism_rounded),
                label: Text('Enviar $selectedAmount Monedas'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == null) return;

    try {
      final res = await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/posts/${_post.id}/props',
        body: {'amount': confirmed},
      );
      final newBal = (res['coinBalance'] as num?)?.toInt();
      if (newBal != null) widget.appState.updateCoinBalance(newBal);
      await _loadDetails();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enviaste $confirmed monedas de Props.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _exportMarkdown() async {
    try {
      final res = await widget.appState.api
          .get('/api/v1/communities/${widget.community.id}/posts/${_post.id}/export.md');
      final md = (res['markdown'] as String?) ?? '';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Exportación Markdown (.md)'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: SelectableText(
                md,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: md));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Markdown (.md) copiado al portapapeles.')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copiar .md'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _toggleFeature() async {
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/acm/actions',
        body: {
          'actionType': _post.isFeatured ? 'unfeature_post' : 'feature_post',
          'targetType': 'post',
          'targetId': _post.id,
          'reason': 'Acción directa desde lector',
        },
      );
      await _loadDetails();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _post.isFeatured
                  ? 'Publicación destacada en portada ⭐'
                  : 'Publicación retirada de destacados',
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

  Future<void> _reportPost() async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reportar Publicación'),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Motivo del reporte',
            hintText: 'Spam, contenido inapropiado, spoiler sin aviso...',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Enviar al Staff ACM'),
          ),
        ],
      ),
    );
    if (reason == null || reason.length < 3) return;
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/reports',
        body: {
          'targetType': 'post',
          'targetId': _post.id,
          'reason': reason,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reporte enviado al panel ACM de moderación.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    _commentCtrl.clear();
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/posts/${_post.id}/comments',
        body: {'body': text},
      );
      await _loadDetails();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMine = _post.author?.id == widget.myProfile.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(_post.postType == 'poll' ? 'Encuesta' : 'Blog'),
        actions: [
          IconButton(
            tooltip: 'Exportar a Markdown (.md)',
            onPressed: _exportMarkdown,
            icon: const Icon(Icons.download_rounded),
          ),
          if (widget.myProfile.isStaff)
            IconButton(
              tooltip: _post.isFeatured ? 'Quitar de Destacados' : 'Destacar en Portada',
              onPressed: _toggleFeature,
              icon: Icon(
                _post.isFeatured ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: _post.isFeatured ? cs.primary : null,
              ),
            ),
          IconButton(
            tooltip: 'Reportar contenido',
            onPressed: _reportPost,
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_post.coverImageUrl != null && _post.coverImageUrl!.isNotEmpty) ...[
                  EditorialCoverImage(
                    imageUrl: MediaUploader.resolveUrl(_post.coverImageUrl, widget.appState.api.baseUrl),
                    baseUrl: widget.appState.api.baseUrl,
                    category: 'community',
                    height: 210,
                    width: double.infinity,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  _post.title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                if (_post.author != null)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CommunityProfileScreen(
                          appState: widget.appState,
                          community: widget.community,
                          memberId: _post.author!.id,
                          myProfile: widget.myProfile,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        AvatarBadge(
                          name: _post.author!.nickname,
                          hexColor: _post.author!.avatarColor,
                          characterId: _post.author!.avatarCharacter,
                          isPremium: _post.author!.isPremium,
                          radius: 18,
                          level: _post.author!.level,
                          frameId: _post.author!.equippedFrameId,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _post.author!.nickname,
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${_post.author!.roleLabel} • ${_post.createdAt.toLocal().toString().substring(0, 16)}',
                                style: TextStyle(fontSize: 12, color: cs.outline),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 28),
                BcuisBodyView(
                  body: _post.bodyBcuis,
                  baseUrl: widget.appState.api.baseUrl,
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _toggleLike,
                          icon: Icon(
                            _post.isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: _post.isLiked ? Colors.pinkAccent : null,
                          ),
                          label: Text('${_post.likesCount}'),
                        ),
                        const SizedBox(width: 10),
                        if (!isMine)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.amber.shade700,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _givePropsDialog,
                            icon: const Icon(Icons.monetization_on_rounded, size: 18),
                            label: Text('Dar Props (${_post.propsTotal})'),
                          )
                        else
                          Chip(
                            avatar: const Icon(Icons.monetization_on_rounded,
                                size: 16, color: Colors.amber),
                            label: Text('${_post.propsTotal} Props recibidos'),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Comentarios (${_comments.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (_loadingComments)
                  const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                else if (_comments.isEmpty)
                  Text('Sé el primero en comentar.', style: TextStyle(color: cs.outline))
                else
                  ..._comments.map(
                    (c) => Card(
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
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(c.body),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Escribe un comentario...',
                        isDense: true,
                      ),
                      onSubmitted: (_) => _sendComment(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sendComment,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
