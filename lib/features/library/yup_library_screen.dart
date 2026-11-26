import 'dart:convert';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/external_actions.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';

/// Free Book / Manga / Light Novel / User-Linked Work item (YupManga inspired)
class LibraryWork {
  const LibraryWork({
    required this.id,
    required this.title,
    required this.author,
    required this.format, // 'manga' | 'book' | 'novel' | 'webtoon'
    required this.status, // 'En emisión' | 'Completado' | 'Enlace Gratis'
    required this.genres,
    required this.synopsis,
    required this.coverUrl,
    required this.totalChapters,
    this.externalUrl,
    this.isUserLinked = false,
    this.isFavorite = false,
    this.lastReadChapter = 0,
    this.samplePages = const [],
  });

  final String id;
  final String title;
  final String author;
  final String format;
  final String status;
  final List<String> genres;
  final String synopsis;
  final String coverUrl;
  final int totalChapters;
  final String? externalUrl;
  final bool isUserLinked;
  final bool isFavorite;
  final int lastReadChapter;
  final List<String> samplePages;

  LibraryWork copyWith({
    bool? isFavorite,
    int? lastReadChapter,
  }) {
    return LibraryWork(
      id: id,
      title: title,
      author: author,
      format: format,
      status: status,
      genres: genres,
      synopsis: synopsis,
      coverUrl: coverUrl,
      totalChapters: totalChapters,
      externalUrl: externalUrl,
      isUserLinked: isUserLinked,
      isFavorite: isFavorite ?? this.isFavorite,
      lastReadChapter: lastReadChapter ?? this.lastReadChapter,
      samplePages: samplePages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'format': format,
        'status': status,
        'genres': genres,
        'synopsis': synopsis,
        'coverUrl': coverUrl,
        'totalChapters': totalChapters,
        'externalUrl': externalUrl,
        'isUserLinked': isUserLinked,
        'isFavorite': isFavorite,
        'lastReadChapter': lastReadChapter,
        'samplePages': samplePages,
      };

  factory LibraryWork.fromJson(Map<String, dynamic> j) => LibraryWork(
        id: j['id'] as String,
        title: j['title'] as String,
        author: (j['author'] as String?) ?? 'Autor comunitario',
        format: (j['format'] as String?) ?? 'manga',
        status: (j['status'] as String?) ?? 'Enlace Gratis',
        genres: List<String>.from((j['genres'] as List?) ?? const ['Gratis']),
        synopsis: (j['synopsis'] as String?) ?? '',
        coverUrl: (j['coverUrl'] as String?) ?? '',
        totalChapters: (j['totalChapters'] as num?)?.toInt() ?? 1,
        externalUrl: j['externalUrl'] as String?,
        isUserLinked: j['isUserLinked'] == true,
        isFavorite: j['isFavorite'] == true,
        lastReadChapter: (j['lastReadChapter'] as num?)?.toInt() ?? 0,
        samplePages: List<String>.from((j['samplePages'] as List?) ?? const []),
      );
}

const List<LibraryWork> _kStarterFreeCatalog = [
  LibraryWork(
    id: 'free_manga_edo',
    title: 'Crónicas de Edo Nocturno',
    author: 'Estudio Re:Amino · Open Manga',
    format: 'manga',
    status: 'En emisión',
    genres: ['Seinen', 'Fantasía', 'Gratis'],
    synopsis:
        'Un joven calígrafo descubre un cuaderno de tinta luminosa capaz de abrir portales entre los barrios nocturnos del antiguo Edo y el Tokio futurista.',
    coverUrl:
        'https://images.unsplash.com/photo-1578632767115-351597cf2477?auto=format&fit=crop&w=900&q=80',
    totalChapters: 12,
    externalUrl: 'https://mangaplus.shueisha.co.jp/updates',
    lastReadChapter: 2,
    samplePages: [
      'https://images.unsplash.com/photo-1542051841857-5f90071e7989?auto=format&fit=crop&w=1000&q=80',
      'https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=1000&q=80',
      'https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=1000&q=80',
    ],
  ),
  LibraryWork(
    id: 'free_book_rashomon',
    title: 'Rashōmon y Cuentos de Kioto',
    author: 'Ryūnosuke Akutagawa (Dominio Público)',
    format: 'book',
    status: 'Completado',
    genres: ['Clásico Japonés', 'Literatura', 'Gratis'],
    synopsis:
        'Relatos breves esenciales de la literatura japonesa moderna ambientados bajo la lluvia del portal Rashōmon. Lectura libre completa sin anuncios.',
    coverUrl:
        'https://images.unsplash.com/photo-1544947950-fa07a98d237f?auto=format&fit=crop&w=900&q=80',
    totalChapters: 6,
    externalUrl: 'https://www.gutenberg.org/',
    samplePages: [
      'Era un atardecer lluvioso frente al antiguo portón de Rashōmon. El sirviente esperaba a que amainara la tormenta mientras el viento arrastraba hojas secas por las escalinatas de piedra.\n\nEn aquella ciudad marcada por terremotos y silencios, cada sombra guardaba una decisión moral inesperada.',
      'Al subir los peldaños de madera desgastada, un destello cálido se filtró por la rendija de la torre superior. Lo que encontró allí cambiaría para siempre su manera de mirar la supervivencia y la compasión.',
    ],
  ),
  LibraryWork(
    id: 'free_webtoon_neon',
    title: 'Neon Samurai: Neo-Kansai',
    author: 'Colectivo InkWave (Creative Commons)',
    format: 'webtoon',
    status: 'En emisión',
    genres: ['Cyberpunk', 'Acción', 'Webtoon'],
    synopsis:
        'Lectura en formato cascada vertical optimizada para móvil. En el año 2094, mensajeros urbanos recorren azoteas iluminadas protegiendo archivos libres.',
    coverUrl:
        'https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=900&q=80',
    totalChapters: 18,
    externalUrl: 'https://www.webtoons.com/es/',
    samplePages: [
      'https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=1000&q=80',
      'https://images.unsplash.com/photo-1542051841857-5f90071e7989?auto=format&fit=crop&w=1000&q=80',
      'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1000&q=80',
    ],
  ),
  LibraryWork(
    id: 'free_book_sun_tzu',
    title: 'El Arte de la Guerra',
    author: 'Sun Tzu (Dominio Público)',
    format: 'book',
    status: 'Completado',
    genres: ['Filosofía', 'Estrategia', 'Gratis'],
    synopsis:
        'Edición limpia de lectura rápida capítulo a capítulo, ideal para sesiones cortas sin distractores.',
    coverUrl:
        'https://images.unsplash.com/photo-1512820790803-83ca734da794?auto=format&fit=crop&w=900&q=80',
    totalChapters: 13,
    externalUrl: 'https://www.gutenberg.org/ebooks/132',
    samplePages: [
      'Capítulo 1 — Sobre la evaluación:\n\nToda empresa importante exige observación serena, claridad de propósito y conocimiento exacto del terreno antes de dar el primer paso.',
      'Quien comprende cuándo actuar y cuándo esperar conserva su energía intacta. La verdadera maestría consiste en resolver los desafíos con el mínimo desgaste.',
    ],
  ),
  LibraryWork(
    id: 'free_novel_starlight',
    title: 'Crónicas de la Biblioteca Astral',
    author: 'Novela Ligera Comunitaria',
    format: 'novel',
    status: 'En emisión',
    genres: ['Novela Ligera', 'Sci-Fi', 'Gratis'],
    synopsis:
        'Una archivera recolecta libros perdidos de mundos paralelos en una estación orbital abierta a cualquier viajero gratuito.',
    coverUrl:
        'https://images.unsplash.com/photo-1532012197267-da84d127e765?auto=format&fit=crop&w=900&q=80',
    totalChapters: 9,
    externalUrl: 'https://openlibrary.org/',
    samplePages: [
      'Volumen 1 — El catálogo infinito:\n\nLas luces del pasillo central parpadearon en ámbar suave cuando llegó el primer enlace externo desde Cochabamba.',
    ],
  ),
  LibraryWork(
    id: 'free_book_frankenstein',
    title: 'Frankenstein (Edición Clásica)',
    author: 'Mary Shelley (Dominio Público)',
    format: 'book',
    status: 'Completado',
    genres: ['Clásico', 'Misterio', 'Gratis'],
    synopsis:
        'La obra fundacional de la ciencia ficción moderna disponible gratis para leer directamente o enlazar desde Open Library.',
    coverUrl:
        'https://images.unsplash.com/photo-1524995997946-a1c2e315a42f?auto=format&fit=crop&w=900&q=80',
    totalChapters: 24,
    externalUrl: 'https://www.gutenberg.org/ebooks/84',
    samplePages: [
      'Carta I — A la señora Saville, Inglaterra:\n\nTe alegrará saber que ningún contratiempo ha acompañado el comienzo de una expedición que tú mirabas con tan oscuros presagios.',
    ],
  ),
];

/// YupManga-inspired Free Library & Linker for Manga, Books, Light Novels & PDFs.
class YupLibraryScreen extends StatefulWidget {
  const YupLibraryScreen({super.key});

  @override
  State<YupLibraryScreen> createState() => _YupLibraryScreenState();
}

class _YupLibraryScreenState extends State<YupLibraryScreen> {
  static const _storageKey = 'reamino_yup_library_v1';

  List<LibraryWork> _works = List.of(_kStarterFreeCatalog);
  String _filter = 'all'; // 'all' | 'manga' | 'book' | 'novel' | 'fav' | 'linked'
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = (jsonDecode(raw) as List)
          .map((e) => LibraryWork.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (mounted && decoded.isNotEmpty) {
        setState(() => _works = decoded);
      }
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

  Future<void> _openLinkNewWork() async {
    final added = await showModalBottomSheet<LibraryWork>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _LinkFreeWorkSheet(),
    );
    if (added == null) return;
    setState(() => _works.insert(0, added));
    await _persist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${added.title}" enlazado gratis a tu biblioteca.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = _works.where((w) {
      if (_filter == 'manga' && w.format != 'manga' && w.format != 'webtoon') {
        return false;
      }
      if (_filter == 'book' && w.format != 'book') return false;
      if (_filter == 'novel' && w.format != 'novel') return false;
      if (_filter == 'fav' && !w.isFavorite) return false;
      if (_filter == 'linked' && !w.isUserLinked) return false;
      if (q.isNotEmpty &&
          !w.title.toLowerCase().contains(q) &&
          !w.author.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final continueWork = _works.where((w) => w.lastReadChapter > 0).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Text('Biblioteca Gratis',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar',
            onPressed: () => setState(() => _showSearch = !_showSearch),
            icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded,
                size: 21),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Enlazar',
              icon: Icons.add_link_rounded,
              expand: false,
              height: 36,
              onPressed: _openLinkNewWork,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (_showSearch) ...[
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Buscar manga, libro, autor o enlace...',
                prefixIcon: Icon(Icons.search_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 1. YupManga Resume Reading Card
          if (continueWork != null && _filter == 'all' && q.isEmpty) ...[
            PressScale(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => YupReaderScreen(
                    work: continueWork,
                    initialChapter: continueWork.lastReadChapter,
                    onChapterRead: (ch) =>
                        _updateWork(continueWork.copyWith(lastReadChapter: ch)),
                  ),
                ),
              ),
              child: StitchCard(
                padding: const EdgeInsets.all(12),
                borderColor: accent.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    EditorialCoverImage(
                      imageUrl: continueWork.coverUrl,
                      category: continueWork.format,
                      width: 56,
                      height: 76,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SEGUIR LEYENDO',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            continueWork.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Capítulo ${continueWork.lastReadChapter} de ${continueWork.totalChapters}',
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (continueWork.lastReadChapter /
                                      continueWork.totalChapters.clamp(1, 999))
                                  .clamp(0.05, 1.0),
                              minHeight: 4,
                              backgroundColor: StitchColors.subtleBg(context),
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(Icons.play_circle_filled_rounded, color: accent, size: 34),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 2. Clean Category Filter Pills (YupManga style)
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
                  label: 'Manga & Webtoon',
                  selected: _filter == 'manga',
                  onTap: () => setState(() => _filter = 'manga'),
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Libros Gratis',
                  selected: _filter == 'book',
                  onTap: () => setState(() => _filter = 'book'),
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Novelas',
                  selected: _filter == 'novel',
                  onTap: () => setState(() => _filter = 'novel'),
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Favoritos',
                  selected: _filter == 'fav',
                  onTap: () => setState(() => _filter = 'fav'),
                ),
                const SizedBox(width: 8),
                StitchFilterPill(
                  label: 'Mis Enlaces',
                  selected: _filter == 'linked',
                  onTap: () => setState(() => _filter = 'linked'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Clean 2-Column 2:3 Poster Cover Grid (YupManga Signature Layout)
          if (filtered.isEmpty)
            StitchCard(
              padding: const EdgeInsets.all(26),
              child: Column(
                children: [
                  Icon(Icons.auto_stories_outlined, size: 36, color: accent),
                  const SizedBox(height: 10),
                  const Text(
                    'Aún no hay títulos aquí',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enlaza tus libros, mangas o PDFs gratuitos y léelos sin distractores.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  StitchGlowButton(
                    label: 'Enlazar libro o manga gratis',
                    icon: Icons.add_link_rounded,
                    onPressed: _openLinkNewWork,
                  ),
                ],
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
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final w = filtered[i];
                final formatLabel = switch (w.format) {
                  'manga' => 'MANGA',
                  'webtoon' => 'WEBTOON',
                  'novel' => 'NOVELA',
                  _ => 'LIBRO',
                };
                return PressScale(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => YupWorkDetailScreen(
                        work: w,
                        onUpdate: _updateWork,
                        onDelete: w.isUserLinked ? () => _deleteWork(w.id) : null,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              EditorialCoverImage(
                                imageUrl: w.coverUrl,
                                category: w.format,
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: [0.55, 1.0],
                                    colors: [Colors.transparent, Color(0xCC0F0F11)],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 8,
                                top: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    formatLabel,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 6,
                                top: 6,
                                child: GestureDetector(
                                  onTap: () =>
                                      _updateWork(w.copyWith(isFavorite: !w.isFavorite)),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      w.isFavorite
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 15,
                                      color: w.isFavorite ? StitchColors.rose : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 8,
                                bottom: 8,
                                child: Text(
                                  '${w.totalChapters} cap.',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        w.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      Text(
                        w.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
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
}

/// YupManga-style Series / Book Detail Page with Chapter List & External Free Link
class YupWorkDetailScreen extends StatefulWidget {
  const YupWorkDetailScreen({
    super.key,
    required this.work,
    required this.onUpdate,
    this.onDelete,
  });

  final LibraryWork work;
  final ValueChanged<LibraryWork> onUpdate;
  final VoidCallback? onDelete;

  @override
  State<YupWorkDetailScreen> createState() => _YupWorkDetailScreenState();
}

class _YupWorkDetailScreenState extends State<YupWorkDetailScreen> {
  late LibraryWork _w;

  @override
  void initState() {
    super.initState();
    _w = widget.work;
  }

  void _openChapter(int ch) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => YupReaderScreen(
          work: _w,
          initialChapter: ch,
          onChapterRead: (doneCh) {
            final updated = _w.copyWith(lastReadChapter: doneCh);
            setState(() => _w = updated);
            widget.onUpdate(updated);
          },
        ),
      ),
    );
  }

  Future<void> _openExternalLink() async {
    final url = _w.externalUrl?.trim();
    if (url == null || url.isEmpty) return;
    await ExternalActions.openUrl(
      context,
      url,
      copiedLabel: 'Enlace gratuito copiado: $url',
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);
    final nextChapter = (_w.lastReadChapter + 1).clamp(1, _w.totalChapters);

    return Scaffold(
      appBar: AppBar(
        title: Text(_w.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Favorito',
            onPressed: () {
              final next = _w.copyWith(isFavorite: !_w.isFavorite);
              setState(() => _w = next);
              widget.onUpdate(next);
            },
            icon: Icon(
              _w.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _w.isFavorite ? StitchColors.rose : null,
            ),
          ),
          if (widget.onDelete != null)
            IconButton(
              tooltip: 'Eliminar enlace',
              onPressed: () {
                widget.onDelete!();
                Navigator.pop(context);
              },
              icon: const Icon(Icons.delete_outline_rounded, color: StitchColors.rose),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // Blurred Backdrop + Vertical 2:3 Cover Header
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              height: 224,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: EditorialCoverImage(
                      imageUrl: _w.coverUrl,
                      category: _w.format,
                    ),
                  ),
                  Container(color: Colors.black.withValues(alpha: 0.62)),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        EditorialCoverImage(
                          imageUrl: _w.coverUrl,
                          category: _w.format,
                          width: 118,
                          height: 178,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StitchBadge(
                                label: '${_w.status} · 100% Gratis',
                                color: StitchColors.emerald,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _w.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _w.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _w.genres.take(3).map((g) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      g,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 10.5),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Action Row
          Row(
            children: [
              Expanded(
                flex: 3,
                child: StitchGlowButton(
                  label: _w.lastReadChapter > 0
                      ? 'Continuar Cap. $nextChapter'
                      : 'Empezar a leer',
                  icon: Icons.menu_book_rounded,
                  onPressed: () => _openChapter(nextChapter),
                ),
              ),
              if (_w.externalUrl != null && _w.externalUrl!.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _openExternalLink,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Enlace'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),

          // Synopsis
          const Text('Sinopsis', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
          const SizedBox(height: 6),
          Text(
            _w.synopsis.isNotEmpty
                ? _w.synopsis
                : 'Obra gratuita disponible en tu biblioteca personal.',
            style: TextStyle(fontSize: 13.5, height: 1.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 20),

          // Chapter List
          Text(
            'Capítulos (${_w.totalChapters})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
          const SizedBox(height: 10),
          for (var ch = 1; ch <= _w.totalChapters; ch++) ...[
            PressScale(
              onTap: () => _openChapter(ch),
              child: StitchCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      ch <= _w.lastReadChapter
                          ? Icons.check_circle_rounded
                          : Icons.play_circle_outline_rounded,
                      size: 20,
                      color: ch <= _w.lastReadChapter ? StitchColors.emerald : accent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Capítulo $ch',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ch <= _w.lastReadChapter ? cs.onSurfaceVariant : cs.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      ch <= _w.lastReadChapter ? 'Leído' : 'Leer gratis',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ch <= _w.lastReadChapter ? StitchColors.emerald : accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

/// YupManga-style Distraction-Free Full-Screen Reader (Cascade Manga + Typographic Book)
class YupReaderScreen extends StatefulWidget {
  const YupReaderScreen({
    super.key,
    required this.work,
    required this.initialChapter,
    required this.onChapterRead,
  });

  final LibraryWork work;
  final int initialChapter;
  final ValueChanged<int> onChapterRead;

  @override
  State<YupReaderScreen> createState() => _YupReaderScreenState();
}

class _YupReaderScreenState extends State<YupReaderScreen> {
  late int _chapter;
  bool _showChrome = true;
  double _fontSize = 16.5;
  int _paperTheme = 0; // 0 Dark Obsidian | 1 Sepia | 2 Light Paper

  @override
  void initState() {
    super.initState();
    _chapter = widget.initialChapter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onChapterRead(_chapter);
    });
  }

  void _goChapter(int next) {
    if (next < 1 || next > widget.work.totalChapters) return;
    setState(() => _chapter = next);
    widget.onChapterRead(next);
  }

  @override
  Widget build(BuildContext context) {
    final isVisualManga =
        widget.work.format == 'manga' || widget.work.format == 'webtoon';
    final bg = switch (_paperTheme) {
      1 => const Color(0xFFF4ECD8),
      2 => const Color(0xFFFAFAFC),
      _ => const Color(0xFF0C0C0E),
    };
    final fg = _paperTheme == 0 ? const Color(0xFFE4E4E7) : const Color(0xFF1F1F23);
    final pages = widget.work.samplePages;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showChrome = !_showChrome),
            child: isVisualManga
                ? ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 84),
                    itemCount: pages.isNotEmpty ? pages.length : 3,
                    itemBuilder: (_, i) {
                      final imgUrl = pages.isNotEmpty
                          ? pages[i % pages.length]
                          : widget.work.coverUrl;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: EditorialCoverImage(
                          imageUrl: imgUrl,
                          category: widget.work.format,
                          width: double.infinity,
                          height: 460,
                        ),
                      );
                    },
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(22, 96, 22, 110),
                    children: [
                      Text(
                        '${widget.work.title} · Capítulo $_chapter',
                        style: TextStyle(
                          color: StitchColors.accent(context),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final para in (pages.isNotEmpty
                          ? pages
                          : [
                              widget.work.synopsis.isNotEmpty
                                  ? widget.work.synopsis
                                  : 'Usa el botón de enlace superior para abrir el documento externo completo o continúa leyendo las notas del capítulo $_chapter.',
                            ])) ...[
                        Text(
                          para,
                          style: TextStyle(
                            color: fg,
                            fontSize: _fontSize,
                            height: 1.75,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ],
                  ),
          ),

          // Immersive Top Bar (auto-hides on tap like YupManga)
          if (_showChrome)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(
                color: const Color(0xE0121215),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.work.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5),
                            ),
                            Text(
                              'Capítulo $_chapter de ${widget.work.totalChapters} · Toca el centro para pantalla completa',
                              style: const TextStyle(color: Colors.white60, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      if (!isVisualManga) ...[
                        IconButton(
                          tooltip: 'Reducir letra',
                          onPressed: () => setState(
                            () => _fontSize = (_fontSize - 1.5).clamp(13, 24),
                          ),
                          icon: const Icon(Icons.text_decrease_rounded,
                              color: Colors.white, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Aumentar letra',
                          onPressed: () => setState(
                            () => _fontSize = (_fontSize + 1.5).clamp(13, 24),
                          ),
                          icon: const Icon(Icons.text_increase_rounded,
                              color: Colors.white, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Fondo de lectura',
                          onPressed: () =>
                              setState(() => _paperTheme = (_paperTheme + 1) % 3),
                          icon: const Icon(Icons.contrast_rounded,
                              color: Colors.white, size: 19),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

          // Immersive Bottom Chapter Dock
          if (_showChrome)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: StitchStickyGlassBar(
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: _chapter > 1 ? () => _goChapter(_chapter - 1) : null,
                      child: const Text('Anterior'),
                    ),
                    Expanded(
                      child: Text(
                        'Cap. $_chapter / ${widget.work.totalChapters}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    FilledButton(
                      onPressed: _chapter < widget.work.totalChapters
                          ? () => _goChapter(_chapter + 1)
                          : null,
                      child: const Text('Siguiente'),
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

/// Free External Book / Manga / PDF Linker Bottom Sheet
class _LinkFreeWorkSheet extends StatefulWidget {
  const _LinkFreeWorkSheet();

  @override
  State<_LinkFreeWorkSheet> createState() => _LinkFreeWorkSheetState();
}

class _LinkFreeWorkSheetState extends State<_LinkFreeWorkSheet> {
  final _titleCtrl = TextEditingController();
  final _authorCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _coverCtrl = TextEditingController();
  final _chaptersCtrl = TextEditingController(text: '10');
  final _synopsisCtrl = TextEditingController();
  String _format = 'manga';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    _urlCtrl.dispose();
    _coverCtrl.dispose();
    _chaptersCtrl.dispose();
    _synopsisCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    if (title.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe el título del libro o manga.')),
      );
      return;
    }
    final cover = _coverCtrl.text.trim().isNotEmpty
        ? _coverCtrl.text.trim()
        : EditorialCoverImage.curatedUrlForCategory(_format);
    final work = LibraryWork(
      id: 'link_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      author: _authorCtrl.text.trim().isNotEmpty
          ? _authorCtrl.text.trim()
          : 'Enlace Comunitario',
      format: _format,
      status: 'Enlace Gratis',
      genres: [_format.toUpperCase(), 'Gratis'],
      synopsis: _synopsisCtrl.text.trim().isNotEmpty
          ? _synopsisCtrl.text.trim()
          : 'Libro o manga enlazado gratuitamente por ti.',
      coverUrl: cover,
      totalChapters: int.tryParse(_chaptersCtrl.text.trim())?.clamp(1, 999) ?? 10,
      externalUrl: _urlCtrl.text.trim().isNotEmpty ? _urlCtrl.text.trim() : null,
      isUserLinked: true,
    );
    Navigator.pop(context, work);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enlazar Libro o Manga Gratis',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17.5),
              ),
              const SizedBox(height: 4),
              Text(
                'Agrega cualquier enlace gratuito (manga, PDF, novela ligera o libro público) a tu biblioteca.',
                style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  ('manga', 'Manga'),
                  ('webtoon', 'Webtoon'),
                  ('book', 'Libro / PDF'),
                  ('novel', 'Novela Ligera'),
                ].map((f) {
                  return StitchFilterPill(
                    label: f.$2,
                    selected: _format == f.$1,
                    onTap: () => setState(() => _format = f.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ej: Vagabond / El Principito',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _authorCtrl,
                decoration: const InputDecoration(labelText: 'Autor / Editorial'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Enlace gratuito (URL)',
                  hintText: 'https://gutenberg.org/... o enlace de lectura',
                  prefixIcon: Icon(Icons.link_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _coverCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'URL Portada (Opcional)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _chaptersCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Caps.'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _synopsisCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Sinopsis corta'),
              ),
              const SizedBox(height: 18),
              StitchGlowButton(
                label: 'Guardar en mi Biblioteca Gratis',
                icon: Icons.auto_stories_rounded,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
