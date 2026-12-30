import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

/// Compact side-by-side map thumbnails showing the geofence BEFORE (current)
/// and AFTER (proposed) when reviewing a Supervisor's OBRA_CONFIG change request.
class GeofenceDiffPreview extends StatelessWidget {
  final double oldLat;
  final double oldLng;
  final double oldRadius;
  final double newLat;
  final double newLng;
  final double newRadius;

  const GeofenceDiffPreview({
    super.key,
    required this.oldLat,
    required this.oldLng,
    required this.oldRadius,
    required this.newLat,
    required this.newLng,
    required this.newRadius,
  });

  static const ColorFilter _duskMapFilter = ColorFilter.matrix(<double>[
    -0.88, 0, 0, 0, 232,
    0, -0.88, 0, 0, 232,
    0, 0, -0.82, 0, 238,
    0, 0, 0, 1, 0,
  ]);

  /// Computes a crisp zoom level where the full circle diameter comfortably fits
  /// inside a ~120px thumbnail.
  static double zoomForRadius(double radiusMeters) {
    final safeRadius = radiusMeters.clamp(25.0, 2500.0);
    // Roughly 3.4x radius spans ~120px width
    final zoom = 16.5 - (math.log(safeRadius / 65.0) / math.ln2);
    return zoom.clamp(12.2, 17.2);
  }

  /// Haversine distance in meters between old and new centers.
  static double centerShiftMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return const Distance().as(
      LengthUnit.Meter,
      LatLng(lat1, lng1),
      LatLng(lat2, lng2),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDusk = AppTheme.isDusk;
    try {
      isDusk = context.watch<AppProvider>().isDuskTheme;
    } catch (_) {
      // Fallback when rendered outside AppProvider (e.g. isolated tests)
    }

    final shiftMeters = centerShiftMeters(oldLat, oldLng, newLat, newLng);
    final radiusDelta = newRadius.round() - oldRadius.round();
    final sameZoom = zoomForRadius(math.max(oldRadius, newRadius));

    final summaryParts = <String>[
      if (shiftMeters >= 1)
        'Centro movido ${shiftMeters.round()} m'
      else
        'Mismo centro',
      if (radiusDelta != 0)
        'Radio ${radiusDelta > 0 ? '+' : ''}$radiusDelta m'
      else
        'Radio sin cambio (${newRadius.round()} m)',
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.compare_outlined,
                size: 15,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'VISTA PREVIA DE GEOCERCA',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              Text(
                summaryParts.join(' · '),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.bsAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _MiniGeofenceCard(
                  badgeLabel: 'ANTES',
                  radiusLabel: '${oldRadius.round()} m',
                  coordsLabel:
                      '${oldLat.toStringAsFixed(4)}, ${oldLng.toStringAsFixed(4)}',
                  center: LatLng(oldLat, oldLng),
                  radiusMeters: oldRadius,
                  zoom: sameZoom,
                  accentColor: const Color(0xFF64748B),
                  isProposed: false,
                  isDusk: isDusk,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniGeofenceCard(
                  badgeLabel: 'DESPUÉS',
                  radiusLabel: '${newRadius.round()} m',
                  coordsLabel:
                      '${newLat.toStringAsFixed(4)}, ${newLng.toStringAsFixed(4)}',
                  center: LatLng(newLat, newLng),
                  radiusMeters: newRadius,
                  zoom: sameZoom,
                  accentColor: const Color(0xFFEA580C),
                  isProposed: true,
                  isDusk: isDusk,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniGeofenceCard extends StatelessWidget {
  final String badgeLabel;
  final String radiusLabel;
  final String coordsLabel;
  final LatLng center;
  final double radiusMeters;
  final double zoom;
  final Color accentColor;
  final bool isProposed;
  final bool isDusk;

  const _MiniGeofenceCard({
    required this.badgeLabel,
    required this.radiusLabel,
    required this.coordsLabel,
    required this.center,
    required this.radiusMeters,
    required this.zoom,
    required this.accentColor,
    required this.isProposed,
    required this.isDusk,
  });

  @override
  Widget build(BuildContext context) {
    final mapWidget = FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.uvm.constructcheck',
        ),
        CircleLayer(
          circles: [
            CircleMarker(
              point: center,
              radius: radiusMeters,
              useRadiusInMeter: true,
              color: accentColor.withValues(alpha: 0.22),
              borderColor: accentColor,
              borderStrokeWidth: 2,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: center,
              width: 18,
              height: 18,
              child: Container(
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isProposed
              ? accentColor.withValues(alpha: 0.55)
              : AppTheme.borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: isProposed ? accentColor : AppTheme.textSecondary,
                  ),
                ),
                Text(
                  radiusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 112,
            child: IgnorePointer(
              child: isDusk
                  ? ColorFiltered(
                      colorFilter: GeofenceDiffPreview._duskMapFilter,
                      child: mapWidget,
                    )
                  : mapWidget,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Text(
              coordsLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontFamily: 'IBM Plex Mono',
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
