import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';

class WikiEditorScreen extends StatefulWidget {
  const WikiEditorScreen({
    super.key,
    required this.appState,
    required this.community,
  });

  final AppState appState;
  final Community community;

  @override
  State<WikiEditorScreen> createState() => _WikiEditorScreenState();
}

class _WikiEditorScreenState extends State<WikiEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController(
    text: '[BC] Ficha Enciclopédica\n\n[B] Historia\nDescribe aquí el lore, habilidades o datos curiosos.',
  );
  final List<(TextEditingController, TextEditingController)> _attrs = [
    (TextEditingController(text: 'Categoría'), TextEditingController(text: 'Personaje')),
    (TextEditingController(text: 'Calificación'), TextEditingController(text: '★★★★★')),
  ];
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    for (final pair in _attrs) {
      pair.$1.dispose();
      pair.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _publish() async {
    if (_titleCtrl.text.trim().length < 3) return;
    setState(() => _saving = true);
    try {
      final map = <String, String>{};
      for (final pair in _attrs) {
        final k = pair.$1.text.trim();
        final v = pair.$2.text.trim();
        if (k.isNotEmpty && v.isNotEmpty) map[k] = v;
      }
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/posts',
        body: {
          'postType': 'wiki',
          'title': _titleCtrl.text.trim(),
          'bodyBcuis': _bodyCtrl.text,
          'wikiAttributes': map,
          'tags': ['Wiki'],
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva Entrada Wiki'),
        actions: [
          FilledButton(
            onPressed: _saving ? null : _publish,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Guardar Wiki'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre de la Entrada Wiki',
              hintText: 'Ej: Himmel el Héroe / Mi OC',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Tabla de Atributos Clave-Valor',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              TextButton.icon(
                onPressed: () => setState(
                  () => _attrs.add((TextEditingController(), TextEditingController())),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Añadir fila'),
              ),
            ],
          ),
          for (var i = 0; i < _attrs.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _attrs[i].$1,
                      decoration: const InputDecoration(hintText: 'Atributo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _attrs[i].$2,
                      decoration: const InputDecoration(hintText: 'Valor'),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyCtrl,
            maxLines: 9,
            decoration: const InputDecoration(
              labelText: 'Descripción detallada ([BCUIS] soportado)',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }
}
