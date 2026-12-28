import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/obra_model.dart';
import '../models/solicitud_tiempo_extra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';

/// Módulo Móvil de Nóminas y Tiempo Extra para el Administrador:
/// - Resumen de gasto por obra y por colaborador (semana / quincena / mes)
/// - Revisión y aprobación de tiempo extra (explícito o salida tardía detectada)
class AdminNominasScreen extends StatefulWidget {
  const AdminNominasScreen({super.key});

  @override
  State<AdminNominasScreen> createState() => _AdminNominasScreenState();
}

class _AdminNominasScreenState extends State<AdminNominasScreen> {
  int _daysBack = 7; // 7 = semana, 14 = quincena, 30 = mes
  String _obraFilter = 'ALL';

  Future<void> _resolveOvertime(
    BuildContext context,
    SolicitudTiempoExtraModel sol,
    bool aprobar,
  ) async {
    final provider = context.read<AppProvider>();
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          aprobar ? 'Aprobar tiempo extra' : 'Rechazar tiempo extra',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${sol.empleadoNombre} · +${sol.horasExtra.toStringAsFixed(2)} h (${sol.fechaClave})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if ((sol.comentarioSupervisor ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Supervisor: ${sol.comentarioSupervisor}',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Comentario (opcional)',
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
            child: Text(aprobar ? 'Aprobar' : 'Rechazar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await provider.resolverTiempoExtraAdmin(
        solicitudId: sol.id,
        aprobar: aprobar,
        comentarioAdmin: ctrl.text.trim().isEmpty ? null : ctrl.text.trim(),
      );
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obras = provider.obras;
    final obraMap = {for (final o in obras) o.id: o};
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: _daysBack - 1));
    final cutoffKey = DateFormat('yyyy-MM-dd').format(cutoff);

    final filteredEmps = provider.empleados.where((e) {
      return e.activo && (_obraFilter == 'ALL' || e.obraId == _obraFilter);
    }).toList();

    final periodAsist = provider.asistencias.where((a) {
      if (a.timestamp.isBefore(cutoff)) return false;
      if (_obraFilter != 'ALL' && a.obraId != _obraFilter) return false;
      return true;
    }).toList();

    final pendingOt = provider.solicitudesTiempoExtra.where((s) {
      if (_obraFilter != 'ALL' && s.obraId != _obraFilter) return false;
      return s.pendienteSupervisor || s.pendienteAdmin;
    }).toList();

    // Compute per-worker payroll summary
    final rows = <({
      String nombre,
      String puesto,
      String obraNombre,
      int dias,
      double horasExtraAprob,
      double pagoBase,
      double pagoExtra,
      double total,
    })>[];

    final Map<String, double> costoPorObra = {};

    for (final emp in filteredEmps) {
      final empDays = <String>{};
      for (final a in periodAsist) {
        if (a.empleadoId == emp.id && !a.esTiempoExtra && a.esEntrada) {
          empDays.add(DateFormat('yyyy-MM-dd').format(a.timestamp));
        }
      }
      double otApproved = 0;
      for (final s in provider.solicitudesTiempoExtra) {
        if (s.empleadoId == emp.id &&
            s.esAprobado &&
            s.fechaClave.compareTo(cutoffKey) >= 0) {
          otApproved += s.horasExtra;
        }
      }
      final double diario = emp.salarioDiario != null && emp.salarioDiario! > 0
          ? emp.salarioDiario!
          : (emp.pagoSemanalEfectivo > 0
              ? emp.pagoSemanalEfectivo / emp.diasLaborablesSemana
              : 480.0);
      final double pagoBase = empDays.length * diario;
      final double pagoExtra = otApproved * (diario / 8.0) * 2.0;
      final double total = pagoBase + pagoExtra;
      final ObraModel? ob = obraMap[emp.obraId];
      final obraName = ob?.nombre ?? emp.obraId;
      costoPorObra[obraName] = (costoPorObra[obraName] ?? 0) + total;

      rows.add((
        nombre: emp.nombre,
        puesto: emp.puesto,
        obraNombre: obraName,
        dias: empDays.length,
        horasExtraAprob: otApproved,
        pagoBase: pagoBase,
        pagoExtra: pagoExtra,
        total: total,
      ));
    }

    rows.sort((a, b) => b.total.compareTo(a.total));
    final double totalNomina = rows.fold(0.0, (a, r) => a + r.total);
    final double totalExtra = rows.fold(0.0, (a, r) => a + r.pagoExtra);
    final double maxObraCost = costoPorObra.values.isEmpty
        ? 1.0
        : costoPorObra.values.reduce((a, b) => a > b ? a : b).clamp(1.0, 1e9);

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
          'Nóminas y Tiempo Extra',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Period + Obra filter
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('Semana')),
              ButtonSegment(value: 14, label: Text('Quincena')),
              ButtonSegment(value: 30, label: Text('Mes')),
            ],
            selected: {_daysBack},
            onSelectionChanged: (s) => setState(() => _daysBack = s.first),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _obraFilter,
            decoration: const InputDecoration(labelText: 'Filtrar por obra'),
            items: [
              const DropdownMenuItem(value: 'ALL', child: Text('Todas las obras')),
              ...obras.map(
                (o) => DropdownMenuItem(value: o.id, child: Text(o.nombre)),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _obraFilter = v);
            },
          ),
          const SizedBox(height: 14),

          // Summary KPI Card
          BsCard(
            bodyPadding: const EdgeInsets.all(14),
            body: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nómina estimada',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '\$${totalNomina.toStringAsFixed(0)} MXN',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    BsBadge(
                      text: 'Extra \$${totalExtra.toStringAsFixed(0)}',
                      variant: BsVariant.success,
                    ),
                    const SizedBox(height: 4),
                    if (pendingOt.isNotEmpty)
                      BsBadge(
                        text: '${pendingOt.length} por aprobar',
                        variant: BsVariant.warning,
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Visual bar comparison: Gasto por obra
          if (costoPorObra.isNotEmpty) ...[
            const SizedBox(height: 14),
            BsCard(
              bodyPadding: const EdgeInsets.all(14),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gasto en nómina por obra',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final entry in costoPorObra.entries) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '\$${entry.value.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: (entry.value / maxObraCost).clamp(0.0, 1.0),
                        backgroundColor: AppTheme.wellBg,
                        valueColor: AlwaysStoppedAnimation<Color>(AppTheme.bsAccent),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],

          // Overtime approval queue
          if (pendingOt.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Tiempo extra por aprobar (${pendingOt.length})',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (final sol in pendingOt) ...[
              BsCard(
                bodyPadding: const EdgeInsets.all(12),
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sol.empleadoNombre,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        BsBadge(
                          text: '+${sol.horasExtra.toStringAsFixed(2)} h',
                          variant: BsVariant.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${obraMap[sol.obraId]?.nombre ?? sol.obraId} · ${sol.fechaClave} · ${sol.origen == 'EXPLICITO' ? 'Check-In/Out Extra' : 'Salida tardía detectada'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if ((sol.comentarioSupervisor ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Supervisor: ${sol.comentarioSupervisor}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _resolveOvertime(context, sol, false),
                            child: const Text('Rechazar'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => _resolveOvertime(context, sol, true),
                            child: const Text('Aprobar'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],

          const SizedBox(height: 14),
          Text(
            'Detalle por trabajador (${rows.length})',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final r in rows) ...[
            BsCard(
              bodyPadding: const EdgeInsets.all(12),
              body: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.nombre,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '${r.puesto} · ${r.obraNombre}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [
                            BsBadge(
                              text: '${r.dias} día(s)',
                              variant: BsVariant.secondary,
                            ),
                            if (r.horasExtraAprob > 0)
                              BsBadge(
                                text: '+${r.horasExtraAprob.toStringAsFixed(1)} h extra',
                                variant: BsVariant.success,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '\$${r.total.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
