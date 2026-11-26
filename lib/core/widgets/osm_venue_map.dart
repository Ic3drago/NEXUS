import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/re_icons.dart';
import '../utils/external_actions.dart';

/// Interactive OpenStreetMap venue card styled to match Re:Amino's Luma-inspired palette.
/// Uses standard OpenStreetMap tiles (zero API keys required) with dark-mode color harmonization.
class OsmVenueMap extends StatefulWidget {
  const OsmVenueMap({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.venueName,
    required this.address,
    this.osmUrl,
    this.height = 210,
  });

  final double latitude;
  final double longitude;
  final String venueName;
  final String address;
  final String? osmUrl;
  final double height;

  @override
  State<OsmVenueMap> createState() => _OsmVenueMapState();
}

class _OsmVenueMapState extends State<OsmVenueMap> {
  final MapController _mapCtrl = MapController();
  double _zoom = 15.5;

  @override
  void dispose() {
    _mapCtrl.dispose();
    super.dispose();
  }

  LatLng get _point => LatLng(widget.latitude, widget.longitude);

  void _zoomBy(double delta) {
    final next = (_zoom + delta).clamp(4.0, 18.0);
    setState(() => _zoom = next);
    _mapCtrl.move(_mapCtrl.camera.center, next);
  }

  void _recenter() {
    setState(() => _zoom = 15.5);
    _mapCtrl.move(_point, 15.5);
  }

  String get _resolvedOsmUrl {
    final trimmed = widget.osmUrl?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        return trimmed;
      }
    }
    return 'https://www.openstreetmap.org/?mlat=${widget.latitude}&mlon=${widget.longitude}#map=16/${widget.latitude}/${widget.longitude}';
  }

  String get _cleanVenue => ReIcons.cleanLabel(
    widget.venueName,
    fallback: 'Sede del evento',
  );

  String get _cleanAddress => ReIcons.cleanLabel(widget.address);

  void _openExpandedMap() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExpandedVenueMapSheet(
        point: _point,
        venueName: _cleanVenue,
        address: _cleanAddress,
        osmUrl: _resolvedOsmUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cleanVenue = _cleanVenue;
    final cleanAddress = _cleanAddress;

    // Subtle dark-slate inversion filter so OSM tiles blend cleanly into our dark surface
    const darkMapFilter = ColorFilter.matrix(<double>[
      -0.88, 0, 0, 0, 232,
      0, -0.88, 0, 0, 235,
      0, 0, -0.82, 0, 245,
      0, 0, 0, 1, 0,
    ]);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                ColoredBox(
                  color: isDark
                      ? const Color(0xFF141923)
                      : const Color(0xFFEAEFF7),
                  child: FlutterMap(
                    mapController: _mapCtrl,
                    options: MapOptions(
                      initialCenter: _point,
                      initialZoom: _zoom,
                      minZoom: 4,
                      maxZoom: 18,
                      onPositionChanged: (pos, _) => _zoom = pos.zoom,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'app.reamino.mobile',
                        tileBuilder: isDark
                            ? (context, tileWidget, tile) => ColorFiltered(
                                colorFilter: darkMapFilter,
                                child: tileWidget,
                              )
                            : null,
                      ),
                      MarkerLayer(
                        markers: [
                          _buildVenueMarker(cs, _point),
                        ],
                      ),
                    ],
                  ),
                ),
                // Top-left OpenStreetMap attribution pill
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: cs.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined, size: 13, color: cs.primary),
                        const SizedBox(width: 5),
                        const Text(
                          'OpenStreetMap',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Top-right expand button
                Positioned(
                  right: 10,
                  top: 10,
                  child: _MapControlButton(
                    icon: Icons.open_in_full_rounded,
                    tooltip: 'Ampliar mapa',
                    onTap: _openExpandedMap,
                  ),
                ),
                // Right-side tactile zoom & recenter controls
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Column(
                    children: [
                      _MapControlButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Acercar',
                        onTap: () => _zoomBy(1.2),
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Alejar',
                        onTap: () => _zoomBy(-1.2),
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: Icons.my_location_rounded,
                        tooltip: 'Centrar en sede',
                        onTap: _recenter,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Clean Luma-style Address & OSM Link Footer
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cleanVenue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cleanAddress,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${widget.latitude.toStringAsFixed(4)}, ${widget.longitude.toStringAsFixed(4)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => ExternalActions.openUrl(
                    context,
                    _resolvedOsmUrl,
                    copiedLabel: 'Enlace de ubicación en OpenStreetMap copiado.',
                  ),
                  icon: const Icon(Icons.directions_outlined, size: 16),
                  label: const Text('Mapa'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Marker _buildVenueMarker(ColorScheme cs, LatLng point) {
  return Marker(
    point: point,
    width: 48,
    height: 48,
    child: Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.primary.withValues(alpha: 0.24),
            ),
          ),
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.primary,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.location_on_rounded,
              size: 13,
              color: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ExpandedVenueMapSheet extends StatefulWidget {
  const _ExpandedVenueMapSheet({
    required this.point,
    required this.venueName,
    required this.address,
    required this.osmUrl,
  });

  final LatLng point;
  final String venueName;
  final String address;
  final String osmUrl;

  @override
  State<_ExpandedVenueMapSheet> createState() => _ExpandedVenueMapSheetState();
}

class _ExpandedVenueMapSheetState extends State<_ExpandedVenueMapSheet> {
  final MapController _ctrl = MapController();
  double _zoom = 16.0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    final next = (_zoom + delta).clamp(4.0, 18.0);
    setState(() => _zoom = next);
    _ctrl.move(_ctrl.camera.center, next);
  }

  void _recenter() {
    setState(() => _zoom = 16.0);
    _ctrl.move(widget.point, 16.0);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const darkMapFilter = ColorFilter.matrix(<double>[
      -0.88, 0, 0, 0, 232,
      0, -0.88, 0, 0, 235,
      0, 0, -0.82, 0, 245,
      0, 0, 0, 1, 0,
    ]);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.venueName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.address,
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
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Stack(
                children: [
                  ColoredBox(
                    color: isDark
                        ? const Color(0xFF141923)
                        : const Color(0xFFEAEFF7),
                    child: FlutterMap(
                      mapController: _ctrl,
                      options: MapOptions(
                        initialCenter: widget.point,
                        initialZoom: _zoom,
                        minZoom: 4,
                        maxZoom: 18,
                        onPositionChanged: (pos, _) => _zoom = pos.zoom,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'app.reamino.mobile',
                          tileBuilder: isDark
                              ? (context, tileWidget, tile) => ColorFiltered(
                                  colorFilter: darkMapFilter,
                                  child: tileWidget,
                                )
                              : null,
                        ),
                        MarkerLayer(
                          markers: [_buildVenueMarker(cs, widget.point)],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Column(
                      children: [
                        _MapControlButton(
                          icon: Icons.add_rounded,
                          tooltip: 'Acercar',
                          onTap: () => _zoomBy(1.2),
                        ),
                        const SizedBox(height: 6),
                        _MapControlButton(
                          icon: Icons.remove_rounded,
                          tooltip: 'Alejar',
                          onTap: () => _zoomBy(-1.2),
                        ),
                        const SizedBox(height: 6),
                        _MapControlButton(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Centrar en sede',
                          onTap: _recenter,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: FilledButton.tonalIcon(
                onPressed: () => ExternalActions.openUrl(
                  context,
                  widget.osmUrl,
                  copiedLabel: 'Enlace de ubicación en OpenStreetMap copiado.',
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Abrir en OSM'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 17, color: cs.onSurface),
          ),
        ),
      ),
    );
  }
}
