import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/mangadex_service.dart';
import '../../core/utils/external_actions.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';

/// Original NEXUS reading item supporting real local text/markdown files,
/// local image galleries (comics/manga), remote MangaDex chapters, or links.
class LibraryWork {
  const LibraryWork({
    required this.id,
    required this.title,
    required this.author,
    required this.format, // 'text' | 'comic' | 'remote_comic' | 'link'
    required this.pages, // text chunks, local image paths, or remote URLs
    this.externalUrl,
    this.currentPage = 0,
    this.bookmarks = const [],
    this.isFavorite = false,
    required this.addedAt,
  });

  final String id;
  final String title;
  final String author;
  final String format;
  final List<String> pages;
  final String? externalUrl;
  final int currentPage;
  final List<int> bookmarks;
  final bool isFavorite;
  final DateTime addedAt;

  LibraryWork copyWith({
    int? currentPage,
    List<int>? bookmarks,
    bool? isFavorite,
  }) {
    return LibraryWork(
      id: id,
      title: title,
      author: author,
      format: format,
      pages: pages,
      externalUrl: externalUrl,
      currentPage: currentPage ?? this.currentPage,
      bookmarks: bookmarks ?? this.bookmarks,
      isFavorite: isFavorite ?? this.isFavorite,
      addedAt: addedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'format': format,
        'pages': pages,
        'externalUrl': externalUrl,
        'currentPage': currentPage,
        'bookmarks': bookmarks,
        'isFavorite': isFavorite,
        'addedAt': addedAt.toIso8601String(),
      };

  factory LibraryWork.fromJson(Map<String, dynamic> j) => LibraryWork(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? 'Documento',
        author: (j['author'] as String?) ?? 'Archivo local',
        format: (j['format'] as String?) ?? 'text',
        pages: List<String>.from((j['pages'] as List?) ?? const []),
        externalUrl: j['externalUrl'] as String?,
        currentPage: (j['currentPage'] as num?)?.toInt() ?? 0,
        bookmarks: ((j['bookmarks'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        isFavorite: j['isFavorite'] == true,
        addedAt:
            DateTime.tryParse((j['addedAt'] as String?) ?? '') ?? DateTime.now(),
      );
}

/// NEXUS Library & Real MangaDex Reader.
/// Tabs:
/// - Explorar (MangaDex API pública en español: catálogo, búsqueda, capítulos y páginas reales)
/// - Mi Biblioteca (archivos locales .txt/.md, cómics en imágenes y enlaces guardados)
class YupLibraryScreen extends StatefulWidget {
  const YupLibraryScreen({super.key});

  @override
  State<YupLibraryScreen> createState() => _YupLibraryScreenState();
}

class _YupLibraryScreenState extends State<YupLibraryScreen> {
  static const _storageKey = 'nexus_real_library_v2';

  final _searchCtrl = TextEditingController();
  final _mangaSearchCtrl = TextEditingController();

  String _section = 'catalog'; // 'catalog' (MangaDex) | 'local' (Mi Biblioteca)
  bool _showSearch = false;
  String _filter = 'all';
  List<LibraryWork> _works = [];

  // MangaDex live state
  List<MangaDexItem> _mangaCatalog = [];
  bool _loadingCatalog = true;
  String? _catalogError;

  @override
  void initState() {
    super.initState();
    _loadLocal();
    _loadMangaCatalog();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _mangaSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMangaCatalog({String query = ''}) async {
    setState(() {
      _loadingCatalog = true;
      _catalogError = null;
    });
    try {
      final items = await MangaDexService.instance.fetchCatalog(query: query);
      if (!mounted) return;
      setState(() {
        _mangaCatalog = items;
        _loadingCatalog = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _catalogError = e.toString().replaceFirst('Exception: ', '');
        _loadingCatalog = false;
      });
    }
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => LibraryWork.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted) setState(() => _works = list);
    } catch (_) {}
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_works.map((w) => w.toJson()).toList()),
    );
  }

  void _updateWork(LibraryWork updated) {
    setState(() {
      _works = _works.map((w) => w.id == updated.id ? updated : w).toList();
    });
    _persist();
  }

  void _deleteWork(String id) {
    setState(() => _works.removeWhere((w) => w.id == id));
    _persist();
  }

  Future<void> _importTextFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['txt', 'md'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    String content = '';
    if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
      content = await File(file.path!).readAsString();
    }
    if (content.trim().isEmpty) return;

    final pages = _splitIntoPages(content);
    final title =
        file.name.replaceAll(RegExp(r'\.(txt|md)$', caseSensitive: false), '');
    final work = LibraryWork(
      id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      author: 'Archivo local (${file.extension?.toUpperCase() ?? 'TXT'})',
      format: 'text',
      pages: pages,
      addedAt: DateTime.now(),
    );
    setState(() {
      _works.insert(0, work);
      _section = 'local';
    });
    await _persist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$title" importado (${pages.length} páginas).')),
      );
    }
  }

  Future<void> _importComicImages() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La importación de imágenes locales está disponible en móvil/escritorio.',
          ),
        ),
      );
      return;
    }
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final paths = files
        .map((f) => f.path)
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toList();
    if (paths.isEmpty) return;

    final title = files.first.name
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .replaceAll('_', ' ');
    final work = LibraryWork(
      id: 'comic_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      author: 'Cómic local (${paths.length} páginas)',
      format: 'comic',
      pages: paths,
      addedAt: DateTime.now(),
    );
    setState(() {
      _works.insert(0, work);
      _section = 'local';
    });
    await _persist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$title" agregado (${paths.length} páginas).')),
      );
    }
  }

  Future<void> _addReadingLinkDialog() async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final urlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar enlace de lectura'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título del libro o cómic',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(
                  labelText: 'Autor o fuente (opcional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL de lectura (HTTPS)',
                  hintText: 'https://...',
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
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true ||
        titleCtrl.text.trim().isEmpty ||
        urlCtrl.text.trim().isEmpty) {
      return;
    }
    final work = LibraryWork(
      id: 'link_${DateTime.now().millisecondsSinceEpoch}',
      title: titleCtrl.text.trim(),
      author: authorCtrl.text.trim().isNotEmpty
          ? authorCtrl.text.trim()
          : 'Enlace externo',
      format: 'link',
      pages: const [],
      externalUrl: urlCtrl.text.trim(),
      addedAt: DateTime.now(),
    );
    setState(() {
      _works.insert(0, work);
      _section = 'local';
    });
    await _persist();
  }

  void _openAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Agregar a tu Biblioteca',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: const Text('Importar archivo de texto (.txt / .md)'),
                subtitle: const Text('Se divide en páginas para leer sin conexión'),
                onTap: () {
                  Navigator.pop(ctx);
                  _importTextFile();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Importar páginas de cómic (imágenes)'),
                subtitle: const Text('Lee en modo vertical u horizontal'),
                onTap: () {
                  Navigator.pop(ctx);
                  _importComicImages();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.add_link_rounded),
                title: const Text('Guardar enlace de lectura'),
                subtitle: const Text('Guarda tus recursos de lectura web'),
                onTap: () {
                  Navigator.pop(ctx);
                  _addReadingLinkDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _splitIntoPages(String raw) {
    const chunkSize = 1800;
    final clean = raw.replaceAll('\r\n', '\n').trim();
    if (clean.length <= chunkSize) return [clean];
    final pages = <String>[];
    var start = 0;
    while (start < clean.length) {
      var end = (start + chunkSize).clamp(0, clean.length);
      if (end < clean.length) {
        final breakIdx = clean.lastIndexOf('\n', end);
        if (breakIdx > start + 400) end = breakIdx;
      }
      pages.add(clean.substring(start, end).trim());
      start = end;
    }
    return pages.where((p) => p.isNotEmpty).toList();
  }

  void _openWork(LibraryWork w) {
    if (w.format == 'link' && w.externalUrl != null) {
      ExternalActions.openUrl(context, w.externalUrl!);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NexusReaderScreen(
          work: w,
          onUpdate: _updateWork,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Biblioteca y Lector',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
          ],
        ),
        actions: [
          if (_section == 'local')
            IconButton(
              tooltip: 'Buscar en biblioteca',
              onPressed: () => setState(() => _showSearch = !_showSearch),
              icon: Icon(
                _showSearch ? Icons.close_rounded : Icons.search_rounded,
                size: 21,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Importar',
              icon: Icons.add_rounded,
              expand: false,
              height: 36,
              onPressed: _openAddMenu,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: 'catalog',
                    icon: Icon(Icons.explore_outlined, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Manga en Español'),
                    ),
                  ),
                  ButtonSegment(
                    value: 'local',
                    icon: Icon(Icons.folder_outlined, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Mis Archivos'),
                    ),
                  ),
                ],
                selected: {_section},
                onSelectionChanged: (s) => setState(() => _section = s.first),
              ),
            ),
          ),
          Expanded(
            child: _section == 'catalog'
                ? _buildMangaDexCatalog(cs, accent)
                : _buildLocalLibrary(cs, accent),
          ),
        ],
      ),
    );
  }

  Widget _buildMangaDexCatalog(ColorScheme cs, Color accent) {
    return RefreshIndicator(
      onRefresh: () => _loadMangaCatalog(query: _mangaSearchCtrl.text),
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          TextField(
            controller: _mangaSearchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) => _loadMangaCatalog(query: v),
            decoration: InputDecoration(
              hintText: 'Buscar manga en español...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _mangaSearchCtrl.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _mangaSearchCtrl.clear();
                        _loadMangaCatalog();
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  : IconButton(
                      onPressed: () =>
                          _loadMangaCatalog(query: _mangaSearchCtrl.text),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          if (_loadingCatalog)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_catalogError != null)
            StitchCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off_rounded, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    _catalogError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () =>
                        _loadMangaCatalog(query: _mangaSearchCtrl.text),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            )
          else if (_mangaCatalog.isEmpty)
            StitchCard(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No se encontraron títulos en español para esta búsqueda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
                childAspectRatio: 0.62,
              ),
              itemCount: _mangaCatalog.length,
              itemBuilder: (_, i) {
                final item = _mangaCatalog[i];
                return PressScale(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MangaDexDetailScreen(manga: item),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              EditorialCoverImage(
                                imageUrl: item.coverUrl,
                                category: 'anime',
                                httpHeaders: MangaDexService.imageHeaders,
                              ),
                              Positioned(
                                left: 8,
                                top: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    item.status == 'completed'
                                        ? 'COMPLETO'
                                        : 'EN EMISIÓN',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          height: 1.2,
                        ),
                      ),
                      if (item.tags.isNotEmpty)
                        Text(
                          item.tags.take(2).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLocalLibrary(ColorScheme cs, Color accent) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _works.where((w) {
      if (_filter == 'text' && w.format != 'text') return false;
      if (_filter == 'comic' && w.format != 'comic') return false;
      if (_filter == 'link' && w.format != 'link') return false;
      if (_filter == 'fav' && !w.isFavorite) return false;
      if (q.isNotEmpty &&
          !w.title.toLowerCase().contains(q) &&
          !w.author.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        if (_showSearch) ...[
          TextField(
            controller: _searchCtrl,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Buscar en tus archivos y enlaces...',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 12),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              StitchFilterPill(
                label: 'Todo',
                selected: _filter == 'all',
                onTap: () => setState(() => _filter = 'all'),
              ),
              const SizedBox(width: 8),
              StitchFilterPill(
                label: 'Lectura (.txt / .md)',
                selected: _filter == 'text',
                onTap: () => setState(() => _filter = 'text'),
              ),
              const SizedBox(width: 8),
              StitchFilterPill(
                label: 'Cómics',
                selected: _filter == 'comic',
                onTap: () => setState(() => _filter = 'comic'),
              ),
              const SizedBox(width: 8),
              StitchFilterPill(
                label: 'Enlaces',
                selected: _filter == 'link',
                onTap: () => setState(() => _filter = 'link'),
              ),
              const SizedBox(width: 8),
              StitchFilterPill(
                label: 'Favoritos',
                selected: _filter == 'fav',
                onTap: () => setState(() => _filter = 'fav'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          StitchCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.auto_stories_outlined, size: 38, color: accent),
                const SizedBox(height: 12),
                const Text(
                  'Aún no importaste archivos locales',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  'Importa archivos (.txt, .md o páginas de cómic en imágenes) o guarda enlaces para leer en modo vertical u horizontal con marcadores.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                StitchGlowButton(
                  label: 'Importar archivo o enlace',
                  icon: Icons.upload_file_rounded,
                  onPressed: _openAddMenu,
                ),
              ],
            ),
          )
        else
          for (final w in filtered) ...[
            PressScale(
              onTap: () => _openWork(w),
              child: StitchCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 58,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        w.format == 'comic'
                            ? Icons.collections_outlined
                            : w.format == 'link'
                                ? Icons.link_rounded
                                : Icons.menu_book_rounded,
                        color: accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            w.pages.isNotEmpty
                                ? '${w.author} · Pág. ${w.currentPage + 1}/${w.pages.length}'
                                : w.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          if (w.bookmarks.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${w.bookmarks.length} marcador(es) guardado(s)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Favorito',
                      onPressed: () =>
                          _updateWork(w.copyWith(isFavorite: !w.isFavorite)),
                      icon: Icon(
                        w.isFavorite
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: w.isFavorite ? accent : cs.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Eliminar',
                      onPressed: () => _deleteWork(w.id),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: cs.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

/// MangaDex Title Detail & Chapters Screen
class MangaDexDetailScreen extends StatefulWidget {
  const MangaDexDetailScreen({super.key, required this.manga});

  final MangaDexItem manga;

  @override
  State<MangaDexDetailScreen> createState() => _MangaDexDetailScreenState();
}

class _MangaDexDetailScreenState extends State<MangaDexDetailScreen> {
  List<MangaDexChapter> _chapters = [];
  bool _loading = true;
  bool _openingChapter = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  Future<void> _loadChapters() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await MangaDexService.instance.fetchChapters(widget.manga.id);
      if (!mounted) return;
      setState(() {
        _chapters = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _openChapterAt(int chapterIndex) async {
    if (_openingChapter ||
        chapterIndex < 0 ||
        chapterIndex >= _chapters.length) {
      return;
    }
    final ch = _chapters[chapterIndex];
    setState(() => _openingChapter = true);
    try {
      final pageUrls = await MangaDexService.instance.fetchChapterPages(ch.id);
      if (!mounted) return;
      setState(() => _openingChapter = false);
      if (pageUrls.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Este capítulo no tiene páginas alojadas disponibles.'),
          ),
        );
        return;
      }

      final work = LibraryWork(
        id: 'md_${ch.id}',
        title: '${widget.manga.title} · ${ch.displayLabel}',
        author: 'MangaDex (${ch.language.toUpperCase()})',
        format: 'remote_comic',
        pages: pageUrls,
        addedAt: DateTime.now(),
      );

      final navAction = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => NexusReaderScreen(
            work: work,
            initialHorizontal: false, // Webtoon vertical default for manga
            hasPreviousChapter: chapterIndex > 0,
            hasNextChapter: chapterIndex < _chapters.length - 1,
            onUpdate: (_) {},
          ),
        ),
      );

      if (!mounted) return;
      if (navAction == 'next') {
        _openChapterAt(chapterIndex + 1);
      } else if (navAction == 'prev') {
        _openChapterAt(chapterIndex - 1);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _openingChapter = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final m = widget.manga;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          m.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _loadChapters,
            color: accent,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EditorialCoverImage(
                      imageUrl: m.coverUrl,
                      category: 'anime',
                      width: 112,
                      height: 162,
                      borderRadius: BorderRadius.circular(14),
                      httpHeaders: MangaDexService.imageHeaders,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StitchBadge(
                                label: m.status == 'completed'
                                    ? 'COMPLETO'
                                    : 'EN EMISIÓN',
                                color: accent,
                              ),
                              if (m.year != null)
                                StitchBadge(
                                  label: '${m.year}',
                                  color: StitchColors.indigo,
                                ),
                            ],
                          ),
                          if (m.tags.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              m.tags.join(' · '),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (_chapters.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            StitchGlowButton(
                              label: 'Leer Cap. ${_chapters.first.chapter.isNotEmpty ? _chapters.first.chapter : '1'}',
                              icon: Icons.play_arrow_rounded,
                              height: 40,
                              onPressed: () => _openChapterAt(0),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  m.description,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Capítulos en Español',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (!_loading)
                      Text(
                        '${_chapters.length} disponibles',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  StitchCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: _loadChapters,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  )
                else if (_chapters.isEmpty)
                  StitchCard(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No hay capítulos alojados disponibles en español para este título.',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                else
                  for (var i = 0; i < _chapters.length; i++) ...[
                    PressScale(
                      onTap: () => _openChapterAt(i),
                      child: StitchCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _chapters[i].displayLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_chapters[i].language.toUpperCase()} · ${_chapters[i].pagesCount} páginas',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: cs.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
          if (_openingChapter)
            Container(
              color: Colors.black.withValues(alpha: 0.55),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(
                      'Cargando páginas del capítulo...',
                      style: TextStyle(color: Colors.white),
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

/// Minimalist, distraction-free NEXUS Reader with Vertical (Webtoon) / Horizontal (Paginated)
/// modes, per-image loading & retry handling, font size controls, and persistent bookmarks.
class NexusReaderScreen extends StatefulWidget {
  const NexusReaderScreen({
    super.key,
    required this.work,
    required this.onUpdate,
    this.initialHorizontal = true,
    this.hasPreviousChapter = false,
    this.hasNextChapter = false,
  });

  final LibraryWork work;
  final ValueChanged<LibraryWork> onUpdate;
  final bool initialHorizontal;
  final bool hasPreviousChapter;
  final bool hasNextChapter;

  @override
  State<NexusReaderScreen> createState() => _NexusReaderScreenState();
}

class _NexusReaderScreenState extends State<NexusReaderScreen> {
  late LibraryWork _work;
  late PageController _pageCtrl;
  late bool _horizontalMode;
  double _fontSize = 16.5;
  int _readerTheme = 0; // 0 dark | 1 sepia | 2 light

  @override
  void initState() {
    super.initState();
    _work = widget.work;
    _horizontalMode = widget.initialHorizontal;
    _pageCtrl = PageController(initialPage: _work.currentPage);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _setPage(int index) {
    if (index == _work.currentPage) return;
    final next = _work.copyWith(currentPage: index);
    setState(() => _work = next);
    widget.onUpdate(next);
  }

  void _toggleBookmark() {
    final page = _work.currentPage;
    final list = List<int>.from(_work.bookmarks);
    if (list.contains(page)) {
      list.remove(page);
    } else {
      list.add(page);
      list.sort();
    }
    final next = _work.copyWith(bookmarks: list);
    setState(() => _work = next);
    widget.onUpdate(next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          list.contains(page)
              ? 'Marcador guardado en página ${page + 1}.'
              : 'Marcador quitado de página ${page + 1}.',
        ),
        duration: const Duration(milliseconds: 1100),
      ),
    );
  }

  void _openBookmarksSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Marcadores guardados',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 10),
              if (_work.bookmarks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Aún no guardaste marcadores en este documento.'),
                )
              else
                for (final b in _work.bookmarks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_rounded),
                    title: Text('Página ${b + 1}'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _setPage(b);
                      if (_horizontalMode && _pageCtrl.hasClients) {
                        _pageCtrl.jumpToPage(b);
                      }
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = StitchColors.accent(context);
    final bg = switch (_readerTheme) {
      1 => const Color(0xFFF6EFE2),
      2 => Colors.white,
      _ => const Color(0xFF0E0E10),
    };
    final fg =
        _readerTheme == 0 ? const Color(0xFFE7E7EC) : const Color(0xFF1A1B1F);
    final isBookmarked = _work.bookmarks.contains(_work.currentPage);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _work.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            Text(
              'Página ${_work.currentPage + 1} de ${_work.pages.length}',
              style: TextStyle(fontSize: 11, color: fg.withValues(alpha: 0.65)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _horizontalMode
                ? 'Cambiar a lectura vertical (Webtoon)'
                : 'Cambiar a lectura horizontal',
            onPressed: () => setState(() => _horizontalMode = !_horizontalMode),
            icon: Icon(
              _horizontalMode
                  ? Icons.view_day_outlined
                  : Icons.view_carousel_outlined,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'Guardar marcador',
            onPressed: _toggleBookmark,
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: isBookmarked ? accent : fg,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: 'Ver marcadores',
            onPressed: _openBookmarksSheet,
            icon: const Icon(Icons.bookmarks_outlined, size: 20),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              top: BorderSide(color: fg.withValues(alpha: 0.12)),
            ),
          ),
          child: Row(
            children: [
              if (widget.hasPreviousChapter)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop('prev'),
                  icon: Icon(Icons.chevron_left_rounded, size: 18, color: fg),
                  label: Text('Ant.', style: TextStyle(color: fg, fontSize: 12)),
                ),
              if (_work.format == 'text') ...[
                IconButton(
                  tooltip: 'Reducir letra',
                  onPressed: () => setState(
                    () => _fontSize = (_fontSize - 1.5).clamp(12, 26),
                  ),
                  icon: Icon(Icons.text_decrease_rounded, size: 19, color: fg),
                ),
                IconButton(
                  tooltip: 'Aumentar letra',
                  onPressed: () => setState(
                    () => _fontSize = (_fontSize + 1.5).clamp(12, 26),
                  ),
                  icon: Icon(Icons.text_increase_rounded, size: 19, color: fg),
                ),
              ],
              IconButton(
                tooltip: 'Tema de lectura',
                onPressed: () =>
                    setState(() => _readerTheme = (_readerTheme + 1) % 3),
                icon: Icon(Icons.contrast_rounded, size: 19, color: fg),
              ),
              const Spacer(),
              Text(
                _horizontalMode ? 'Horizontal' : 'Webtoon',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg.withValues(alpha: 0.72),
                ),
              ),
              if (widget.hasNextChapter) ...[
                const SizedBox(width: 6),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => Navigator.of(context).pop('next'),
                  child: const Text('Siguiente cap.', style: TextStyle(fontSize: 12)),
                ),
              ],
            ],
          ),
        ),
      ),
      body: _work.pages.isEmpty
          ? Center(
              child: Text('Sin contenido legible.', style: TextStyle(color: fg)),
            )
          : _horizontalMode
              ? PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _work.pages.length,
                  onPageChanged: _setPage,
                  itemBuilder: (_, i) => _buildPageContent(i, fg),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _work.pages.length,
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _setPage(i),
                    child: _buildPageContent(i, fg, scrollable: false),
                  ),
                ),
    );
  }

  Widget _buildPageContent(int index, Color fg, {bool scrollable = true}) {
    final item = _work.pages[index];

    if (_work.format == 'remote_comic') {
      final pageWidget = _RemoteMangaPage(
        url: item,
        pageNumber: index + 1,
        foreground: fg,
        fitWidth: !scrollable,
      );
      return scrollable
          ? InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.5,
              child: Center(child: pageWidget),
            )
          : pageWidget;
    }

    if (_work.format == 'comic') {
      final img = Image.file(
        File(item),
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Center(
          child: Text(
            'No se pudo cargar la página ${index + 1}',
            style: TextStyle(color: fg),
          ),
        ),
      );
      return scrollable
          ? InteractiveViewer(child: Center(child: img))
          : Padding(padding: const EdgeInsets.only(bottom: 8), child: img);
    }

    final textWidget = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      child: SelectableText(
        item,
        style: TextStyle(
          color: fg,
          fontSize: _fontSize,
          height: 1.65,
        ),
      ),
    );
    return scrollable ? SingleChildScrollView(child: textWidget) : textWidget;
  }
}

/// Network manga page with individual loading progress and 1-tap retry on failure.
class _RemoteMangaPage extends StatefulWidget {
  const _RemoteMangaPage({
    required this.url,
    required this.pageNumber,
    required this.foreground,
    required this.fitWidth,
  });

  final String url;
  final int pageNumber;
  final Color foreground;
  final bool fitWidth;

  @override
  State<_RemoteMangaPage> createState() => _RemoteMangaPageState();
}

class _RemoteMangaPageState extends State<_RemoteMangaPage> {
  int _retryAttempt = 0;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      widget.url,
      key: ValueKey('${widget.url}_$_retryAttempt'),
      fit: widget.fitWidth ? BoxFit.fitWidth : BoxFit.contain,
      width: widget.fitWidth ? double.infinity : null,
      headers: MangaDexService.imageHeaders,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        final total = loadingProgress.expectedTotalBytes;
        final progress = total != null && total > 0
            ? loadingProgress.cumulativeBytesLoaded / total
            : null;
        return Container(
          height: 360,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(value: progress),
              const SizedBox(height: 10),
              Text(
                'Cargando página ${widget.pageNumber}...',
                style: TextStyle(
                  fontSize: 12,
                  color: widget.foreground.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 260,
          padding: const EdgeInsets.all(20),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_outlined,
                size: 36,
                color: widget.foreground.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 8),
              Text(
                'No se pudo cargar la página ${widget.pageNumber}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: widget.foreground.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => setState(() => _retryAttempt++),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        );
      },
    );
  }
}
