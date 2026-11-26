import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';

class _DraftQuestion {
  final promptCtrl = TextEditingController();
  final optionCtrls = List.generate(4, (_) => TextEditingController());
  int correctIndex = 0;

  void dispose() {
    promptCtrl.dispose();
    for (final c in optionCtrls) {
      c.dispose();
    }
  }
}

class QuizEditorScreen extends StatefulWidget {
  const QuizEditorScreen({
    super.key,
    required this.appState,
    required this.community,
  });

  final AppState appState;
  final Community community;

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final List<_DraftQuestion> _drafts = [_DraftQuestion(), _DraftQuestion()];
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _publish() async {
    if (_titleCtrl.text.trim().length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agrega un título para tu Quiz.')),
      );
      return;
    }

    final payloadQuestions = <Map<String, dynamic>>[];
    for (final d in _drafts) {
      final opts = d.optionCtrls.map((c) => c.text.trim()).where((s) => s.isNotEmpty).toList();
      if (d.promptCtrl.text.trim().length < 3 || opts.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cada pregunta necesita enunciado y al menos 2 opciones.')),
        );
        return;
      }
      payloadQuestions.add({
        'prompt': d.promptCtrl.text.trim(),
        'options': opts,
        'correctIndex': d.correctIndex.clamp(0, opts.length - 1),
        'timeLimitSec': 15,
      });
    }

    setState(() => _saving = true);
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/quizzes',
        body: {
          'title': _titleCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
          'questions': payloadQuestions,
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
        title: const Text('Crear Quiz'),
        actions: [
          FilledButton(
            onPressed: _saving ? null : _publish,
            child: Text(_saving ? '...' : 'Publicar'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Título del Quiz'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(labelText: 'Descripción breve'),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < _drafts.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Pregunta #${i + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        if (_drafts.length > 2)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 19),
                            onPressed: () => setState(() {
                              _drafts.removeAt(i).dispose();
                            }),
                          ),
                      ],
                    ),
                    TextField(
                      controller: _drafts[i].promptCtrl,
                      decoration: const InputDecoration(hintText: 'Escribe la pregunta...'),
                    ),
                    const SizedBox(height: 10),
                    for (var j = 0; j < 4; j++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Marcar como respuesta correcta',
                              onPressed: () => setState(() => _drafts[i].correctIndex = j),
                              icon: Icon(
                                _drafts[i].correctIndex == j
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: _drafts[i].correctIndex == j ? Colors.green : null,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _drafts[i].optionCtrls[j],
                                decoration: InputDecoration(
                                  hintText: j < 2
                                      ? 'Opción ${j + 1} (obligatoria)'
                                      : 'Opción ${j + 1} (opcional)',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _drafts.length >= 15
                ? null
                : () => setState(() => _drafts.add(_DraftQuestion())),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Añadir otra pregunta'),
          ),
        ],
      ),
    );
  }
}
