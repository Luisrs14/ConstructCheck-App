import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../models/gasto_ticket_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/overtime_detail_modal.dart';
import '../widgets/smooth_segmented_control.dart';

/// Centro Unificado de Aprobaciones del Administrador:
/// - Horas Extra (modal smooth con blur + switch Supervisor/Trabajador)
/// - Presupuesto, Requisiciones de fondos y Comprobaciones de gasto
/// - Retardos (Late) y Contingencias 60s
/// - Cambios de Obra / RH enviados por el Supervisor
class AdminAprobacionesScreen extends StatefulWidget {
  const AdminAprobacionesScreen({super.key});

  @override
  State<AdminAprobacionesScreen> createState() =>
      _AdminAprobacionesScreenState();
}

class _AdminAprobacionesScreenState extends State<AdminAprobacionesScreen> {
  int _tab = 0; // 0 = Pendientes, 1 = Historial
  String _category = 'ALL'; // ALL | HORAS_EXTRA | PRESUPUESTO | RETARDOS | CAMBIOS

  int _parseMin(String hhmm, int fallback) {
    final p = hhmm.split(':');
    if (p.length < 2) return fallback;
    final h = int.tryParse(p[0].trim());
    final m = int.tryParse(p[1].trim());
    return (h == null || m == null) ? fallback : h * 60 + m;
  }

  Future<void> _resolverCambio(
    SolicitudCambioModel item, {
    required bool aprobar,
  }) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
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
    final nota = notaCtrl.text.trim();
    notaCtrl.dispose();

    if (confirmed == true) {
      try {
        await provider.resolverSolicitudCambio(
          solicitud: item,
          aprobar: aprobar,
          notaAdmin: nota,
        );
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
            content: Text(
              aprobar
                  ? 'Cambio aprobado y aplicado.'
                  : 'Solicitud rechazada. Se mantuvo el estado anterior.',
            ),
          ),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsDanger,
            content: Text('No se pudo procesar: $e'),
          ),
        );
      }
    }
  }

  Future<void> _resolverGasto(
    AppProvider provider,
    GastoTicketModel gasto, {
    required bool aprobar,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.resolverGastoTicket(
        ticketId: gasto.id,
        estado: aprobar ? 'Aprobado' : 'Rechazado',
        notaAdmin:
            '${aprobar ? 'Aprobado' : 'Rechazado'} desde Aprobaciones',
      );
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
          content: Text(
            '${gasto.concepto}: ${aprobar ? 'aprobado' : 'rechazado'}.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('Error al resolver: $e'),
        ),
      );
    }
  }

  Future<void> _resolverRetardoOAuditoria(
    AppProvider provider,
    AsistenciaModel a, {
    required bool aprobar,
    required int minutosRetardo,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final evKey = a.requiereAuditoria ? 'audit_${a.id}' : 'retardo_${a.id}';
    final motivo = aprobar
        ? (a.requiereAuditoria
            ? 'Contingencia validada por Admin'
            : 'Retardo (+$minutosRetardo min) justificado por Admin')
        : (a.requiereAuditoria
            ? 'Contingencia rechazada por Admin'
            : 'Retardo (+$minutosRetardo min) registrado sin justificación');
    try {
      await provider.resolverAuditoriaExcepcion(
        asistencia: a,
        aprobar: aprobar,
        motivoAuditoria: motivo,
      );
      await provider.descartarEventualidad(evKey);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
          content: Text(
            '${a.empleadoNombre}: ${aprobar ? 'justificado / validado' : 'rechazado'}.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('Error al resolver: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obraMap = {for (final o in provider.obras) o.id: o};
    final fmt = DateFormat('dd MMM · HH:mm');
    final bool onlyPending = _tab == 0;

    // 1. Horas Extra
    final otItems = provider.solicitudesTiempoExtra.where((s) {
      final isPend = s.pendienteSupervisor || s.pendienteAdmin;
      return onlyPending ? isPend : !isPend;
    }).toList()
      ..sort((a, b) => b.horasExtra.compareTo(a.horasExtra));

    // 2. Presupuesto / Gastos
    final gastoItems = provider.gastosTickets.where((g) {
      final isPend = g.estado == 'Pendiente';
      return onlyPending ? isPend : !isPend;
    }).toList();

    // 3. Retardos (Late) y Contingencias 60s
    final retardoItems = <({AsistenciaModel a, int minLate})>[];
    for (final a in provider.asistencias) {
      final obra = obraMap[a.obraId] ?? provider.activeObra;
      int minLate = 0;
      if (a.esEntrada && !a.esTiempoExtra) {
        final sched = _parseMin(obra.horaEntrada, 8 * 60);
        final actual = a.timestamp.hour * 60 + a.timestamp.minute;
        if (actual > sched + obra.toleranciaDespuesMinutos) {
          minLate = actual - sched;
        }
      }
      final isLate = minLate > 0;
      if (!a.requiereAuditoria && !isLate) continue;

      final evKey = a.requiereAuditoria ? 'audit_${a.id}' : 'retardo_${a.id}';
      final nota = provider.notaForEventualidad(evKey);
      final resolved = a.estadoAuditoria == 'APROBADO' ||
          a.estadoAuditoria == 'RECHAZADO' ||
          (nota?.descartada ?? false);
      if (onlyPending ? !resolved : resolved) {
        retardoItems.add((a: a, minLate: minLate));
      }
    }

    // 4. Cambios Obra / RH
    final cambioItems = provider.solicitudesCambio
        .where((s) => onlyPending ? s.isPendiente : !s.isPendiente)
        .toList();

    // Pending badge totals
    final pendOt = provider.solicitudesTiempoExtra
        .where((s) => s.pendienteSupervisor || s.pendienteAdmin)
        .length;
    final pendGastos = provider.gastosPendientesCount;
    final pendCambios = provider.solicitudesPendientesCount;
    final pendRetardos = onlyPending ? retardoItems.length : provider.pendingAuditoriaCount;
    final totalPending = pendOt + pendGastos + pendCambios + pendRetardos;

    final showOt = _category == 'ALL' || _category == 'HORAS_EXTRA';
    final showGastos = _category == 'ALL' || _category == 'PRESUPUESTO';
    final showRetardos = _category == 'ALL' || _category == 'RETARDOS';
    final showCambios = _category == 'ALL' || _category == 'CAMBIOS';

    final visibleCount = (showOt ? otItems.length : 0) +
        (showGastos ? gastoItems.length : 0) +
        (showRetardos ? retardoItems.length : 0) +
        (showCambios ? cambioItems.length : 0);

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
          'Centro de Aprobaciones',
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SmoothSegmentedControl(
              selectedIndex: _tab,
              onChanged: (idx) => setState(() => _tab = idx),
              items: [
                SmoothSegmentItem(
                  label: 'Pendientes',
                  badgeCount: totalPending,
                ),
                const SmoothSegmentItem(label: 'Historial'),
              ],
            ),
          ),
          // Category filter pills
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _CatChip(
                  label: 'Todas',
                  count: otItems.length +
                      gastoItems.length +
                      retardoItems.length +
                      cambioItems.length,
                  selected: _category == 'ALL',
                  onTap: () => setState(() => _category = 'ALL'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Horas Extra',
                  count: otItems.length,
                  selected: _category == 'HORAS_EXTRA',
                  onTap: () => setState(() => _category = 'HORAS_EXTRA'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Presupuesto',
                  count: gastoItems.length,
                  selected: _category == 'PRESUPUESTO',
                  onTap: () => setState(() => _category = 'PRESUPUESTO'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Retardos',
                  count: retardoItems.length,
                  selected: _category == 'RETARDOS',
                  onTap: () => setState(() => _category = 'RETARDOS'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Obra / RH',
                  count: cambioItems.length,
                  selected: _category == 'CAMBIOS',
                  onTap: () => setState(() => _category = 'CAMBIOS'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: visibleCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        onlyPending
                            ? 'Todo al día: sin aprobaciones pendientes en esta categoría.'
                            : 'Sin elementos resueltos en esta categoría.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      // 1. HORAS EXTRA (Slim rows -> Smooth Blur Modal)
                      if (showOt && otItems.isNotEmpty) ...[
                        _SectionTitle(
                          icon: Icons.more_time_rounded,
                          color: AppTheme.bsWarning,
                          title: 'Horas Extra (${otItems.length})',
                        ),
                        const SizedBox(height: 8),
                        for (final sol in otItems.take(20))
                          TactileScale(
                            pressedScale: 0.985,
                            onTap: () => showOvertimeDetailModal(
                              context: context,
                              provider: provider,
                              solicitud: sol,
                              obraNombre:
                                  obraMap[sol.obraId]?.nombre ?? sol.obraId,
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 7),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderSubtle),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: sol.esAprobado
                                          ? AppTheme.bsSuccess
                                          : sol.esRechazado
                                              ? AppTheme.bsDanger
                                              : sol.pendienteAdmin
                                                  ? AppTheme.bsAccent
                                                  : AppTheme.bsWarning,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sol.empleadoNombre,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          obraMap[sol.obraId]?.nombre ??
                                              sol.obraId,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  BsBadge(
                                    text:
                                        '+${sol.horasExtra.toStringAsFixed(2)} h',
                                    variant: BsVariant.info,
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppTheme.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],

                      // 2. PRESUPUESTO / GASTOS / REQUISICIONES
                      if (showGastos && gastoItems.isNotEmpty) ...[
                        _SectionTitle(
                          icon: Icons.payments_outlined,
                          color: AppTheme.bsAccent,
                          title: 'Presupuesto y Gastos (${gastoItems.length})',
                        ),
                        const SizedBox(height: 8),
                        for (final g in gastoItems.take(20))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: BsCard(
                              bodyPadding: const EdgeInsets.all(13),
                              body: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      BsBadge(
                                        text: g.tipoGasto == 'PETICION_DINERO'
                                            ? 'Requisición'
                                            : 'Comprobación',
                                        variant:
                                            g.tipoGasto == 'PETICION_DINERO'
                                                ? BsVariant.warning
                                                : BsVariant.info,
                                      ),
                                      const Spacer(),
                                      Text(
                                        '\$${g.monto.toStringAsFixed(0)} MXN',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    g.concepto,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${g.empleadoNombre} · ${obraMap[g.obraId]?.nombre ?? g.obraId} · ${g.categoria}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  if (onlyPending) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppTheme.bsDanger,
                                              side: BorderSide(
                                                color: AppTheme.bsDangerBorder,
                                              ),
                                            ),
                                            onPressed: () => _resolverGasto(
                                              provider,
                                              g,
                                              aprobar: false,
                                            ),
                                            child: const Text('Rechazar'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton(
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.bsSuccess,
                                            ),
                                            onPressed: () => _resolverGasto(
                                              provider,
                                              g,
                                              aprobar: true,
                                            ),
                                            child: const Text('Aprobar'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],

                      // 3. RETARDOS (LATE) Y CONTINGENCIAS 60S
                      if (showRetardos && retardoItems.isNotEmpty) ...[
                        _SectionTitle(
                          icon: Icons.warning_amber_rounded,
                          color: AppTheme.bsDanger,
                          title:
                              'Retardos y Auditorías (${retardoItems.length})',
                        ),
                        const SizedBox(height: 8),
                        for (final item in retardoItems.take(20))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: BsCard(
                              bodyPadding: const EdgeInsets.all(13),
                              body: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      BsBadge(
                                        text: item.a.requiereAuditoria
                                            ? 'Contingencia 60s'
                                            : 'Retardo +${item.minLate} min',
                                        variant: item.a.requiereAuditoria
                                            ? BsVariant.danger
                                            : BsVariant.warning,
                                      ),
                                      const Spacer(),
                                      Text(
                                        fmt.format(item.a.timestamp),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.a.empleadoNombre,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    obraMap[item.a.obraId]?.nombre ??
                                        item.a.obraId,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  if (onlyPending) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppTheme.bsDanger,
                                              side: BorderSide(
                                                color: AppTheme.bsDangerBorder,
                                              ),
                                            ),
                                            onPressed: () =>
                                                _resolverRetardoOAuditoria(
                                              provider,
                                              item.a,
                                              aprobar: false,
                                              minutosRetardo: item.minLate,
                                            ),
                                            child: Text(
                                              item.a.requiereAuditoria
                                                  ? 'Rechazar'
                                                  : 'Sin justificar',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton(
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.bsSuccess,
                                            ),
                                            onPressed: () =>
                                                _resolverRetardoOAuditoria(
                                              provider,
                                              item.a,
                                              aprobar: true,
                                              minutosRetardo: item.minLate,
                                            ),
                                            child: Text(
                                              item.a.requiereAuditoria
                                                  ? 'Validar'
                                                  : 'Justificar',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],

                      // 4. CAMBIOS DE OBRA / RH
                      if (showCambios && cambioItems.isNotEmpty) ...[
                        _SectionTitle(
                          icon: Icons.approval_outlined,
                          color: AppTheme.bsAccent,
                          title: 'Cambios Obra y RH (${cambioItems.length})',
                        ),
                        const SizedBox(height: 8),
                        for (final item in cambioItems)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _buildCambioCard(item, fmt, onlyPending),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCambioCard(
    SolicitudCambioModel item,
    DateFormat fmt,
    bool showActions,
  ) {
    final fotoB64 = item.datosPropuestos['fotoBase64']?.toString();
    return BsCard(
      bodyPadding: const EdgeInsets.all(14),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BsBadge(text: item.tipoLabel, variant: BsVariant.info),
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
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.solicitadoPor} · ${fmt.format(item.fechaSolicitud)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showActions) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.bsDanger,
                      side: BorderSide(color: AppTheme.bsDangerBorder),
                    ),
                    onPressed: () => _resolverCambio(item, aprobar: false),
                    child: const Text('Rechazar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.bsSuccess,
                    ),
                    onPressed: () => _resolverCambio(item, aprobar: true),
                    child: const Text('Aprobar'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;

  const _SectionTitle({
    required this.icon,
    required this.color,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CatChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _CatChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.bsAccent : AppTheme.cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.bsAccent : AppTheme.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? AppTheme.bsAccentInk : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
