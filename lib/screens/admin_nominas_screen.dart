import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/overtime_detail_modal.dart';

/// Módulo Móvil de Nóminas y Tiempo Extra:
/// - Panel ligero de Tiempo Extra filtrado por Obra y tiempo extra mínimo
/// - Al tocar un nombre, abre ventana emergente con blur, horarios, comentarios y switch Supervisor/Trabajador
/// - Resumen de gasto por obra y por colaborador (semana / quincena / mes)
class AdminNominasScreen extends StatefulWidget {
  const AdminNominasScreen({super.key});

  @override
  State<AdminNominasScreen> createState() => _AdminNominasScreenState();
}

class _AdminNominasScreenState extends State<AdminNominasScreen> {
  int _daysBack = 7; // 7 = semana, 14 = quincena, 30 = mes
  String _obraFilter = 'ALL';
  double _minHoursFilter = 0;
  bool _onlyPendingOt = true;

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

    final visibleOt = provider.solicitudesTiempoExtra.where((s) {
      if (_obraFilter != 'ALL' && s.obraId != _obraFilter) return false;
      if (s.horasExtra < _minHoursFilter) return false;
      if (_onlyPendingOt && !(s.pendienteSupervisor || s.pendienteAdmin)) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.horasExtra.compareTo(a.horasExtra));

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
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  initialValue: _obraFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Obra',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'ALL',
                      child: Text('Todas las obras'),
                    ),
                    ...obras.map(
                      (o) => DropdownMenuItem(
                        value: o.id,
                        child: Text(o.nombre, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _obraFilter = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<double>(
                  initialValue: _minHoursFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tiempo extra',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Todo')),
                    DropdownMenuItem(value: 1, child: Text('≥ 1 h')),
                    DropdownMenuItem(value: 2, child: Text('≥ 2 h')),
                    DropdownMenuItem(value: 3, child: Text('≥ 3 h')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _minHoursFilter = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Ultra-light Overtime section (only Name + Obra + Total Extra Hours -> Blur Modal)
          BsCard(
            header: Row(
              children: [
                Icon(Icons.more_time_rounded,
                    size: 18, color: AppTheme.bsWarning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tiempo Extra (${visibleOt.length})',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      setState(() => _onlyPendingOt = !_onlyPendingOt),
                  child: Text(
                    _onlyPendingOt ? 'Ver todas' : 'Solo pendientes',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            body: visibleOt.isEmpty
                ? Text(
                    'Sin registros de tiempo extra para este filtro.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  )
                : Column(
                    children: [
                      for (final sol in visibleOt.take(25)) ...[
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
                              color: AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(11),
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
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        obraMap[sol.obraId]?.nombre ??
                                            sol.obraId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                BsBadge(
                                  text: '+${sol.horasExtra.toStringAsFixed(2)} h',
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
                      ],
                    ],
                  ),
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
                BsBadge(
                  text: 'Extra \$${totalExtra.toStringAsFixed(0)}',
                  variant: BsVariant.success,
                ),
              ],
            ),
          ),

          // Cost by Obra bar breakdown
          if (costoPorObra.isNotEmpty) ...[
            const SizedBox(height: 14),
            BsCard(
              header: Text(
                'Gasto de Nómina por Obra',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              body: Column(
                children: [
                  for (final entry in costoPorObra.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  entry.key,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '\$${entry.value.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.bsAccent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (entry.value / maxObraCost).clamp(0.05, 1.0),
                              minHeight: 7,
                              backgroundColor: AppTheme.wellBg,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(AppTheme.bsAccent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // Per-Worker Payroll list
          const SizedBox(height: 14),
          BsCard(
            header: Text(
              'Nómina por Trabajador (${rows.length})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            bodyPadding: EdgeInsets.zero,
            body: Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    title: Text(
                      rows[i].nombre,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${rows[i].obraNombre} · ${rows[i].dias} día(s)'
                      '${rows[i].horasExtraAprob > 0 ? ' · +${rows[i].horasExtraAprob.toStringAsFixed(1)}h extra' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    trailing: Text(
                      '\$${rows[i].total.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
