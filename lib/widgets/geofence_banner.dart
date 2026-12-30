import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import '../models/obra_model.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';

class GeofenceBanner extends StatelessWidget {
  final ObraModel obra;
  final double? distanceMeters;
  final bool isWithinGeofence;
  final bool isSimulated;
  final bool isRefreshing;
  final String? locationError;
  final bool showTestHint;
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
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasFix = distanceMeters != null;
    final bool isPermissionDenied = !hasFix &&
        locationError != null &&
        (locationError!.toLowerCase().contains('permiso') ||
            locationError!.toLowerCase().contains('deneg'));
    final BsVariant variant;
    final Color iconColor;
    final IconData icon;
    final String title;
    final String subtitle;

    if (isWithinGeofence && hasFix) {
      variant = BsVariant.success;
      iconColor = AppTheme.bsSuccessText;
      icon = Icons.check_circle_outline_rounded;
      title = isSimulated
          ? 'Dentro de geocerca (GPS simulado)'
          : 'Dentro de geocerca permitida';
      subtitle =
          'Distancia: ${distanceMeters!.toStringAsFixed(1)} m, radio máximo: ${obra.radioMetros.toStringAsFixed(0)} m';
    } else if (hasFix) {
      variant = BsVariant.danger;
      iconColor = AppTheme.bsDangerText;
      icon = Icons.error_outline_rounded;
      title = 'Fuera de geocerca: registro bloqueado';
      subtitle =
          'Distancia: ${distanceMeters!.toStringAsFixed(1)} m (máximo: ${obra.radioMetros.toStringAsFixed(0)} m)';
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
      title = 'Sin señal GPS fija';
      subtitle = locationError ??
          (showTestHint
              ? 'Activa el GPS o habilita "Simular GPS en Obra" para pruebas.'
              : 'Activa el GPS para validar tu ubicación en obra.');
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: BsAlert(
        variant: variant,
        icon: icon,
        title: title,
        message: subtitle,
        trailing: isPermissionDenied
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
            : IconButton(
                tooltip: 'Actualizar GPS',
                visualDensity: VisualDensity.compact,
                onPressed: isRefreshing ? null : onRefresh,
                icon: isRefreshing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: iconColor,
                        ),
                      )
                    : Icon(Icons.my_location_rounded,
                        color: iconColor, size: 20),
              ),
      ),
    );
  }
}
