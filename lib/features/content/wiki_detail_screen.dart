import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bcuis_parser.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// 04_Wiki_Detalle: Encyclopedia entry with key-value attributes table, Golden Approved badge & .md export
class WikiDetailScreen extends StatefulWidget {
  const WikiDetailScreen({
    super.key,
    required this.appState,
    required this.community,
    required this.myProfile,
    required this.initialWiki,
  });

  final AppState appState;
  final Community community;
  final CommunityProfile myProfile;
  final PostItem initialWiki;

  @override
  State<WikiDetailScreen> createState() => _WikiDetailScreenState();
}

class _WikiDetailScreenState extends State<WikiDetailScreen> {
  late PostItem _wiki;

  @override
  void initState() {
    super.initState();
    _wiki = widget.initialWiki;
    _reload();
  }

  Future<void> _reload() async {
    try {
      final res = await widget.appState.api
          .get('/api/v1/communities/${widget.community.id}/posts/${_wiki.id}');
      if (mounted) {
        setState(() => _wiki = PostItem.fromJson(Map<String, dynamic>.from(res['post'] as Map)));
      }
    } catch (_) {}
  }

  Future<void> _submitToCatalog() async {
    try {
      final res = await widget.appState.api
          .post('/api/v1/communities/${widget.community.id}/posts/${_wiki.id}/submit-wiki');
      if (mounted) {
        setState(() => _wiki = PostItem.fromJson(Map<String, dynamic>.from(res['post'] as Map)));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wiki enviada a revisión para el Catálogo Dorado ⭐')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _approveGolden() async {
    try {
      await widget.appState.api.post(
        '/api/v1/communities/${widget.community.id}/acm/actions',
        body: {
          'actionType': 'approve_wiki',
          'targetType': 'post',
          'targetId': _wiki.id,
          'reason': 'Aprobada como Wiki Dorada desde ficha',
        },
      );
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('¡Wiki aprobada en el Catálogo Dorado! ⭐')),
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
          .get('/api/v1/communities/${widget.community.id}/posts/${_wiki.id}/export.md');
      final md = (res['markdown'] as String?) ?? '';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Respaldo Wiki en Markdown (.md)'),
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
                  const SnackBar(content: Text('Wiki .md copiada al portapapeles.')),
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

  @override
  Widget build(BuildContext context) {
    final isGolden = _wiki.isGoldenWiki;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Entrada Wiki'),
        actions: [
          IconButton(
            tooltip: 'Exportar Wiki a .md',
            onPressed: _exportMarkdown,
            icon: const Icon(Icons.download_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: (isGolden
                      ? const Color(0xFFD9A441)
                      : calmAccent(
                          parseHexColor(widget.community.primaryColor),
                          brightness: Theme.of(context).brightness,
                        ))
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (isGolden
                        ? const Color(0xFFD9A441)
                        : calmAccent(
                            parseHexColor(widget.community.primaryColor),
                            brightness: Theme.of(context).brightness,
                          ))
                    .withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isGolden
                          ? Icons.workspace_premium_rounded
                          : _wiki.wikiStatus == 'submitted'
                              ? Icons.schedule_rounded
                              : Icons.menu_book_outlined,
                      size: 16,
                      color: isGolden
                          ? const Color(0xFFD9A441)
                          : Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isGolden
                          ? 'Catálogo Dorado Aprobado'
                          : _wiki.wikiStatus == 'submitted'
                              ? 'En revisión para catálogo'
                              : 'Entrada Wiki',
                      style: TextStyle(
                        color: isGolden
                            ? const Color(0xFFD9A441)
                            : Theme.of(context).colorScheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _wiki.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                if (_wiki.author != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Curada por ${_wiki.author!.nickname}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_wiki.wikiAttributes.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tabla de Atributos',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    ..._wiki.wikiAttributes.entries.map(
                      (e) => Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                e.key,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(e.value),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: BcuisBodyView(
                body: _wiki.bodyBcuis,
                baseUrl: widget.appState.api.baseUrl,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.tonalIcon(
                onPressed: _exportMarkdown,
                icon: const Icon(Icons.code_rounded),
                label: const Text('Exportar respaldo .md'),
              ),
              if (!isGolden && _wiki.wikiStatus != 'submitted')
                FilledButton.icon(
                  onPressed: _submitToCatalog,
                  icon: const Icon(Icons.star_outline_rounded),
                  label: const Text('Enviar al Catálogo Dorado'),
                ),
              if (!isGolden && widget.myProfile.isStaff)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB8860B)),
                  onPressed: _approveGolden,
                  icon: const Icon(Icons.verified_rounded),
                  label: const Text('Aprobar Wiki (Staff ACM)'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
