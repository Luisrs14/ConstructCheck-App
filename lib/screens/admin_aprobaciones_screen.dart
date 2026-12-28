import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/solicitud_cambio_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/smooth_segmented_control.dart';

/// Admin approval inbox for changes submitted by Supervisors
/// (site coordinates/radius/schedule and worker creation/edits/biometrics).
class AdminAprobacionesScreen extends StatefulWidget {
  const AdminAprobacionesScreen({super.key});

  @override
  State<AdminAprobacionesScreen> createState() =>
      _AdminAprobacionesScreenState();
}

class _AdminAprobacionesScreenState extends State<AdminAprobacionesScreen> {
  int _tab = 0; // 0 = Pendientes, 1 = Historial
  int _direction = 1;

  Future<void> _resolver(
    SolicitudCambioModel item, {
    required bool aprobar,
  }) async {
    final notaCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          aprobar ? 'Aprobar solicitud' : 'Rechazar solicitud',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              item.resumen,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notaCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: aprobar
                    ? 'Nota opcional'
                    : 'Motivo de rechazo (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: aprobar ? AppTheme.bsSuccess : AppTheme.bsDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(aprobar ? 'Aprobar y aplicar' : 'Rechazar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await context.read<AppProvider>().resolverSolicitudCambio(
              solicitud: item,
              aprobar: aprobar,
              notaAdmin: notaCtrl.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor:
                  aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
              content: Text(
                aprobar
                    ? 'Cambio aprobado y aplicado.'
                    : 'Solicitud rechazada. Se mantuvo el estado anterior.',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.bsDanger,
              content: Text('No se pudo procesar: $e'),
            ),
          );
        }
      }
    }
    notaCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final pendientes = provider.solicitudesPendientes;
    final historial =
        provider.solicitudesCambio.where((s) => !s.isPendiente).toList();

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Aprobaciones',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: SmoothSegmentedControl(
              selectedIndex: _tab,
              onChanged: (idx) => setState(() {
                _direction = idx > _tab ? 1 : -1;
                _tab = idx;
              }),
              items: [
                SmoothSegmentItem(
                  label: 'Pendientes',
                  badgeCount: pendientes.length,
                ),
                const SmoothSegmentItem(label: 'Historial'),
              ],
            ),
          ),
          Expanded(
            child: SmoothContentSwitcher(
              direction: _direction,
              child: _tab == 0
                  ? _buildList(
                      key: const ValueKey('aprob_pendientes'),
                      items: pendientes,
                      emptyText: 'No hay solicitudes pendientes por aprobar.',
                      showActions: true,
                    )
                  : _buildList(
                      key: const ValueKey('aprob_historial'),
                      items: historial,
                      emptyText: 'Aún no hay solicitudes resueltas.',
                      showActions: false,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList({
    required Key key,
    required List<SolicitudCambioModel> items,
    required String emptyText,
    required bool showActions,
  }) {
    final fmt = DateFormat('dd MMM yyyy · HH:mm');
    if (items.isEmpty) {
      return Center(
        key: key,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyText,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        final fotoB64 = item.datosPropuestos['fotoBase64']?.toString();

        return BsCard(
          bodyPadding: const EdgeInsets.all(14),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BsBadge(
                    text: item.tipoLabel,
                    variant: BsVariant.info,
                  ),
                  const Spacer(),
                  BsBadge(
                    text: item.isPendiente
                        ? 'Pendiente'
                        : item.isAprobada
                            ? 'Aprobada'
                            : 'Rechazada',
                    variant: item.isPendiente
                        ? BsVariant.warning
                        : item.isAprobada
                            ? BsVariant.success
                            : BsVariant.danger,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (fotoB64 != null && fotoB64.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        base64Decode(fotoB64),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.resumen,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Por ${item.solicitadoPor} · ${fmt.format(item.fechaSolicitud)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildDiffSummary(item),
              if (item.notaAdmin != null && item.notaAdmin!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Nota Admin: ${item.notaAdmin}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              if (showActions && item.isPendiente) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.bsDanger,
                          side: BorderSide(color: AppTheme.bsDangerBorder),
                        ),
                        onPressed: () => _resolver(item, aprobar: false),
                        child: const Text('Rechazar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.bsSuccess,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _resolver(item, aprobar: true),
                        child: const Text('Aprobar'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildDiffSummary(SolicitudCambioModel item) {
    final lines = <String>[];
    final prev = item.datosAnteriores;
    final next = item.datosPropuestos;

    if (item.tipo == SolicitudCambioModel.tipoObraConfig) {
      if (prev['horaEntrada'] != next['horaEntrada'] ||
          prev['horaSalida'] != next['horaSalida']) {
        lines.add(
          'Horario: ${prev['horaEntrada'] ?? '-'}–${prev['horaSalida'] ?? '-'} → ${next['horaEntrada'] ?? '-'}–${next['horaSalida'] ?? '-'}',
        );
      }
      if (prev['radioMetros'] != next['radioMetros']) {
        lines.add(
          'Radio: ${(prev['radioMetros'] as num?)?.round() ?? '-'} m → ${(next['radioMetros'] as num?)?.round() ?? '-'} m',
        );
      }
      if (prev['latitud'] != next['latitud'] ||
          prev['longitud'] != next['longitud']) {
        lines.add(
          'GPS: ${(next['latitud'] as num?)?.toStringAsFixed(5) ?? '-'}, ${(next['longitud'] as num?)?.toStringAsFixed(5) ?? '-'}',
        );
      }
    } else if (item.tipo == SolicitudCambioModel.tipoEmpleadoCrear) {
      lines.add('Nombre: ${next['nombre'] ?? '-'}');
      lines.add(
        'Puesto: ${next['puesto'] ?? '-'} · ${next['cuadrilla'] ?? '-'}',
      );
      if (next['perfilFacialRegistrado'] == true) {
        lines.add('Biometría facial: 5 vistas capturadas');
      }
    } else if (item.tipo == SolicitudCambioModel.tipoEmpleadoEditar) {
      for (final field in ['nombre', 'puesto', 'cuadrilla']) {
        if (prev[field] != next[field]) {
          lines.add('${field[0].toUpperCase()}${field.substring(1)}: ${prev[field] ?? '-'} → ${next[field] ?? '-'}');
        }
      }
    } else if (item.tipo == SolicitudCambioModel.tipoEmpleadoBiometria) {
      lines.add('Nueva captura biométrica facial lista para reemplazar el perfil actual.');
    }

    if (lines.isEmpty) {
      lines.add('Sin diferencias adicionales registradas.');
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.wellBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                line,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
