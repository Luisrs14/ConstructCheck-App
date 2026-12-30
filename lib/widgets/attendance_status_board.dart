import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';

enum CheckStatusColor {
  onTime, // Green: done on time
  lateOrEarly, // Orange: late check-in or out-of-window check-out
  missing, // Red: not done
}

class CheckSlotSummary {
  final AsistenciaModel? record;
  final CheckStatusColor status;
  final String label;

  const CheckSlotSummary({
    required this.record,
    required this.status,
    required this.label,
  });
}

class WorkerDayAttendance {
  final EmpleadoModel empleado;
  final ObraModel? obra;
  final CheckSlotSummary checkIn;
  final CheckSlotSummary checkOut;
  final List<AsistenciaModel> allRecordsToday;

  const WorkerDayAttendance({
    required this.empleado,
    required this.obra,
    required this.checkIn,
    required this.checkOut,
    required this.allRecordsToday,
  });

  bool get hasPendingAuditoria =>
      allRecordsToday.any((r) => r.pendienteAuditoria);
}

/// Evaluates a worker's Check-In and Check-Out status for a single date against
/// the site schedule (`horaEntrada` / `horaSalida`) with clear traffic-light states:
/// - Green (`onTime`): within schedule
/// - Orange (`lateOrEarly`): late arrival (> 10 min) or out-of-window checkout
/// - Red (`missing`): no record registered
List<WorkerDayAttendance> buildWorkerDayAttendances({
  required List<EmpleadoModel> empleados,
  required List<AsistenciaModel> asistencias,
  required DateTime date,
  required ObraModel? Function(String obraId) resolveObra,
  required ObraModel fallbackObra,
}) {
  final timeFmt = DateFormat('HH:mm');

  int parseMinutes(String hhmm, int defaultMin) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return defaultMin;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null) return defaultMin;
    return h * 60 + m;
  }

  final dayRecords = asistencias.where((a) {
    return a.timestamp.year == date.year &&
        a.timestamp.month == date.month &&
        a.timestamp.day == date.day;
  }).toList();

  final Map<String, List<AsistenciaModel>> byEmployee = {};
  for (final record in dayRecords) {
    byEmployee.putIfAbsent(record.empleadoId, () => []).add(record);
  }

  final rows = <WorkerDayAttendance>[];
  for (final emp in empleados) {
    final obra = resolveObra(emp.obraId) ?? fallbackObra;
    final records = List<AsistenciaModel>.from(byEmployee[emp.id] ?? const []);
    records.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    AsistenciaModel? firstIn;
    AsistenciaModel? lastOut;
    for (final r in records) {
      if (r.esEntrada && firstIn == null) firstIn = r;
      if (!r.esEntrada) lastOut = r;
    }

    final int entrySchedMin = parseMinutes(obra.horaEntrada, 8 * 60);
    final int exitSchedMin = parseMinutes(obra.horaSalida, 17 * 60);

    // Check-In status using per-Obra configurable tolerance window
    final CheckSlotSummary checkIn;
    if (firstIn == null) {
      checkIn = const CheckSlotSummary(
        record: null,
        status: CheckStatusColor.missing,
        label: 'Sin entrada',
      );
    } else {
      final actualMin = firstIn.timestamp.hour * 60 + firstIn.timestamp.minute;
      final bool isLate =
          actualMin > entrySchedMin + obra.toleranciaDespuesMinutos;
      final bool isTooEarly =
          actualMin < entrySchedMin - obra.toleranciaAntesMinutos;
      final bool outOfWindow = isLate || isTooEarly;
      checkIn = CheckSlotSummary(
        record: firstIn,
        status:
            outOfWindow ? CheckStatusColor.lateOrEarly : CheckStatusColor.onTime,
        label: isLate
            ? '${timeFmt.format(firstIn.timestamp)} · Tarde'
            : isTooEarly
                ? '${timeFmt.format(firstIn.timestamp)} · Antes'
                : '${timeFmt.format(firstIn.timestamp)} · A tiempo',
      );
    }

    // Check-Out status
    final CheckSlotSummary checkOut;
    if (lastOut == null) {
      checkOut = const CheckSlotSummary(
        record: null,
        status: CheckStatusColor.missing,
        label: 'Sin salida',
      );
    } else {
      final actualMin = lastOut.timestamp.hour * 60 + lastOut.timestamp.minute;
      final bool earlyExit = actualMin < exitSchedMin - 15;
      final bool lateExit = actualMin > exitSchedMin + 30;
      final bool outOfWindow = earlyExit || lateExit;
      checkOut = CheckSlotSummary(
        record: lastOut,
        status: outOfWindow
            ? CheckStatusColor.lateOrEarly
            : CheckStatusColor.onTime,
        label: earlyExit
            ? '${timeFmt.format(lastOut.timestamp)} · Antes'
            : lateExit
                ? '${timeFmt.format(lastOut.timestamp)} · Tarde'
                : '${timeFmt.format(lastOut.timestamp)} · A tiempo',
      );
    }

    rows.add(
      WorkerDayAttendance(
        empleado: emp,
        obra: obra,
        checkIn: checkIn,
        checkOut: checkOut,
        allRecordsToday: records,
      ),
    );
  }

  return rows;
}

/// Visual, easy-to-scan attendance board grouped by worker name with color-coded
/// Check-In and Check-Out status chips:
/// - Green: on time
/// - Orange: late / out of schedule
/// - Red: not done
/// Shared by both Supervisor (read-only) and Admin (with optional record inspection).
class AttendanceStatusBoard extends StatelessWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;
  final List<WorkerDayAttendance> rows;
  final bool showObraName;
  final bool isAdmin;
  final bool shrinkWrap;
  final ValueChanged<AsistenciaModel>? onEditRecord;
  final ValueChanged<AsistenciaModel>? onDeleteRecord;
  final void Function(AsistenciaModel record, bool approve)? onResolveAuditoria;

  const AttendanceStatusBoard({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    required this.rows,
    this.showObraName = false,
    this.isAdmin = false,
    this.shrinkWrap = false,
    this.onEditRecord,
    this.onDeleteRecord,
    this.onResolveAuditoria,
  });

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) onDateChanged(picked);
  }

  void _openRecordDetailSheet(
    BuildContext context,
    WorkerDayAttendance row,
  ) {
    if (row.allRecordsToday.isEmpty) return;
    final timeFmt = DateFormat('HH:mm');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.empleado.nombre,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final rec in row.allRecordsToday) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            BsBadge(
                              text:
                                  '${rec.tipo} · ${timeFmt.format(rec.timestamp)}',
                              variant: rec.esEntrada
                                  ? BsVariant.success
                                  : BsVariant.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${rec.distanciaMetros.toStringAsFixed(0)} m de obra',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                            if (isAdmin && onEditRecord != null)
                              IconButton(
                                tooltip: 'Editar',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.textPrimary,
                                ),
                                onPressed: () {
                                  Navigator.of(sheetCtx).pop();
                                  onEditRecord!(rec);
                                },
                              ),
                            if (isAdmin && onDeleteRecord != null)
                              IconButton(
                                tooltip: 'Eliminar',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppTheme.bsDanger,
                                ),
                                onPressed: () {
                                  Navigator.of(sheetCtx).pop();
                                  onDeleteRecord!(rec);
                                },
                              ),
                          ],
                        ),
                        if (rec.requiereAuditoria) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (rec.fotoEvidenciaBase64 != null &&
                                  rec.fotoEvidenciaBase64!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      base64Decode(rec.fotoEvidenciaBase64!),
                                      width: 46,
                                      height: 46,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  'Contingencia 60s · ${rec.estadoAuditoria ?? 'PENDIENTE'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: rec.pendienteAuditoria
                                        ? AppTheme.bsDanger
                                        : AppTheme.bsSuccess,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isAdmin &&
                              rec.pendienteAuditoria &&
                              onResolveAuditoria != null) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      Navigator.of(sheetCtx).pop();
                                      onResolveAuditoria!(rec, false);
                                    },
                                    child: const Text('Rechazar'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () {
                                      Navigator.of(sheetCtx).pop();
                                      onResolveAuditoria!(rec, true);
                                    },
                                    child: const Text('Aprobar'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        if (rec.fueEditado) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Editado por ${rec.editadoPor}: "${rec.motivoAuditoria}"',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.bsWarningText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = _isSameDay(selectedDate, now);
    final dateLabel = isToday
        ? 'Hoy · ${DateFormat('dd MMM').format(selectedDate)}'
        : DateFormat('EEE dd MMM yyyy').format(selectedDate);

    int onTimeCount = 0;
    int lateCount = 0;
    int missingCount = 0;
    for (final row in rows) {
      switch (row.checkIn.status) {
        case CheckStatusColor.onTime:
          onTimeCount++;
        case CheckStatusColor.lateOrEarly:
          lateCount++;
        case CheckStatusColor.missing:
          missingCount++;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useShrinkWrap = shrinkWrap || !constraints.hasBoundedHeight;

        final Widget listSection = rows.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No hay trabajadores para mostrar.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: useShrinkWrap,
                physics: useShrinkWrap
                    ? const NeverScrollableScrollPhysics()
                    : null,
                padding: EdgeInsets.fromLTRB(
                  16,
                  2,
                  16,
                  useShrinkWrap ? 8 : 24,
                ),
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final row = rows[index];
                  return _WorkerAttendanceCard(
                    row: row,
                    showObraName: showObraName,
                    isAdmin: isAdmin,
                    onTap: row.allRecordsToday.isNotEmpty
                        ? () => _openRecordDetailSheet(context, row)
                        : null,
                  );
                },
              );

        return Column(
          mainAxisSize: useShrinkWrap ? MainAxisSize.min : MainAxisSize.max,
          children: [
            // Date stepper
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Día anterior',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onDateChanged(
                        selectedDate.subtract(const Duration(days: 1)),
                      ),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _pickDate(context),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 15,
                              color: AppTheme.bsAccent,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              dateLabel,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Día siguiente',
                      visualDensity: VisualDensity.compact,
                      onPressed: isToday
                          ? null
                          : () => onDateChanged(
                                selectedDate.add(const Duration(days: 1)),
                              ),
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: isToday
                            ? AppTheme.textSecondary.withValues(alpha: 0.35)
                            : AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Traffic-light summary bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  _LegendCountChip(
                    color: AppTheme.bsSuccess,
                    bg: AppTheme.bsSuccessSoft,
                    label: 'A tiempo',
                    count: onTimeCount,
                  ),
                  const SizedBox(width: 8),
                  _LegendCountChip(
                    color: AppTheme.bsWarning,
                    bg: AppTheme.bsWarningSoft,
                    label: 'Tarde',
                    count: lateCount,
                  ),
                  const SizedBox(width: 8),
                  _LegendCountChip(
                    color: AppTheme.bsDanger,
                    bg: AppTheme.bsDangerSoft,
                    label: 'Sin registro',
                    count: missingCount,
                  ),
                ],
              ),
            ),

            // Worker list grouped by name
            if (useShrinkWrap) listSection else Expanded(child: listSection),
          ],
        );
      },
    );
  }
}

class _LegendCountChip extends StatelessWidget {
  final Color color;
  final Color bg;
  final String label;
  final int count;

  const _LegendCountChip({
    required this.color,
    required this.bg,
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$count $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerAttendanceCard extends StatelessWidget {
  final WorkerDayAttendance row;
  final bool showObraName;
  final bool isAdmin;
  final VoidCallback? onTap;

  const _WorkerAttendanceCard({
    required this.row,
    required this.showObraName,
    required this.isAdmin,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final emp = row.empleado;
    Widget avatar;
    if (emp.fotoBase64 != null && emp.fotoBase64!.isNotEmpty) {
      try {
        avatar = CircleAvatar(
          radius: 19,
          backgroundImage: MemoryImage(base64Decode(emp.fotoBase64!)),
        );
      } catch (_) {
        avatar = _initials(emp.iniciales);
      }
    } else {
      avatar = _initials(emp.iniciales);
    }

    final cardContent = Padding(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      emp.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      showObraName
                          ? '${emp.puesto} · ${row.obra?.nombre ?? emp.obraId}'
                          : '${emp.puesto} · ${emp.cuadrilla}',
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
              if (row.hasPendingAuditoria)
                const BsBadge(text: 'Auditar', variant: BsVariant.danger)
              else if (isAdmin && row.allRecordsToday.isNotEmpty)
                Icon(
                  Icons.tune_rounded,
                  size: 17,
                  color: AppTheme.textSecondary,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatusPill(
                  title: 'Check-In',
                  slot: row.checkIn,
                  icon: Icons.login_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusPill(
                  title: 'Check-Out',
                  slot: row.checkOut,
                  icon: Icons.logout_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return BsCard(
      bodyPadding: EdgeInsets.zero,
      body: onTap != null
          ? TactileScale(
              pressedScale: 0.985,
              onTap: onTap,
              child: cardContent,
            )
          : cardContent,
    );
  }

  Widget _initials(String text) {
    return CircleAvatar(
      radius: 19,
      backgroundColor: AppTheme.wellBg,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String title;
  final CheckSlotSummary slot;
  final IconData icon;

  const _StatusPill({
    required this.title,
    required this.slot,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg;
    final Color bg;
    final Color border;

    switch (slot.status) {
      case CheckStatusColor.onTime:
        fg = AppTheme.bsSuccess;
        bg = AppTheme.bsSuccessSoft;
        border = AppTheme.bsSuccessBorder;
      case CheckStatusColor.lateOrEarly:
        fg = AppTheme.bsWarning;
        bg = AppTheme.bsWarningSoft;
        border = AppTheme.bsWarningBorder;
      case CheckStatusColor.missing:
        fg = AppTheme.bsDanger;
        bg = AppTheme.bsDangerSoft;
        border = AppTheme.bsDangerBorder;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: fg.withValues(alpha: 0.85),
                  ),
                ),
                Text(
                  slot.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
