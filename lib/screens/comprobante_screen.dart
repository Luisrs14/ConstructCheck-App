import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class ComprobanteScreen extends StatefulWidget {
  final AsistenciaModel? asistencia;

  const ComprobanteScreen({
    super.key,
    this.asistencia,
  });

  @override
  State<ComprobanteScreen> createState() => _ComprobanteScreenState();
}

class _ComprobanteScreenState extends State<ComprobanteScreen> {
  static const int _initialSeconds = 4;
  int _secondsRemaining = _initialSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        context.go('/kiosco');
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final record = widget.asistencia ?? provider.lastComprobante;

    if (record == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Comprobante Digital')),
        body: Center(
          child: ElevatedButton(
            onPressed: () => context.go('/kiosco'),
            child: const Text('Regresar al Quiosco'),
          ),
        ),
      );
    }

    final obra = provider.getObraById(record.obraId);
    final accent =
        record.esEntrada ? AppTheme.greenSuccess : AppTheme.orangeAction;
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm:ss');
    final isSynced =
        record.estadoSync == 'SINCRONIZADO' && !record.hasPendingWrites;

    return Scaffold(
      backgroundColor: AppTheme.navyPrimary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.45),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 52,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${record.tipo} REGISTRADA',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Comprobante Digital Auditable ConstructCheck',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                record.empleadoNombre,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.navyPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                record.tipo,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        _AuditRow(
                          icon: Icons.badge_outlined,
                          label: 'ID Empleado',
                          value: record.empleadoId,
                        ),
                        _AuditRow(
                          icon: Icons.location_city_rounded,
                          label: 'Obra',
                          value:
                              '${obra?.nombre ?? record.obraId} (${record.obraId})',
                        ),
                        _AuditRow(
                          icon: Icons.access_time_filled_rounded,
                          label: 'Fecha y Hora',
                          value: dateFmt.format(record.timestamp),
                        ),
                        _AuditRow(
                          icon: Icons.gps_fixed_rounded,
                          label: 'Coordenadas GPS',
                          value:
                              '${record.latitud.toStringAsFixed(5)}, ${record.longitud.toStringAsFixed(5)}',
                        ),
                        _AuditRow(
                          icon: Icons.radar_rounded,
                          label: 'Distancia al centro',
                          value:
                              '${record.distanciaMetros.toStringAsFixed(1)} metros',
                        ),
                        _AuditRow(
                          icon: record.metodoVerificacion == 'HUELLA_DIGITAL'
                              ? Icons.fingerprint_rounded
                              : Icons.face_retouching_natural_rounded,
                          label: 'Verificación',
                          value: record.metodoVerificacion == 'HUELLA_DIGITAL'
                              ? 'Huella Digital del dispositivo (100%)'
                              : '${record.confianzaFacial.toStringAsFixed(1)}% (${record.metodoVerificacion})',
                        ),
                        _AuditRow(
                          icon: isSynced
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_upload_rounded,
                          label: 'Estado Sync',
                          value: isSynced
                              ? 'SINCRONIZADO EN FIRESTORE'
                              : 'PENDIENTE_SYNC (COLA OFFLINE)',
                          valueColor: isSynced
                              ? AppTheme.greenSuccess
                              : AppTheme.orangeAction,
                        ),
                        if (record.requiereAuditoria)
                          _AuditRow(
                            icon: Icons.pending_actions_rounded,
                            label: 'Revisión Admin',
                            value:
                                'PENDIENTE DE AUDITORÍA (${record.motivoExcepcion ?? 'Contingencia 60s'})',
                            valueColor: AppTheme.orangeAction,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _secondsRemaining / _initialSeconds,
                minHeight: 8,
                borderRadius: BorderRadius.circular(6),
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
              const SizedBox(height: 10),
              Text(
                'Regresando automáticamente al quiosco en $_secondsRemaining s...',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.navyPrimary,
                  minimumSize: const Size(double.infinity, 56),
                ),
                onPressed: () {
                  _timer?.cancel();
                  context.go('/kiosco');
                },
                icon: const Icon(Icons.home_rounded),
                label: const Text('Volver al Quiosco Ahora'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _AuditRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AppTheme.navyPrimary),
          const SizedBox(width: 10),
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: valueColor ?? AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
