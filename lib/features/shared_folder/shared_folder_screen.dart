import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/media_uploader.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

class SharedFolderTab extends StatefulWidget {
  const SharedFolderTab({
    super.key,
    required this.appState,
    required this.community,
  });

  final AppState appState;
  final Community community;

  @override
  State<SharedFolderTab> createState() => _SharedFolderTabState();
}

class _SharedFolderTabState extends State<SharedFolderTab> {
  List<SharedAlbum> _albums = [];
  List<SharedMediaItem> _items = [];
  String? _selectedAlbumId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.appState.api.get(
        '/api/v1/communities/${widget.community.id}/shared-folder',
        query: {
          'albumId': ?_selectedAlbumId,
        },
      );
      if (!mounted) return;
      setState(() {
        _albums = ((res['albums'] as List?) ?? const [])
            .map((e) => SharedAlbum.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _items = ((res['items'] as List?) ?? const [])
            .map((e) => SharedMediaItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createAlbumDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo Álbum Compartido'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Nombre del álbum'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Crear')),
        ],
      ),
    );
    if (ok != true || titleCtrl.text.trim().length < 2) return;
    await widget.appState.api.post(
      '/api/v1/communities/${widget.community.id}/shared-folder/albums',
      body: {'title': titleCtrl.text.trim(), 'description': descCtrl.text.trim()},
    );
    await _load();
  }

  Future<void> _uploadPhotoDialog() async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    String? albumId = _selectedAlbumId;
    var uploading = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Subir a Carpeta Compartida'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          setDlg(() => uploading = true);
                          try {
                            final uploaded =
                                await MediaUploader.pickAndUploadImage(widget.appState.api);
                            if (uploaded != null) {
                              urlCtrl.text = uploaded;
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx)
                                  .showSnackBar(SnackBar(content: Text('$e')));
                            }
                          } finally {
                            setDlg(() => uploading = false);
                          }
                        },
                  icon: uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_rounded),
                  label: Text(uploading ? 'Subiendo...' : 'Elegir foto de galería'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'O pega URL de imagen',
                    hintText: 'https://... o /media/...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Título de la imagen'),
                ),
                if (_albums.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: albumId,
                    decoration: const InputDecoration(labelText: 'Álbum (opcional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Sin álbum específico')),
                      ..._albums.map(
                        (a) => DropdownMenuItem(value: a.id, child: Text(a.title)),
                      ),
                    ],
                    onChanged: (v) => setDlg(() => albumId = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Publicar Foto'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || urlCtrl.text.trim().isEmpty) return;

    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/shared-folder/items',
        body: {
          'title': titleCtrl.text.trim(),
          'imageUrl': urlCtrl.text.trim(),
          'albumId': ?albumId,
        },
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _toggleLike(SharedMediaItem item) async {
    await widget.appState.api
        .post('/api/v1/communities/${widget.community.id}/shared-folder/items/${item.id}/like');
    await _load();
  }

  void _openLightbox(SharedMediaItem item) {
    final url = MediaUploader.resolveUrl(item.imageUrl, widget.appState.api.baseUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.network(
              url,
              height: 300,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined, size: 42)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(
                          'Por ${item.uploader?.nickname ?? 'Miembro'}'
                          '${item.albumTitle != null ? ' • ${item.albumTitle}' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _toggleLike(item);
                    },
                    icon: Icon(
                      item.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: item.isLiked ? Colors.pinkAccent : null,
                    ),
                    label: Text('${item.likesCount}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = parseHexColor(widget.community.primaryColor);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _uploadPhotoDialog,
                  icon: const Icon(Icons.add_photo_alternate_rounded),
                  label: const Text('Subir Imagen'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _createAlbumDialog,
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                label: const Text('Álbum'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: _selectedAlbumId == null,
                  onSelected: (_) {
                    setState(() => _selectedAlbumId = null);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                for (final a in _albums)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${a.title} (${a.itemCount})'),
                      selected: _selectedAlbumId == a.id,
                      onSelected: (_) {
                        setState(() => _selectedAlbumId = a.id);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(
              child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text('Carpeta compartida vacía. ¡Sube la primera foto!'),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.88,
              ),
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final item = _items[i];
                final url = MediaUploader.resolveUrl(item.imageUrl, widget.appState.api.baseUrl);
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openLightbox(item),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: primary.withValues(alpha: 0.14),
                              child: const Icon(Icons.image_outlined, size: 36),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                              InkWell(
                                onTap: () => _toggleLike(item),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.isLiked
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 15,
                                      color: item.isLiked ? Colors.pinkAccent : null,
                                    ),
                                    const SizedBox(width: 3),
                                    Text('${item.likesCount}', style: const TextStyle(fontSize: 12)),
                                  ],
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
        ],
      ),
    );
  }
}
