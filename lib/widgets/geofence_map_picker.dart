import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';

/// Interactive embedded map for locating a construction site's geofence center
/// and visualizing the exact radius in meters in real time.
/// Works on both Android/iOS and Flutter Web (Dev Emulator) without API-key friction.
class GeofenceMapPicker extends StatefulWidget {
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final void Function(double lat, double lng) onLocationSelected;
  final VoidCallback? onUseCurrentGps;
  final double height;
  final bool allowFullscreen;
  final bool expandMap;

  const GeofenceMapPicker({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.onLocationSelected,
    this.onUseCurrentGps,
    this.height = 230,
    this.allowFullscreen = true,
    this.expandMap = false,
  });

  @override
  State<GeofenceMapPicker> createState() => _GeofenceMapPickerState();
}

class _GeofenceMapPickerState extends State<GeofenceMapPicker> {
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  bool _locatingGps = false;
  bool _satelliteMode = false;
  String? _searchStatus;
  late double _lastLat;
  late double _lastLng;

  // Crisp dark-mode filter applied locally to standard OSM tiles in Dusk theme
  // (avoids paid dark tile providers while matching Hallmark Dusk seamlessly).
  static const ColorFilter _duskMapFilter = ColorFilter.matrix(<double>[
    -0.88, 0, 0, 0, 232,
    0, -0.88, 0, 0, 232,
    0, 0, -0.82, 0, 238,
    0, 0, 0, 1, 0,
  ]);

  @override
  void initState() {
    super.initState();
    _lastLat = widget.latitude;
    _lastLng = widget.longitude;
  }

  @override
  void didUpdateWidget(covariant GeofenceMapPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.latitude - _lastLat).abs() > 0.00001 ||
        (widget.longitude - _lastLng).abs() > 0.00001) {
      _lastLat = widget.latitude;
      _lastLng = widget.longitude;
      try {
        _mapController.move(
          LatLng(widget.latitude, widget.longitude),
          _mapController.camera.zoom,
        );
      } catch (_) {
        // Ignore if map not ready yet
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<({double lat, double lng})?> _fetchRealGps(BuildContext ctx) async {
    try {
      final provider = ctx.read<AppProvider>();
      await provider.refreshLocation();
      final lat = provider.location.latitud;
      final lng = provider.location.longitud;
      if (lat != null && lng != null) {
        return (lat: lat, lng: lng);
      }
    } catch (_) {
      // Fallback if provider is not in widget tree
    }
    return null;
  }

  Future<void> _handleUseCurrentGps() async {
    if (_locatingGps) return;
    setState(() {
      _locatingGps = true;
      _searchStatus = 'Obteniendo ubicación real GPS…';
    });

    final coords = await _fetchRealGps(context);
    if (!mounted) return;

    if (coords != null) {
      _lastLat = coords.lat;
      _lastLng = coords.lng;
      widget.onLocationSelected(coords.lat, coords.lng);
      try {
        _mapController.move(LatLng(coords.lat, coords.lng), 17.0);
      } catch (_) {}
      setState(() {
        _locatingGps = false;
        _searchStatus =
            'Ubicación real aplicada (${coords.lat.toStringAsFixed(5)}, ${coords.lng.toStringAsFixed(5)})';
      });
    } else {
      widget.onUseCurrentGps?.call();
      setState(() {
        _locatingGps = false;
        _searchStatus = 'No se pudo obtener señal GPS en este momento.';
      });
    }
  }

  Future<void> _searchAddress() async {
    final query = _searchCtrl.text.trim();
    if (query.length < 3) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSearching = true;
      _searchStatus = null;
    });

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query,
        'format': 'json',
        'limit': '1',
      });
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'ConstructCheckApp/2.10'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List && decoded.isNotEmpty) {
          final first = decoded.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat']?.toString() ?? '');
          final lng = double.tryParse(first['lon']?.toString() ?? '');
          if (lat != null && lng != null) {
            _lastLat = lat;
            _lastLng = lng;
            widget.onLocationSelected(lat, lng);
            _mapController.move(LatLng(lat, lng), 16.5);
            if (mounted) {
              setState(() {
                _isSearching = false;
                _searchStatus = first['display_name']?.toString();
              });
            }
            return;
          }
        }
      }
      if (mounted) {
        setState(() {
          _isSearching = false;
          _searchStatus = 'Sin resultados para "$query".';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _searchStatus = 'No se pudo buscar la dirección ahora.';
        });
      }
    }
  }

  Future<void> _openExternalMaps() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${widget.latitude.toStringAsFixed(6)},${widget.longitude.toStringAsFixed(6)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openFullscreenModal() async {
    double modalLat = widget.latitude;
    double modalLng = widget.longitude;
    bool modalLocating = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final maxH = MediaQuery.sizeOf(ctx).height * 0.88;
            return SizedBox(
              height: maxH,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ubicar geocerca en mapa',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: GeofenceMapPicker(
                          latitude: modalLat,
                          longitude: modalLng,
                          radiusMeters: widget.radiusMeters,
                          allowFullscreen: false,
                          expandMap: true,
                          onLocationSelected: (lat, lng) {
                            setSheetState(() {
                              modalLat = lat;
                              modalLng = lng;
                            });
                            widget.onLocationSelected(lat, lng);
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: modalLocating
                                ? null
                                : () async {
                                    setSheetState(() => modalLocating = true);
                                    final coords = await _fetchRealGps(context);
                                    if (!ctx.mounted) return;
                                    if (coords != null) {
                                      setSheetState(() {
                                        modalLat = coords.lat;
                                        modalLng = coords.lng;
                                        modalLocating = false;
                                      });
                                      widget.onLocationSelected(
                                        coords.lat,
                                        coords.lng,
                                      );
                                    } else {
                                      setSheetState(
                                        () => modalLocating = false,
                                      );
                                    }
                                  },
                            icon: modalLocating
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded, size: 17),
                            label: const Text('Mi ubicación'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Navigator.of(sheetCtx).pop(),
                              child: Text(
                                'Usar punto (${modalLat.toStringAsFixed(4)}, ${modalLng.toStringAsFixed(4)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final center = LatLng(widget.latitude, widget.longitude);
    final tileUrl = _satelliteMode
        ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
        : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    final fallbackTileUrl = _satelliteMode
        ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
        : 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';
    final bool applyDuskFilter = AppTheme.isDusk && !_satelliteMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quick address search bar
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchAddress(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Buscar calle, colonia o ciudad…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Buscar en mapa',
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          onPressed: _searchAddress,
                        ),
                ),
              ),
            ),
          ],
        ),
        if (_searchStatus != null) ...[
          const SizedBox(height: 4),
          Text(
            _searchStatus!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
          ),
        ],
        const SizedBox(height: 8),

        // Interactive Map Viewport
        if (widget.expandMap)
          Expanded(
            child: _buildMapViewport(
              center: center,
              tileUrl: tileUrl,
              fallbackTileUrl: fallbackTileUrl,
              applyDuskFilter: applyDuskFilter,
            ),
          )
        else
          SizedBox(
            height: widget.height,
            child: _buildMapViewport(
              center: center,
              tileUrl: tileUrl,
              fallbackTileUrl: fallbackTileUrl,
              applyDuskFilter: applyDuskFilter,
            ),
          ),
      ],
    );
  }

  Widget _buildMapViewport({
    required LatLng center,
    required String tileUrl,
    required String fallbackTileUrl,
    required bool applyDuskFilter,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.borderSubtle),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 16.0,
                onTap: (_, tappedPoint) {
                  _lastLat = tappedPoint.latitude;
                  _lastLng = tappedPoint.longitude;
                  widget.onLocationSelected(
                    tappedPoint.latitude,
                    tappedPoint.longitude,
                  );
                },
              ),
              children: [
                TileLayer(
                  key: ValueKey('tiles_${_satelliteMode ? 'sat' : 'osm'}'),
                  urlTemplate: tileUrl,
                  fallbackUrl: fallbackTileUrl,
                  userAgentPackageName: 'com.uvm.constructcheck',
                  tileBuilder: applyDuskFilter
                      ? (context, tileWidget, tile) => ColorFiltered(
                            colorFilter: _duskMapFilter,
                            child: tileWidget,
                          )
                      : null,
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: center,
                      radius: widget.radiusMeters,
                      useRadiusInMeter: true,
                      color: AppTheme.bsAccent.withValues(alpha: 0.18),
                      borderColor: AppTheme.bsAccent,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 42,
                      height: 42,
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.location_on_rounded,
                        color: const Color(0xFFEA4335),
                        size: 40,
                        shadows: const [
                          Shadow(
                            color: Color(0x55000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Top-left hint pill
            Positioned(
              left: 10,
              top: 10,
              child: BsBadge(
                text: 'Toca el mapa · ${widget.radiusMeters.round()} m',
                variant: BsVariant.dark,
              ),
            ),

            // Top-right compact action buttons (Expand + Satellite/Streets + Google Maps)
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  if (widget.allowFullscreen)
                    _MapMiniBtn(
                      icon: Icons.open_in_full_rounded,
                      tooltip: 'Ampliar mapa',
                      onTap: _openFullscreenModal,
                    ),
                  if (widget.allowFullscreen) const SizedBox(height: 6),
                  _MapMiniBtn(
                    icon: _satelliteMode
                        ? Icons.layers_rounded
                        : Icons.satellite_alt_rounded,
                    tooltip: _satelliteMode
                        ? 'Cambiar a vista de calles'
                        : 'Cambiar a vista satelital',
                    onTap: () =>
                        setState(() => _satelliteMode = !_satelliteMode),
                  ),
                  const SizedBox(height: 6),
                  _MapMiniBtn(
                    icon: Icons.open_in_new_rounded,
                    tooltip: 'Abrir en Google Maps',
                    onTap: _openExternalMaps,
                  ),
                ],
              ),
            ),

            // Bottom-right real GPS location button — ALWAYS visible in compact AND fullscreen modes!
            Positioned(
              right: 8,
              bottom: 8,
              child: _MapMiniBtn(
                icon: Icons.my_location_rounded,
                tooltip: 'Usar mi ubicación real (GPS)',
                loading: _locatingGps,
                onTap: _handleUseCurrentGps,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapMiniBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool loading;

  const _MapMiniBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppTheme.cardBg.withValues(alpha: 0.94),
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: AppTheme.borderSubtle),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: loading ? null : onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: loading
                ? const Padding(
                    padding: EdgeInsets.all(9),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(icon, size: 18, color: AppTheme.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// Read-only compact map thumbnail displaying the active check-in geofence
/// center pin and radius circle without any editing controls.
class GeofenceMapThumbnail extends StatelessWidget {
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final double height;

  const GeofenceMapThumbnail({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    this.height = 170,
  });

  static const ColorFilter _duskMapFilter = ColorFilter.matrix(<double>[
    -0.88, 0, 0, 0, 232,
    0, -0.88, 0, 0, 232,
    0, 0, -0.82, 0, 238,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final center = LatLng(latitude, longitude);
    final bool isDusk = AppTheme.isDusk;
    final tileLayer = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.uvm.constructcheck',
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.borderSubtle),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: radiusMeters > 180 ? 15.2 : 16.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                if (isDusk)
                  ColorFiltered(colorFilter: _duskMapFilter, child: tileLayer)
                else
                  tileLayer,
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: center,
                      radius: radiusMeters,
                      useRadiusInMeter: true,
                      color: AppTheme.bsAccent.withValues(alpha: 0.18),
                      borderColor: AppTheme.bsAccent,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 38,
                      height: 38,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFDC2626),
                        size: 36,
                        shadows: [
                          Shadow(
                            color: Color(0x55000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.radar_rounded, size: 13, color: AppTheme.bsAccent),
                    const SizedBox(width: 5),
                    Text(
                      'Check-In · ${radiusMeters.round()} m',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Material(
                color: AppTheme.cardBg.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    final uri = Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.directions_outlined,
                          size: 15,
                          color: AppTheme.bsAccent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Cómo llegar',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
