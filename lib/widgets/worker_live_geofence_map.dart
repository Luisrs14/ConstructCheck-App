import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../models/obra_model.dart';
import '../theme/app_theme.dart';

/// Formats a distance in meters into a crisp Spanish label (e.g. `42 m`, `1.3 km`).
String formatGeofenceDistance(double meters) {
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }
  return '${meters.round()} m';
}

/// Computes an ideal initial zoom level so the geofence circle sits centered
/// and clearly visible inside the map viewport.
double computeGeofenceInitialZoom(double radiusMeters) {
  final safeRadius = radiusMeters.clamp(25.0, 2500.0);
  final zoom = 16.4 - (math.log(safeRadius / 85.0) / math.ln2);
  return zoom.clamp(12.2, 17.5);
}

/// Interactive live geofence map for the Worker check-in screen:
/// - Defaults ALWAYS centered on the construction site's geofence circle.
/// - User is completely free to pan & zoom anywhere without camera hijacking.
/// - Draws the geofence circle around the site, a distinct person-beacon pin
///   for the worker ("Tú"), and a live connecting distance line between both.
/// - Updates pin, line, and distance automatically as live GPS fixes arrive.
class WorkerLiveGeofenceMap extends StatefulWidget {
  final ObraModel obra;
  final double? userLat;
  final double? userLng;
  final double? distanceMeters;
  final bool isWithinGeofence;
  final bool isSimulated;
  final bool isLiveTracking;
  final bool isRefreshing;
  final double height;
  final bool allowFullscreen;
  final VoidCallback onRefresh;

  const WorkerLiveGeofenceMap({
    super.key,
    required this.obra,
    required this.userLat,
    required this.userLng,
    required this.distanceMeters,
    required this.isWithinGeofence,
    required this.isSimulated,
    required this.isLiveTracking,
    required this.isRefreshing,
    required this.onRefresh,
    this.height = 168,
    this.allowFullscreen = true,
  });

  @override
  State<WorkerLiveGeofenceMap> createState() => _WorkerLiveGeofenceMapState();
}

class _WorkerLiveGeofenceMapState extends State<WorkerLiveGeofenceMap> {
  final MapController _mapController = MapController();
  late String _lastObraKey;

  // Crisp dark-mode filter matching Hallmark Dusk without paid tile providers
  static const ColorFilter _duskMapFilter = ColorFilter.matrix(<double>[
    -0.88, 0, 0, 0, 232,
    0, -0.88, 0, 0, 232,
    0, 0, -0.82, 0, 238,
    0, 0, 0, 1, 0,
  ]);

  String _obraKey(ObraModel o) =>
      '${o.id}|${o.latitud.toStringAsFixed(5)}|${o.longitud.toStringAsFixed(5)}|${o.radioMetros.round()}';

  @override
  void initState() {
    super.initState();
    _lastObraKey = _obraKey(widget.obra);
  }

  @override
  void didUpdateWidget(covariant WorkerLiveGeofenceMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-center ONLY when the active site itself changes — never hijack when
    // the user is freely panning/zooming or when live GPS updates arrive.
    final nextKey = _obraKey(widget.obra);
    if (nextKey != _lastObraKey) {
      _lastObraKey = nextKey;
      _centerOnGeofence();
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _centerOnGeofence() {
    try {
      _mapController.move(
        LatLng(widget.obra.latitud, widget.obra.longitud),
        computeGeofenceInitialZoom(widget.obra.radioMetros),
      );
    } catch (_) {
      // Ignore if map controller is not yet attached
    }
  }

  void _centerOnUser() {
    widget.onRefresh();
    if (widget.userLat != null && widget.userLng != null) {
      try {
        _mapController.move(
          LatLng(widget.userLat!, widget.userLng!),
          math.max(_mapController.camera.zoom, 16.5),
        );
      } catch (_) {}
    }
  }

  void _fitBothPoints() {
    if (widget.userLat == null || widget.userLng == null) {
      _centerOnGeofence();
      return;
    }
    try {
      final bounds = LatLngBounds.fromPoints([
        LatLng(widget.obra.latitud, widget.obra.longitud),
        LatLng(widget.userLat!, widget.userLng!),
      ]);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(42),
          maxZoom: 17.5,
        ),
      );
    } catch (_) {
      _centerOnGeofence();
    }
  }

  Future<void> _openFullscreenModal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg, // Strictly 100% solid opaque surface
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        final maxH = MediaQuery.sizeOf(sheetCtx).height * 0.86;
        final hasFix = widget.distanceMeters != null;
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
                      Icon(
                        Icons.radar_rounded,
                        size: 20,
                        color: widget.isWithinGeofence
                            ? AppTheme.bsSuccess
                            : AppTheme.bsAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mapa de geocerca · ${widget.obra.nombre}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              hasFix
                                  ? 'Distancia en vivo: ${formatGeofenceDistance(widget.distanceMeters!)} · Radio permitido: ${widget.obra.radioMetros.round()} m'
                                  : 'Radio permitido: ${widget.obra.radioMetros.round()} m · Buscando señal GPS…',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: WorkerLiveGeofenceMap(
                      obra: widget.obra,
                      userLat: widget.userLat,
                      userLng: widget.userLng,
                      distanceMeters: widget.distanceMeters,
                      isWithinGeofence: widget.isWithinGeofence,
                      isSimulated: widget.isSimulated,
                      isLiveTracking: widget.isLiveTracking,
                      isRefreshing: widget.isRefreshing,
                      onRefresh: widget.onRefresh,
                      height: double.infinity,
                      allowFullscreen: false,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _LegendItem(
                        color: widget.isWithinGeofence
                            ? AppTheme.bsSuccess
                            : AppTheme.bsDanger,
                        label: 'Geocerca (${widget.obra.radioMetros.round()} m)',
                        isCircle: true,
                      ),
                      const SizedBox(width: 16),
                      _LegendItem(
                        color: widget.isWithinGeofence
                            ? const Color(0xFF15803D)
                            : const Color(0xFF2563EB),
                        label: 'Tu ubicación (Tú)',
                        isCircle: false,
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
  }

  @override
  Widget build(BuildContext context) {
    final siteCenter = LatLng(widget.obra.latitud, widget.obra.longitud);
    final bool hasUserCoords = widget.userLat != null && widget.userLng != null;
    final LatLng? userPoint =
        hasUserCoords ? LatLng(widget.userLat!, widget.userLng!) : null;
    final bool showConnectorLine =
        userPoint != null && (widget.distanceMeters ?? 0) >= 2.0;

    final Color geofenceColor = widget.isWithinGeofence
        ? const Color(0xFF16A34A)
        : const Color(0xFFDC2626);
    final Color lineColor = widget.isWithinGeofence
        ? const Color(0xFF15803D)
        : const Color(0xFF1D4ED8);
    final Color userPinColor = widget.isWithinGeofence
        ? const Color(0xFF16A34A)
        : const Color(0xFF2563EB);

    final mapWidget = FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: siteCenter,
        initialZoom: computeGeofenceInitialZoom(widget.obra.radioMetros),
        minZoom: 4,
        maxZoom: 19,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.uvm.constructcheck',
          tileBuilder: AppTheme.isDusk
              ? (context, tileWidget, tile) => ColorFiltered(
                    colorFilter: _duskMapFilter,
                    child: tileWidget,
                  )
              : null,
        ),
        // Geofence perimeter circle centered on the construction site
        CircleLayer(
          circles: [
            CircleMarker(
              point: siteCenter,
              radius: widget.obra.radioMetros,
              useRadiusInMeter: true,
              color: geofenceColor.withValues(alpha: 0.16),
              borderColor: geofenceColor.withValues(alpha: 0.85),
              borderStrokeWidth: 2.2,
            ),
          ],
        ),
        // Live connecting line between geofence center and the worker's position
        if (showConnectorLine)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [siteCenter, userPoint],
                strokeWidth: 3.5,
                color: lineColor,
              ),
            ],
          ),
        // Markers: site center badge + distinct worker ("Tú") live pin
        MarkerLayer(
          markers: [
            Marker(
              point: siteCenter,
              width: 32,
              height: 32,
              alignment: Alignment.center,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: geofenceColor, width: 2.2),
                ),
                child: Icon(
                  Icons.location_city_rounded,
                  size: 16,
                  color: geofenceColor,
                ),
              ),
            ),
            if (userPoint != null)
              Marker(
                point: userPoint,
                width: 66,
                height: 62,
                alignment: Alignment.center,
                child: _UserLocationPin(color: userPinColor),
              ),
          ],
        ),
      ],
    );

    final Widget container = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.borderSubtle),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: mapWidget),
            // Top-left live distance pill
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LivePulseDot(
                      active: widget.isLiveTracking,
                      color: widget.isWithinGeofence
                          ? AppTheme.bsSuccess
                          : (widget.distanceMeters != null
                              ? AppTheme.bsDanger
                              : AppTheme.bsWarning),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.distanceMeters != null
                          ? '${formatGeofenceDistance(widget.distanceMeters!)} · ${widget.isSimulated ? 'Simulado' : 'En vivo'}'
                          : 'Buscando GPS…',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Top-right fullscreen toggle
            if (widget.allowFullscreen)
              Positioned(
                top: 8,
                right: 8,
                child: _MapActionIconButton(
                  tooltip: 'Expandir mapa',
                  icon: Icons.open_in_full_rounded,
                  onTap: _openFullscreenModal,
                ),
              ),
            // Bottom-right free navigation helpers (re-center site / user / both)
            Positioned(
              bottom: 8,
              right: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasUserCoords && !widget.isWithinGeofence) ...[
                    _MapActionIconButton(
                      tooltip: 'Ver obra y mi ubicación',
                      icon: Icons.fit_screen_rounded,
                      onTap: _fitBothPoints,
                    ),
                    const SizedBox(width: 6),
                  ],
                  _MapActionIconButton(
                    tooltip: 'Centrar en geocerca',
                    icon: Icons.filter_center_focus_rounded,
                    onTap: _centerOnGeofence,
                  ),
                  const SizedBox(width: 6),
                  _MapActionIconButton(
                    tooltip: 'Ir a mi ubicación',
                    icon: Icons.my_location_rounded,
                    accent: true,
                    loading: widget.isRefreshing,
                    onTap: _centerOnUser,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.height.isFinite) {
      return SizedBox(height: widget.height, child: container);
    }
    return container;
  }
}

/// Distinct worker location marker with a soft outer halo, high-contrast
/// person icon, and compact "Tú" badge so it is unmistakably the user.
class _UserLocationPin extends StatelessWidget {
  final Color color;

  const _UserLocationPin({required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.22),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
            child: const Icon(
              Icons.person_rounded,
              size: 16,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 1.2),
          ),
          child: const Text(
            'Tú',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
  }
}

class _LivePulseDot extends StatelessWidget {
  final bool active;
  final Color color;

  const _LivePulseDot({required this.active, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.25) : Colors.transparent,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 6.5,
        height: 6.5,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _MapActionIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool accent;
  final bool loading;

  const _MapActionIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.accent = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: accent ? AppTheme.bsAccent : AppTheme.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: accent ? AppTheme.bsAccent : AppTheme.borderSubtle,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: loading ? null : onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent ? AppTheme.bsAccentInk : AppTheme.textPrimary,
                      ),
                    )
                  : Icon(
                      icon,
                      size: 17,
                      color: accent ? AppTheme.bsAccentInk : AppTheme.textPrimary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isCircle;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.isCircle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: isCircle ? color.withValues(alpha: 0.25) : color,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.8),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
