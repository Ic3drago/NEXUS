import 'package:material_ui/material_ui.dart';

import '../../core/utils/bcuis_parser.dart';
import '../../core/utils/media_uploader.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// 03_Blog_Editor: Full Blog & Poll composer with [B][C][I][U][S] toolbar and Live Preview!
class BlogEditorScreen extends StatefulWidget {
  const BlogEditorScreen({
    super.key,
    required this.appState,
    required this.community,
    this.initialPostType = 'blog',
  });

  final AppState appState;
  final Community community;
  final String initialPostType; // 'blog' | 'poll'

  @override
  State<BlogEditorScreen> createState() => _BlogEditorScreenState();
}

class _BlogEditorScreenState extends State<BlogEditorScreen> {
  late String _postType;
  bool _previewMode = false;
  bool _submitting = false;

  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController(
    text: '[BC] Título Destacado de Sección\n\n[B] Introducción\nEscribe aquí tu blog usando las etiquetas de la barra superior.',
  );
  final _coverCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController(text: 'Blog, Comunidad');
  final List<TextEditingController> _pollCtrls = [
    TextEditingController(text: 'Opción A'),
    TextEditingController(text: 'Opción B'),
  ];

  @override
  void initState() {
    super.initState();
    _postType = widget.initialPostType;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _coverCtrl.dispose();
    _tagsCtrl.dispose();
    for (final c in _pollCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _insertTag(String tag, {String? customImgUrl}) {
    final text = _bodyCtrl.text;
    final sel = _bodyCtrl.selection;
    final insertPos = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final prefix = (insertPos == 0 || text[insertPos - 1] == '\n') ? '' : '\n';
    final snippet = tag == 'IMG'
        ? '$prefix[IMG=${customImgUrl ?? 'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=900&q=80'}]\n'
        : '$prefix[$tag] ';
    final updated = text.replaceRange(insertPos, insertPos, snippet);
    _bodyCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertPos + snippet.length),
    );
    setState(() {});
  }

  Future<void> _pickImage({required bool asCover}) async {
    try {
      final url = await MediaUploader.pickAndUploadImage(widget.appState.api);
      if (url == null || !mounted) return;
      if (asCover) {
        setState(() => _coverCtrl.text = url);
      } else {
        _insertTag('IMG', customImgUrl: url);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imagen subida desde galería.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _publish() async {
    if (_titleCtrl.text.trim().length < 3 || _bodyCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completa el título (mín. 3 letras) y el contenido.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final tags = _tagsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/posts',
        body: {
          'postType': _postType,
          'title': _titleCtrl.text.trim(),
          'bodyBcuis': _bodyCtrl.text,
          'coverImageUrl': _coverCtrl.text.trim().isEmpty ? null : _coverCtrl.text.trim(),
          'tags': tags,
          if (_postType == 'poll')
            'pollOptions': _pollCtrls
                .map((c) => c.text.trim())
                .where((s) => s.isNotEmpty)
                .toList(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_postType == 'poll' ? 'Nueva Encuesta' : 'Editor Blog [BCUIS]'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _previewMode = !_previewMode),
            icon: Icon(_previewMode ? Icons.edit_rounded : Icons.visibility_rounded),
            label: Text(_previewMode ? 'Editar' : 'Vista Previa'),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: _submitting ? null : _publish,
            child: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Publicar'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: _previewMode
          ? ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  _titleCtrl.text.isEmpty ? 'Sin título' : _titleCtrl.text,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const Divider(height: 24),
                BcuisBodyView(
                  body: _bodyCtrl.text,
                  baseUrl: widget.appState.api.baseUrl,
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'blog', label: Text('Blog [BCUIS]'), icon: Icon(Icons.article_outlined)),
                    ButtonSegment(value: 'poll', label: Text('Encuesta'), icon: Icon(Icons.poll_outlined)),
                  ],
                  selected: {_postType},
                  onSelectionChanged: (s) => setState(() => _postType = s.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título de la publicación',
                    hintText: 'Ej: Mi teoría sobre el próximo arco...',
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tag in const ['B', 'C', 'I', 'U', 'S', 'BC', 'BI', 'IMG'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text('[$tag]', style: const TextStyle(fontWeight: FontWeight.w800)),
                            onPressed: () => _insertTag(tag),
                          ),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.photo_library_rounded, size: 16),
                        label: const Text('Foto Galería'),
                        onPressed: () => _pickImage(asCover: false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    labelText: 'Contenido con formato [B][C][I][U][S]',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _coverCtrl,
                  decoration: InputDecoration(
                    labelText: 'Portada (URL o sube desde galería)',
                    prefixIcon: const Icon(Icons.image_outlined),
                    suffixIcon: IconButton(
                      tooltip: 'Subir portada desde galería',
                      onPressed: () => _pickImage(asCover: true),
                      icon: const Icon(Icons.upload_file_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Etiquetas separadas por coma',
                    prefixIcon: Icon(Icons.tag_rounded),
                  ),
                ),
                if (_postType == 'poll') ...[
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Opciones de la Encuesta',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      TextButton.icon(
                        onPressed: _pollCtrls.length >= 6
                            ? null
                            : () => setState(() => _pollCtrls.add(TextEditingController())),
                        icon: const Icon(Icons.add),
                        label: const Text('Añadir opción'),
                      ),
                    ],
                  ),
                  for (var i = 0; i < _pollCtrls.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: _pollCtrls[i],
                        decoration: InputDecoration(labelText: 'Opción ${i + 1}'),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
