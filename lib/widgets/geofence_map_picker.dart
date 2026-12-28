import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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

  const GeofenceMapPicker({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.onLocationSelected,
    this.onUseCurrentGps,
    this.height = 230,
    this.allowFullscreen = true,
  });

  @override
  State<GeofenceMapPicker> createState() => _GeofenceMapPickerState();
}

class _GeofenceMapPickerState extends State<GeofenceMapPicker> {
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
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
        headers: {'User-Agent': 'ConstructCheckApp/2.9'},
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
            final maxH = MediaQuery.sizeOf(ctx).height * 0.84;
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
                          height: maxH - 170,
                          allowFullscreen: false,
                          onUseCurrentGps: widget.onUseCurrentGps,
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
                      ElevatedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: Text(
                          'Usar punto (${modalLat.toStringAsFixed(5)}, ${modalLng.toStringAsFixed(5)})',
                        ),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: widget.height,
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
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.location_on_rounded,
                            color: AppTheme.bsDanger,
                            size: 36,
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

                // Bottom-right center on GPS button
                if (widget.onUseCurrentGps != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _MapMiniBtn(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Usar mi GPS actual',
                      onTap: widget.onUseCurrentGps!,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MapMiniBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapMiniBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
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
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 17, color: AppTheme.textPrimary),
          ),
        ),
      ),
    );
  }
}
