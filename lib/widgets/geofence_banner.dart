import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import '../models/obra_model.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'worker_live_geofence_map.dart';

class GeofenceBanner extends StatefulWidget {
  final ObraModel obra;
  final double? distanceMeters;
  final bool isWithinGeofence;
  final bool isSimulated;
  final bool isRefreshing;
  final String? locationError;
  final bool showTestHint;
  final double? userLat;
  final double? userLng;
  final bool isLiveTracking;
  final bool showInteractiveMap;
  final VoidCallback onRefresh;

  const GeofenceBanner({
    super.key,
    required this.obra,
    required this.distanceMeters,
    required this.isWithinGeofence,
    required this.isSimulated,
    required this.isRefreshing,
    required this.locationError,
    this.showTestHint = false,
    this.userLat,
    this.userLng,
    this.isLiveTracking = false,
    this.showInteractiveMap = false,
    required this.onRefresh,
  });

  @override
  State<GeofenceBanner> createState() => _GeofenceBannerState();
}

class _GeofenceBannerState extends State<GeofenceBanner> {
  bool _mapExpanded = true;

  @override
  Widget build(BuildContext context) {
    final bool hasFix = widget.distanceMeters != null;
    final bool isPermissionDenied = !hasFix &&
        widget.locationError != null &&
        (widget.locationError!.toLowerCase().contains('permiso') ||
            widget.locationError!.toLowerCase().contains('deneg'));
    final BsVariant variant;
    final Color iconColor;
    final IconData icon;
    final String title;
    final String subtitle;

    if (widget.isWithinGeofence && hasFix) {
      variant = BsVariant.success;
      iconColor = AppTheme.bsSuccessText;
      icon = Icons.check_circle_outline_rounded;
      title = widget.isSimulated
          ? 'Dentro de geocerca (GPS simulado)'
          : 'Dentro de geocerca permitida';
      subtitle =
          'Distancia: ${formatGeofenceDistance(widget.distanceMeters!)} · Radio: ${widget.obra.radioMetros.toStringAsFixed(0)} m${widget.isLiveTracking && !widget.isSimulated ? ' · En vivo' : ''}';
    } else if (hasFix) {
      variant = BsVariant.danger;
      iconColor = AppTheme.bsDangerText;
      icon = Icons.error_outline_rounded;
      title = 'Fuera de geocerca: registro bloqueado';
      subtitle =
          'A ${formatGeofenceDistance(widget.distanceMeters!)} del centro · Máximo: ${widget.obra.radioMetros.toStringAsFixed(0)} m${widget.isLiveTracking ? ' · En vivo' : ''}';
    } else if (isPermissionDenied) {
      variant = BsVariant.warning;
      iconColor = AppTheme.bsWarningText;
      icon = Icons.location_disabled_rounded;
      title = 'Permiso de ubicación necesario';
      subtitle =
          'Necesitamos tu GPS para confirmar que estás dentro de la obra.';
    } else {
      variant = BsVariant.warning;
      iconColor = AppTheme.bsWarningText;
      icon = Icons.gps_off_rounded;
      title = 'Buscando señal GPS en vivo…';
      subtitle = widget.locationError ??
          (widget.showTestHint
              ? 'Activa el GPS o habilita "Simular GPS en Obra" para pruebas.'
              : 'Activa el GPS para validar tu ubicación en obra.');
    }

    final Widget trailingActions = isPermissionDenied
        ? TextButton.icon(
            onPressed: () {
              Geolocator.openAppSettings();
            },
            icon: Icon(Icons.settings_outlined, size: 16, color: iconColor),
            label: Text(
              'Ajustes',
              style: TextStyle(
                color: iconColor,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showInteractiveMap)
                IconButton(
                  tooltip: _mapExpanded ? 'Ocultar mapa' : 'Ver mapa en vivo',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _mapExpanded = !_mapExpanded),
                  icon: Icon(
                    _mapExpanded
                        ? Icons.expand_less_rounded
                        : Icons.map_outlined,
                    color: iconColor,
                    size: 20,
                  ),
                ),
              IconButton(
                tooltip: 'Actualizar GPS',
                visualDensity: VisualDensity.compact,
                onPressed: widget.isRefreshing ? null : widget.onRefresh,
                icon: widget.isRefreshing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: iconColor,
                        ),
                      )
                    : Icon(
                        Icons.my_location_rounded,
                        color: iconColor,
                        size: 19,
                      ),
              ),
            ],
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BsAlert(
            variant: variant,
            icon: icon,
            title: title,
            message: subtitle,
            trailing: trailingActions,
          ),
          if (widget.showInteractiveMap)
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 220),
              sizeCurve: Curves.easeOutCubic,
              crossFadeState: _mapExpanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: 8),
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
                  height: 158,
                ),
              ),
              secondChild: const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}
