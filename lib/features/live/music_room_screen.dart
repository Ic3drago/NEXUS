import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/music_online_service.dart';
import '../../core/services/music_permissions_service.dart';
import '../../core/services/nexus_audio_engine.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/music_equalizer.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../state/app_state.dart';
import '../billing/premium_checkout_screen.dart';
import '../music/widgets/music_mini_player.dart';
import '../music/widgets/premium_download_gate.dart';
import '../settings/integrations_keys_screen.dart';

/// Original NEXUS Music Hub:
/// - Online music search & audio-only streaming via MusicOnlineService + just_audio
/// - Premium offline downloads to private app storage with progress tracking
/// - Android runtime permissions with friendly rationale & openAppSettings()
/// - Persistent listening history ("Escuchadas recientemente" & "Más escuchadas")
/// - 5 clean tabs: Canciones, Descargas, Álbumes, Artistas, Playlists
/// - Persistent floating glassmorphism mini-player expanding to full-screen dynamic player
class MusicRoomScreen extends StatefulWidget {
  const MusicRoomScreen({
    super.key,
    required this.appState,
    this.roomName = 'Música NEXUS',
  });

  final AppState appState;
  final String roomName;

  @override
  State<MusicRoomScreen> createState() => _MusicRoomScreenState();
}

class _MusicRoomScreenState extends State<MusicRoomScreen>
    with SingleTickerProviderStateMixin {
  static bool _askedPermissionsThisSession = false;

  final NexusAudioEngine _engine = NexusAudioEngine.instance;
  final _searchCtrl = TextEditingController();
  late final TabController _tabCtrl;

  bool _onlyFavorites = false;
  bool _onlineSearchMode = true;
  bool _searchingOnline = false;
  bool _scanningDevice = false;
  String? _onlineError;
  List<OnlineMusicResult> _onlineResults = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
    _engine.init();
    if (!_askedPermissionsThisSession) {
      _askedPermissionsThisSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          MusicPermissionsService.instance.ensureAudioPermissions(context);
        }
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runOnlineSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _onlineResults = [];
        _onlineError = null;
      });
      return;
    }
    setState(() {
      _onlineSearchMode = true;
      _searchingOnline = true;
      _onlineError = null;
    });
    try {
      final results = await MusicOnlineService.instance.searchOnline(q);
      if (!mounted) return;
      setState(() {
        _onlineResults = results;
        _searchingOnline = false;
        if (results.isEmpty) {
          _onlineError = 'No se encontraron resultados para "$q".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searchingOnline = false;
        _onlineError = 'Error en la búsqueda online: $e';
      });
    }
  }

  Future<void> _scanLocalLibrary() async {
    if (_scanningDevice) return;
    final granted =
        await MusicPermissionsService.instance.ensureAudioPermissions(context);
    if (!granted || !mounted) return;

    setState(() => _scanningDevice = true);
    try {
      final scanned =
          await MusicPermissionsService.instance.scanDeviceAudioFiles();
      final added = await _engine.importScannedTracks(scanned);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added > 0
                ? 'Se encontraron $added nueva(s) canción(es) en tu dispositivo.'
                : scanned.isEmpty
                    ? 'No se encontraron archivos de audio en Music/Download.'
                    : 'Tu biblioteca local ya está actualizada.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo escanear el dispositivo: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _scanningDevice = false);
    }
  }

  Future<void> _importLocalAudio() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La importación de archivos de audio locales está disponible en Android/Escritorio.',
          ),
        ),
      );
      return;
    }
    final granted =
        await MusicPermissionsService.instance.ensureAudioPermissions(context);
    if (!granted || !mounted) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'm4a', 'wav', 'ogg', 'aac', 'flac'],
      );
      if (files.isEmpty) return;
      var addedCount = 0;
      for (final f in files) {
        final path = f.path;
        if (path == null || path.isEmpty) continue;
        final cleanTitle = f.name
            .replaceAll(RegExp(r'\.[^.]+$'), '')
            .replaceAll('_', ' ')
            .trim();
        final track = NexusTrack(
          id: 'loc_${DateTime.now().millisecondsSinceEpoch}_$addedCount',
          title: cleanTitle.isNotEmpty ? cleanTitle : 'Audio local',
          artist: 'Biblioteca local',
          album: 'Dispositivo',
          audioSource: path,
          isLocalFile: true,
        );
        await _engine.addTrack(track, playImmediately: addedCount == 0);
        addedCount++;
      }
      if (mounted && addedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$addedCount pista(s) importada(s).')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo importar audio: $e')),
        );
      }
    }
  }

  Future<void> _openAddUrlDialog() async {
    final titleCtrl = TextEditingController();
    final artistCtrl = TextEditingController();
    final albumCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final coverCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar audio por URL'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título de la canción',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: artistCtrl,
                decoration: const InputDecoration(
                  labelText: 'Artista',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: albumCtrl,
                decoration: const InputDecoration(
                  labelText: 'Álbum (opcional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL directa de audio (.mp3 / .m4a / stream)',
                  hintText: 'https://.../pista.mp3',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: coverCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL de carátula (opcional)',
                  hintText: 'https://.../portada.jpg',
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
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (ok != true || urlCtrl.text.trim().isEmpty) return;

    final track = NexusTrack(
      id: 'url_${DateTime.now().millisecondsSinceEpoch}',
      title: titleCtrl.text.trim().isNotEmpty
          ? titleCtrl.text.trim()
          : 'Pista en streaming',
      artist: artistCtrl.text.trim().isNotEmpty
          ? artistCtrl.text.trim()
          : 'Artista independiente',
      album: albumCtrl.text.trim().isNotEmpty
          ? albumCtrl.text.trim()
          : 'Sencillos',
      audioSource: urlCtrl.text.trim(),
      isLocalFile: false,
      coverUrl: coverCtrl.text.trim().isNotEmpty ? coverCtrl.text.trim() : null,
    );
    await _engine.addTrack(track, playImmediately: true);
  }

  Future<void> _openCreatePlaylistDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva Playlist'),
        content: SingleChildScrollView(
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nombre de la playlist',
              hintText: 'Ej: Noche de estudio, Favoritas...',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _engine.createPlaylist(ctrl.text.trim());
    }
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
                'Agregar música',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.radar_rounded),
                title: const Text('Escanear música del teléfono'),
                subtitle: const Text('Detecta canciones en carpetas Music y Download'),
                onTap: () {
                  Navigator.pop(ctx);
                  _scanLocalLibrary();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.audio_file_outlined),
                title: const Text('Importar archivo de audio'),
                subtitle: const Text('Formatos .mp3, .m4a, .wav, .ogg, .flac'),
                onTap: () {
                  Navigator.pop(ctx);
                  _importLocalAudio();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link_rounded),
                title: const Text('Agregar por URL de streaming'),
                subtitle: const Text('Enlace directo a archivo de audio o radio'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddUrlDialog();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('Crear nueva playlist'),
                subtitle: const Text('Organiza tus pistas por momento'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openCreatePlaylistDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddToPlaylistSheet(NexusTrack track) {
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
              Text(
                'Añadir "${track.title}" a playlist',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
              ),
              const SizedBox(height: 10),
              if (_engine.playlists.isEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_rounded),
                  title: const Text('Crear tu primera playlist'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openCreatePlaylistDialog();
                  },
                )
              else
                for (final pl in _engine.playlists)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(pl.name),
                    subtitle: Text('${pl.trackIds.length} pistas'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await _engine.addTrackToPlaylist(pl.id, track.id);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Añadida a "${pl.name}".')),
                        );
                      }
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  List<NexusTrack> _filteredTracks() {
    final q = _onlineSearchMode ? '' : _searchCtrl.text.trim().toLowerCase();
    return _engine.library.where((t) {
      if (_onlyFavorites && !t.isFavorite) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.artist.toLowerCase().contains(q) ||
          t.album.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const StitchSparkMark(size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.roomName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16.5,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Escanear biblioteca local',
            onPressed: _scanningDevice ? null : _scanLocalLibrary,
            icon: _scanningDevice
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.radar_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Integraciones y API Keys',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const IntegrationsKeysScreen(),
              ),
            ),
            icon: const Icon(Icons.vpn_key_outlined, size: 20),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StitchGlowButton(
              label: 'Agregar',
              icon: Icons.add_rounded,
              expand: false,
              height: 36,
              onPressed: _openAddMenu,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: accent,
          labelColor: accent,
          unselectedLabelColor: cs.onSurfaceVariant,
          tabs: const [
            Tab(text: 'Canciones'),
            Tab(text: 'Descargas'),
            Tab(text: 'Álbumes'),
            Tab(text: 'Artistas'),
            Tab(text: 'Playlists'),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_engine, widget.appState]),
        builder: (context, _) {
          final tracks = _filteredTracks();
          final showOnlineResults =
              _onlineSearchMode &&
              (_searchingOnline ||
                  _onlineResults.isNotEmpty ||
                  _onlineError != null);

          return Stack(
            children: [
              Column(
                children: [
                  // Unified Search Bar (Online Search + Local Filter)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchCtrl,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) {
                                  if (_onlineSearchMode) _runOnlineSearch();
                                },
                                onChanged: (_) {
                                  if (!_onlineSearchMode) setState(() {});
                                  if (_searchCtrl.text.trim().isEmpty &&
                                      _onlineResults.isNotEmpty) {
                                    setState(() {
                                      _onlineResults = [];
                                      _onlineError = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: _onlineSearchMode
                                      ? 'Buscar música online por canción o artista...'
                                      : 'Filtrar en tu biblioteca local...',
                                  prefixIcon: Icon(
                                    _onlineSearchMode
                                        ? Icons.public_rounded
                                        : Icons.search_rounded,
                                    size: 19,
                                  ),
                                  suffixIcon: _searchCtrl.text.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            setState(() {
                                              _onlineResults = [];
                                              _onlineError = null;
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            if (_onlineSearchMode) ...[
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                onPressed:
                                    _searchingOnline ? null : _runOnlineSearch,
                                child: _searchingOnline
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Buscar'),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            StitchFilterPill(
                              label: 'Online',
                              icon: Icons.public_rounded,
                              selected: _onlineSearchMode,
                              onTap: () =>
                                  setState(() => _onlineSearchMode = true),
                            ),
                            const SizedBox(width: 8),
                            StitchFilterPill(
                              label: 'Biblioteca',
                              icon: Icons.library_music_outlined,
                              selected: !_onlineSearchMode,
                              onTap: () => setState(() {
                                _onlineSearchMode = false;
                                _onlineResults = [];
                                _onlineError = null;
                              }),
                            ),
                            const SizedBox(width: 8),
                            StitchFilterPill(
                              label: 'Favoritos',
                              icon: _onlyFavorites
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              selected: _onlyFavorites,
                              onTap: () => setState(
                                () => _onlyFavorites = !_onlyFavorites,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: showOnlineResults
                        ? _buildOnlineResultsList(cs, accent)
                        : TabBarView(
                            controller: _tabCtrl,
                            children: [
                              _buildSongsTab(tracks, cs, accent),
                              _buildDownloadsTab(cs, accent),
                              _buildAlbumsTab(tracks, cs, accent),
                              _buildArtistsTab(tracks, cs, accent),
                              _buildPlaylistsTab(cs, accent),
                            ],
                          ),
                  ),
                ],
              ),
              // Persistent Floating Mini-Player
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MusicMiniPlayer(
                  engine: _engine,
                  appState: widget.appState,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOnlineResultsList(ColorScheme cs, Color accent) {
    if (_searchingOnline) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Buscando pistas online...'),
          ],
        ),
      );
    }

    if (_onlineError != null && _onlineResults.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
        children: [
          StitchCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(Icons.search_off_rounded, size: 36, color: cs.onSurfaceVariant),
                const SizedBox(height: 8),
                Text(
                  _onlineError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 115),
      itemCount: _onlineResults.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final item = _onlineResults[i];
        final track = _engine.trackFromOnlineResult(item);
        final isCurrent = _engine.currentTrack?.id == track.id;
        final isDownloading = _engine.isDownloading(track.id);
        final progress = _engine.progressFor(track.id);
        final isDownloaded = _engine.isTrackDownloaded(track.id);

        return PressScale(
          onTap: () => _engine.playOnlineResult(item),
          child: StitchCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            borderColor: isCurrent
                ? _engine.dominantColor.withValues(alpha: 0.65)
                : null,
            child: Row(
              children: [
                EditorialCoverImage(
                  imageUrl: item.thumbnailUrl,
                  category: 'evento',
                  width: 52,
                  height: 52,
                  borderRadius: BorderRadius.circular(11),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isCurrent) ...[
                            AnimatedEqualizer(
                              color: _engine.dominantColor,
                              isPlaying: _engine.isPlaying,
                              size: 13,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: isCurrent ? _engine.dominantColor : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item.author} · ${item.formattedDuration} · ${item.badge}',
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
                const SizedBox(width: 6),
                IconButton(
                  tooltip: isDownloaded
                      ? 'Descargada sin conexión'
                      : 'Descargar (Premium)',
                  onPressed: isDownloading
                      ? null
                      : () => PremiumDownloadGate.handleDownload(
                            context: context,
                            appState: widget.appState,
                            engine: _engine,
                            track: track,
                          ),
                  icon: isDownloading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.2,
                            color: StitchColors.gold,
                          ),
                        )
                      : Icon(
                          isDownloaded
                              ? Icons.download_done_rounded
                              : (widget.appState.isPremiumActive
                                  ? Icons.download_rounded
                                  : Icons.workspace_premium_rounded),
                          color: isDownloaded
                              ? StitchColors.emerald
                              : (widget.appState.isPremiumActive
                                  ? accent
                                  : StitchColors.gold),
                          size: 22,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyMusicCard(ColorScheme cs, Color accent) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 115),
      children: [
        StitchCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(Icons.headphones_rounded, size: 42, color: accent),
              const SizedBox(height: 12),
              const Text(
                'Tu espacio de música NEXUS',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
              const SizedBox(height: 6),
              Text(
                'Busca canciones online arriba para reproducir al instante, escanea la música guardada en tu teléfono o importa archivos locales.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              StitchGlowButton(
                label: 'Escanear música del dispositivo',
                icon: Icons.radar_rounded,
                onPressed: _scanLocalLibrary,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _openAddMenu,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Importar archivo o URL'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryCarousel({
    required String title,
    required List<NexusTrack> items,
    required ColorScheme cs,
    bool showPlayCount = false,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
        ),
        SizedBox(
          height: 152,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final t = items[i];
              final count = _engine.playCountFor(t.id);
              return SizedBox(
                width: 118,
                child: PressScale(
                  onTap: () => _engine.playFromList(items, i),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EditorialCoverImage(
                        imageUrl: t.coverUrl,
                        category: 'evento',
                        width: 118,
                        height: 104,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        showPlayCount ? '$count reprod.' : t.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildSongsTab(List<NexusTrack> tracks, ColorScheme cs, Color accent) {
    final recent = _engine.recentlyPlayed;
    final most = _engine.mostPlayed;
    if (tracks.isEmpty && recent.isEmpty) return _buildEmptyMusicCard(cs, accent);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 115),
      children: [
        _buildHistoryCarousel(
          title: 'Escuchadas recientemente',
          items: recent,
          cs: cs,
        ),
        _buildHistoryCarousel(
          title: 'Más escuchadas',
          items: most,
          cs: cs,
          showPlayCount: true,
        ),
        if (tracks.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Text(
              'Todas tus canciones',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
          ),
          for (var i = 0; i < tracks.length; i++) ...[
            _buildTrackTile(tracks[i], tracks, i, cs, accent),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  Widget _buildTrackTile(
    NexusTrack t,
    List<NexusTrack> sourceList,
    int index,
    ColorScheme cs,
    Color accent,
  ) {
    final isCurrent = _engine.currentTrack?.id == t.id;
    final isDownloaded = _engine.isTrackDownloaded(t.id);
    return PressScale(
      onTap: () => _engine.playFromList(sourceList, index),
      child: StitchCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        borderColor: isCurrent
            ? _engine.dominantColor.withValues(alpha: 0.6)
            : null,
        child: Row(
          children: [
            EditorialCoverImage(
              imageUrl: t.coverUrl,
              category: 'evento',
              width: 48,
              height: 48,
              borderRadius: BorderRadius.circular(11),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isCurrent) ...[
                        AnimatedEqualizer(
                          color: _engine.dominantColor,
                          isPlaying: _engine.isPlaying,
                          size: 13,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: isCurrent ? _engine.dominantColor : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (isDownloaded) ...[
                        const Icon(
                          Icons.offline_pin_rounded,
                          size: 13,
                          color: StitchColors.emerald,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          '${t.artist} · ${t.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Favorito',
              onPressed: () => _engine.toggleFavorite(t.id),
              icon: Icon(
                t.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: t.isFavorite ? accent : cs.onSurfaceVariant,
                size: 20,
              ),
            ),
            IconButton(
              tooltip: 'Añadir a playlist',
              onPressed: () => _openAddToPlaylistSheet(t),
              icon: Icon(
                Icons.playlist_add_rounded,
                color: cs.onSurfaceVariant,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadsTab(ColorScheme cs, Color accent) {
    final dls = _engine.downloads;
    if (dls.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 115),
        children: [
          StitchCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  widget.appState.isPremiumActive
                      ? Icons.download_for_offline_outlined
                      : Icons.workspace_premium_rounded,
                  size: 42,
                  color: widget.appState.isPremiumActive
                      ? accent
                      : StitchColors.gold,
                ),
                const SizedBox(height: 12),
                Text(
                  widget.appState.isPremiumActive
                      ? 'Aún no tienes descargas offline'
                      : 'Descargas sin conexión (Premium)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.appState.isPremiumActive
                      ? 'Busca cualquier canción online y toca el botón de descargar para guardarla y escucharla sin internet.'
                      : 'Activa NEXUS Premium para guardar tus pistas en almacenamiento privado y reproducirlas sin conexión.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (!widget.appState.isPremiumActive) ...[
                  const SizedBox(height: 16),
                  StitchGlowButton(
                    label: 'Mejorar a Premium',
                    icon: Icons.bolt_rounded,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PremiumCheckoutScreen(appState: widget.appState),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 115),
      itemCount: dls.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final t = dls[i];
        final isCurrent = _engine.currentTrack?.id == t.id;
        return PressScale(
          onTap: () => _engine.playFromList(dls, i),
          child: StitchCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            borderColor: isCurrent
                ? _engine.dominantColor.withValues(alpha: 0.6)
                : null,
            child: Row(
              children: [
                EditorialCoverImage(
                  imageUrl: t.coverUrl,
                  category: 'evento',
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(11),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: isCurrent ? _engine.dominantColor : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.offline_pin_rounded,
                            size: 13,
                            color: StitchColors.emerald,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${t.artist} · Disponible sin internet',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Eliminar descarga',
                  onPressed: () => _engine.deleteDownload(t.id),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: cs.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAlbumsTab(List<NexusTrack> tracks, ColorScheme cs, Color accent) {
    if (tracks.isEmpty) return _buildEmptyMusicCard(cs, accent);
    final grouped = <String, List<NexusTrack>>{};
    for (final t in tracks) {
      grouped.putIfAbsent(t.album, () => []).add(t);
    }
    final entries = grouped.entries.toList();

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 115),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 14,
        childAspectRatio: 0.82,
      ),
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final album = entries[i];
        final first = album.value.first;
        return PressScale(
          onTap: () => _engine.playFromList(album.value, 0),
          child: StitchCard(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: EditorialCoverImage(
                    imageUrl: first.coverUrl,
                    category: 'evento',
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  album.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  '${first.artist} · ${album.value.length} pista(s)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArtistsTab(List<NexusTrack> tracks, ColorScheme cs, Color accent) {
    if (tracks.isEmpty) return _buildEmptyMusicCard(cs, accent);
    final grouped = <String, List<NexusTrack>>{};
    for (final t in tracks) {
      grouped.putIfAbsent(t.artist, () => []).add(t);
    }
    final entries = grouped.entries.toList();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 115),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final artist = entries[i];
        return PressScale(
          onTap: () => _engine.playFromList(artist.value, 0),
          child: StitchCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: accent.withValues(alpha: 0.16),
                  child: Icon(Icons.person_rounded, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        artist.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        '${artist.value.length} pista(s) en biblioteca',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.play_arrow_rounded, color: accent),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaylistsTab(ColorScheme cs, Color accent) {
    final pls = _engine.playlists;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 115),
      children: [
        OutlinedButton.icon(
          onPressed: _openCreatePlaylistDialog,
          icon: const Icon(Icons.playlist_add_rounded, size: 19),
          label: const Text('Crear nueva playlist'),
        ),
        const SizedBox(height: 12),
        if (pls.isEmpty)
          StitchCard(
            padding: const EdgeInsets.all(22),
            child: Center(
              child: Text(
                'Crea playlists personalizadas para agrupar tus canciones favoritas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ),
          )
        else
          for (final pl in pls) ...[
            PressScale(
              onTap: () {
                final list = _engine.library
                    .where((t) => pl.trackIds.contains(t.id))
                    .toList();
                if (list.isNotEmpty) {
                  _engine.playFromList(list, 0);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Esta playlist aún no tiene pistas.'),
                    ),
                  );
                }
              },
              child: StitchCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.queue_music_rounded, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pl.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            '${pl.trackIds.length} pistas',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.play_arrow_rounded, color: accent),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
