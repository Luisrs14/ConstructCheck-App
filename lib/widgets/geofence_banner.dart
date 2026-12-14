import 'package:material_ui/material_ui.dart';
import '../models/obra_model.dart';
import '../theme/app_theme.dart';

class GeofenceBanner extends StatelessWidget {
  final ObraModel obra;
  final double? distanceMeters;
  final bool isWithinGeofence;
  final bool isSimulated;
  final bool isRefreshing;
  final String? locationError;
  final VoidCallback onRefresh;

  const GeofenceBanner({
    super.key,
    required this.obra,
    required this.distanceMeters,
    required this.isWithinGeofence,
    required this.isSimulated,
    required this.isRefreshing,
    required this.locationError,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasFix = distanceMeters != null;
    final Color accentColor;
    final Color bgColor;
    final IconData icon;
    final String title;
    final String subtitle;

    if (isWithinGeofence && hasFix) {
      accentColor = AppTheme.greenSuccess;
      bgColor = AppTheme.greenSoft;
      icon = Icons.verified_user_rounded;
      title = isSimulated
          ? 'DENTRO DE GEOCERCA (GPS SIMULADO)'
          : 'DENTRO DE GEOCERCA PERMITIDA';
      subtitle =
          'Distancia: ${distanceMeters!.toStringAsFixed(1)} m / Radio: ${obra.radioMetros.toStringAsFixed(0)} m';
    } else if (hasFix) {
      accentColor = AppTheme.redDanger;
      bgColor = AppTheme.redSoft;
      icon = Icons.gpp_bad_rounded;
      title = 'FUERA DE GEOCERCA — REGISTRO BLOQUEADO';
      subtitle =
          'Distancia: ${distanceMeters!.toStringAsFixed(1)} m (Máximo: ${obra.radioMetros.toStringAsFixed(0)} m)';
    } else {
      accentColor = AppTheme.orangeAction;
      bgColor = AppTheme.orangeSoft;
      icon = Icons.gps_off_rounded;
      title = 'GPS SIN SEÑAL FIJA';
      subtitle = locationError ??
          'Activa el GPS o usa "Simular GPS en Obra" en la barra superior.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: accentColor, width: 2.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualizar GPS',
            onPressed: isRefreshing ? null : onRefresh,
            icon: isRefreshing
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: accentColor,
                    ),
                  )
                : Icon(Icons.my_location_rounded, color: accentColor),
          ),
        ],
      ),
    );
  }
}
