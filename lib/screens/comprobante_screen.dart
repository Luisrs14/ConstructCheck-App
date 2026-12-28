import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';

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
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ElevatedButton(
              onPressed: () => context.go('/kiosco'),
              child: const Text('Regresar al Quiosco'),
            ),
          ),
        ),
      );
    }

    final obra = provider.getObraById(record.obraId);
    final accent = record.esEntrada ? AppTheme.bsSuccess : AppTheme.bsWarning;
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm:ss');
    final isSynced =
        record.estadoSync == 'SINCRONIZADO' && !record.hasPendingWrites;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        automaticallyImplyLeading: false,
        title: Text(
          'Comprobante digital',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: BsBadge(
                text: record.tipo,
                variant:
                    record.esEntrada ? BsVariant.success : BsVariant.warning,
                pill: true,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BsAlert(
                variant:
                    record.esEntrada ? BsVariant.success : BsVariant.warning,
                icon: Icons.check_circle_outline_rounded,
                title: '${record.tipo} registrada correctamente',
                message: 'Registro auditable guardado en ConstructCheck.',
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  child: BsCard(
                    topAccentColor: accent,
                    bodyPadding: EdgeInsets.zero,
                    header: Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.empleadoNombre,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        BsBadge(
                          text: isSynced ? 'Sincronizado' : 'Pendiente Sync',
                          variant:
                              isSynced ? BsVariant.success : BsVariant.warning,
                          pill: true,
                        ),
                      ],
                    ),
                    body: Column(
                      children: [
                        _AuditRow(
                          icon: Icons.badge_outlined,
                          label: 'ID Empleado',
                          value: record.empleadoId,
                        ),
                        const Divider(),
                        _AuditRow(
                          icon: Icons.location_city_outlined,
                          label: 'Obra',
                          value:
                              '${obra?.nombre ?? record.obraId} (${record.obraId})',
                        ),
                        const Divider(),
                        _AuditRow(
                          icon: Icons.access_time_rounded,
                          label: 'Fecha y Hora',
                          value: dateFmt.format(record.timestamp),
                        ),
                        const Divider(),
                        _AuditRow(
                          icon: Icons.gps_fixed_rounded,
                          label: 'Coordenadas',
                          value:
                              '${record.latitud.toStringAsFixed(5)}, ${record.longitud.toStringAsFixed(5)}',
                        ),
                        const Divider(),
                        _AuditRow(
                          icon: Icons.radar_rounded,
                          label: 'Distancia',
                          value:
                              '${record.distanciaMetros.toStringAsFixed(1)} metros',
                        ),
                        const Divider(),
                        _AuditRow(
                          icon: Icons.face_retouching_natural_rounded,
                          label: 'Verificación',
                          value: record.requiereAuditoria
                              ? 'Contingencia auditada'
                              : 'Verificación facial válida',
                        ),
                        if (record.requiereAuditoria) ...[
                          const Divider(),
                          _AuditRow(
                            icon: Icons.pending_actions_rounded,
                            label: 'Auditoría',
                            value:
                                'PENDIENTE (${record.motivoExcepcion ?? 'Contingencia 60s'})',
                            valueColor: AppTheme.bsDanger,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _secondsRemaining / _initialSeconds,
                  minHeight: 7,
                  backgroundColor: AppTheme.borderSubtle,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Regresando al quiosco en $_secondsRemaining s…',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.bsDark,
                  foregroundColor: AppTheme.inkOnDark,
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: () {
                  _timer?.cancel();
                  context.go('/kiosco');
                },
                icon: const Icon(Icons.arrow_back_rounded, size: 19),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppTheme.textSecondary),
          const SizedBox(width: 8),
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: valueColor ?? AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
