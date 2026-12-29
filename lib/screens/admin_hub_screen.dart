import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/overtime_detail_modal.dart';

/// Clean Index Hub for Administrator linking all interconnected modules.
/// Secondary controls (theme, GPS, sync, test toggle) live in [AppSidePanel].
class AdminHubScreen extends StatelessWidget {
  const AdminHubScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (context.mounted) context.go('/');
  }

  void _openNotificationsSheet(BuildContext context) {
    String mode = 'day'; // 'day' | 'week'
    int tab = 0; // 0 = Eventualidades, 1 = Configurar
    final Map<String, TextEditingController> commentCtrls = {};
    final Set<String> savingIds = {};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final provider = ctx.watch<AppProvider>();
          final cfg = provider.configNotificaciones;
          final now = DateTime.now();
          final todayKey = DateFormat('yyyy-MM-dd').format(now);

          // Group check-in/out eventualities by Day or Week
          final Map<
              String,
              ({
                String label,
                List<({
                  String id,
                  String obraId,
                  String empleadoId,
                  String empleadoNombre,
                  String fecha,
                  String resumen,
                })> items
              })> groups = {};
          final Map<
              String,
              ({
                bool hasIn,
                bool hasOut,
                DateTime? inTime,
                String nombre,
                String empleadoId,
                String obraId,
              })> workerDay = {};

          int parseMin(String hhmm, int fallback) {
            final p = hhmm.split(':');
            if (p.length < 2) return fallback;
            final h = int.tryParse(p[0].trim());
            final m = int.tryParse(p[1].trim());
            return (h == null || m == null) ? fallback : h * 60 + m;
          }

          ({String key, String label}) bucketFor(DateTime dt) {
            if (mode == 'week') {
              final diff = dt.weekday - 1;
              final mon = DateTime(dt.year, dt.month, dt.day - diff);
              final sun = mon.add(const Duration(days: 6));
              final fmt = DateFormat('dd/MM');
              return (
                key: DateFormat('yyyy-MM-dd').format(mon),
                label: 'Semana ${fmt.format(mon)} – ${fmt.format(sun)}',
              );
            }
            final k = DateFormat('yyyy-MM-dd').format(dt);
            const diasEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
            final diaLabel = diasEs[(dt.weekday - 1).clamp(0, 6)];
            return (
              key: k,
              label: k == todayKey
                  ? 'Hoy · ${DateFormat('dd/MM').format(dt)}'
                  : '$diaLabel ${DateFormat('dd/MM').format(dt)}',
            );
          }

          void addEvent({
            required String id,
            required DateTime dt,
            required String obraId,
            required String empleadoId,
            required String empleadoNombre,
            required String resumen,
          }) {
            final nota = provider.notaForEventualidad(id);
            if (nota?.descartada == true) return;
            final b = bucketFor(dt);
            final cur = groups.putIfAbsent(
              b.key,
              () => (label: b.label, items: []),
            );
            cur.items.add((
              id: id,
              obraId: obraId,
              empleadoId: empleadoId,
              empleadoNombre: empleadoNombre,
              fecha: DateFormat('yyyy-MM-dd').format(dt),
              resumen: resumen,
            ));
          }

          // Include unread Admin operational alerts (combustible / kilometraje / activos)
          for (final al in provider.alertasAdmin) {
            if (al.leida) continue;
            addEvent(
              id: 'alerta_${al.id}',
              dt: al.fecha,
              obraId: al.obraId ?? provider.activeObra.id,
              empleadoId: al.empleadoId ?? '',
              empleadoNombre: al.empleadoNombre ?? al.activoNombre ?? 'Operación',
              resumen: '${al.titulo} · ${al.mensaje}',
            );
          }

          // Include pending Supervisor change requests (geocerca / horarios / RH)
          for (final sol in provider.solicitudesPendientes) {
            addEvent(
              id: 'cambio_${sol.id}',
              dt: sol.fechaSolicitud,
              obraId: sol.obraId,
              empleadoId: sol.targetId,
              empleadoNombre: sol.solicitadoPor,
              resumen: 'Solicitud (${sol.tipoLabel}): ${sol.resumen}',
            );
          }

          // Include pending Overtime requests
          for (final ot in provider.solicitudesTiempoExtra) {
            if (!ot.pendienteSupervisor && !ot.pendienteAdmin) continue;
            addEvent(
              id: 'extra_${ot.id}',
              dt: ot.creadoEn,
              obraId: ot.obraId,
              empleadoId: ot.empleadoId,
              empleadoNombre: ot.empleadoNombre,
              resumen:
                  '${ot.empleadoNombre} · Tiempo extra +${ot.horasExtra.toStringAsFixed(2)} h (${ot.horaSalidaReal ?? ot.fechaClave})',
            );
          }

          for (final a in provider.asistencias) {
            final dKey = DateFormat('yyyy-MM-dd').format(a.timestamp);
            final wdKey = '${a.empleadoId}_$dKey';
            final prev = workerDay[wdKey] ??
                (
                  hasIn: false,
                  hasOut: false,
                  inTime: null,
                  nombre: a.empleadoNombre,
                  empleadoId: a.empleadoId,
                  obraId: a.obraId,
                );
            if (a.esEntrada) {
              workerDay[wdKey] = (
                hasIn: true,
                hasOut: prev.hasOut,
                inTime: prev.inTime ?? a.timestamp,
                nombre: a.empleadoNombre,
                empleadoId: a.empleadoId,
                obraId: a.obraId,
              );
              if (!a.esTiempoExtra) {
                final obra =
                    provider.getObraById(a.obraId) ?? provider.activeObra;
                final sched = parseMin(obra.horaEntrada, 8 * 60);
                final actual = a.timestamp.hour * 60 + a.timestamp.minute;
                if (actual > sched + obra.toleranciaDespuesMinutos) {
                  addEvent(
                    id: 'retardo_${a.id}',
                    dt: a.timestamp,
                    obraId: a.obraId,
                    empleadoId: a.empleadoId,
                    empleadoNombre: a.empleadoNombre,
                    resumen:
                        '${a.empleadoNombre} · Retardo +${actual - sched} min (${DateFormat('HH:mm').format(a.timestamp)})',
                  );
                } else if (actual < sched - obra.toleranciaAntesMinutos) {
                  addEvent(
                    id: 'anticipada_${a.id}',
                    dt: a.timestamp,
                    obraId: a.obraId,
                    empleadoId: a.empleadoId,
                    empleadoNombre: a.empleadoNombre,
                    resumen:
                        '${a.empleadoNombre} · Entrada anticipada -${sched - actual} min (${DateFormat('HH:mm').format(a.timestamp)})',
                  );
                }
              }
            } else {
              workerDay[wdKey] = (
                hasIn: prev.hasIn,
                hasOut: true,
                inTime: prev.inTime,
                nombre: a.empleadoNombre,
                empleadoId: a.empleadoId,
                obraId: a.obraId,
              );
            }
            if (a.requiereAuditoria) {
              addEvent(
                id: 'audit_${a.id}',
                dt: a.timestamp,
                obraId: a.obraId,
                empleadoId: a.empleadoId,
                empleadoNombre: a.empleadoNombre,
                resumen:
                    '${a.empleadoNombre} · Contingencia 60s (${a.estadoAuditoria ?? 'Pendiente'})',
              );
            }
          }

          for (final entry in workerDay.entries) {
            final v = entry.value;
            if (!v.hasIn || v.hasOut || v.inTime == null) continue;
            final dKey = DateFormat('yyyy-MM-dd').format(v.inTime!);
            if (dKey.compareTo(todayKey) < 0 ||
                (dKey == todayKey && now.hour >= 19)) {
              addEvent(
                id: 'sin_salida_${entry.key}',
                dt: v.inTime!,
                obraId: v.obraId,
                empleadoId: v.empleadoId,
                empleadoNombre: v.nombre,
                resumen: '${v.nombre} · Sin registro de salida',
              );
            }
          }

          final sortedKeys = groups.keys.toList()
            ..sort((a, b) => b.compareTo(a));

          return DraggableScrollableSheet(
            initialChildSize: 0.80,
            minChildSize: 0.5,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: ListView(
                controller: scrollCtrl,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Eventualidades y Notificaciones',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Eventualidades')),
                      ButtonSegment(value: 1, label: Text('Configurar alertas')),
                    ],
                    selected: {tab},
                    onSelectionChanged: (s) => setModalState(() => tab = s.first),
                  ),
                  const SizedBox(height: 12),
                  if (tab == 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Agrupación',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'day', label: Text('Por Día')),
                            ButtonSegment(
                                value: 'week', label: Text('Por Semana')),
                          ],
                          selected: {mode},
                          onSelectionChanged: (s) =>
                              setModalState(() => mode = s.first),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (sortedKeys.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.wellBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Sin eventualidades pendientes.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      )
                    else
                      for (final k in sortedKeys.take(8)) ...[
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    groups[k]!.label,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  BsBadge(
                                    text: '${groups[k]!.items.length}',
                                    variant: BsVariant.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (final ev in groups[k]!.items.take(6)) ...[
                                Builder(
                                  builder: (context) {
                                    final nota =
                                        provider.notaForEventualidad(ev.id);
                                    final ctrl = commentCtrls.putIfAbsent(
                                      ev.id,
                                      () => TextEditingController(
                                        text: nota?.comentarioAdmin ?? '',
                                      ),
                                    );
                                    final isSaving = savingIds.contains(ev.id);

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: AppTheme.cardBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: AppTheme.borderSubtle),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  ev.resumen,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppTheme.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                onTap: () => provider
                                                    .descartarEventualidad(
                                                  ev.id,
                                                ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(2),
                                                  child: Icon(
                                                    Icons.close_rounded,
                                                    size: 16,
                                                    color:
                                                        AppTheme.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (nota?.comentarioSupervisor !=
                                                  null &&
                                              nota!.comentarioSupervisor!
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              'Supervisor: ${nota.comentarioSupervisor}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.bsAccent,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: TextField(
                                                  controller: ctrl,
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  decoration:
                                                      const InputDecoration(
                                                    isDense: true,
                                                    hintText: 'Comentario...',
                                                    contentPadding:
                                                        EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                icon: isSaving
                                                    ? const SizedBox(
                                                        width: 15,
                                                        height: 15,
                                                        child:
                                                            CircularProgressIndicator(
                                                                strokeWidth: 2),
                                                      )
                                                    : Icon(
                                                        Icons.send_rounded,
                                                        size: 17,
                                                        color:
                                                            AppTheme.bsAccent,
                                                      ),
                                                onPressed: isSaving
                                                    ? null
                                                    : () async {
                                                        final txt =
                                                            ctrl.text.trim();
                                                        if (txt.isEmpty) return;
                                                        setModalState(() =>
                                                            savingIds
                                                                .add(ev.id));
                                                        await provider
                                                            .guardarComentarioEventualidad(
                                                          eventualidadId: ev.id,
                                                          obraId: ev.obraId,
                                                          empleadoId:
                                                              ev.empleadoId,
                                                          empleadoNombre:
                                                              ev.empleadoNombre,
                                                          fechaIso: ev.fecha,
                                                          tipo: ev.resumen,
                                                          comentario: txt,
                                                          esSupervisor: false,
                                                        );
                                                        if (ctx.mounted) {
                                                          setModalState(() =>
                                                              savingIds.remove(
                                                                  ev.id));
                                                        }
                                                      },
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                  ] else ...[
                    DropdownButtonFormField<String>(
                      initialValue: cfg.frecuencia,
                      decoration: const InputDecoration(
                        labelText: 'Frecuencia de notificaciones',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'INMEDIATA',
                          child: Text('Por cada eventualidad (Inmediata)'),
                        ),
                        DropdownMenuItem(
                          value: 'DIARIA',
                          child: Text('Resumen diario agrupado'),
                        ),
                        DropdownMenuItem(
                          value: 'SEMANAL',
                          child: Text('Resumen semanal agrupado'),
                        ),
                        DropdownMenuItem(
                          value: 'DESACTIVADA',
                          child: Text('Desactivadas'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          provider.guardarConfigNotificaciones(
                            cfg.copyWith(frecuencia: val),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Retardos y entradas fuera de ventana'),
                      value: cfg.incluirRetardos,
                      onChanged: (v) => provider.guardarConfigNotificaciones(
                        cfg.copyWith(incluirRetardos: v),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Faltas de Check-Out'),
                      value: cfg.incluirFaltasSalida,
                      onChanged: (v) => provider.guardarConfigNotificaciones(
                        cfg.copyWith(incluirFaltasSalida: v),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Contingencias 60s y auditorías'),
                      value: cfg.incluirAuditorias60s,
                      onChanged: (v) => provider.guardarConfigNotificaciones(
                        cfg.copyWith(incluirAuditorias60s: v),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Anomalías de gasolina y kilometraje'),
                      value: cfg.incluirAnomaliasCombustible,
                      onChanged: (v) => provider.guardarConfigNotificaciones(
                        cfg.copyWith(incluirAnomaliasCombustible: v),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Notificaciones push habilitadas'),
                      subtitle: const Text(
                        'Sincronizado en tiempo real con el Panel Web',
                      ),
                      value: cfg.pushHabilitado,
                      onChanged: (v) => provider.guardarConfigNotificaciones(
                        cfg.copyWith(pushHabilitado: v),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      for (final c in commentCtrls.values) {
        c.dispose();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool isDusk = provider.isDuskTheme;
    final obraMap = {for (final o in provider.obras) o.id: o};

    final int unreadAlerts =
        provider.alertasAdmin.where((al) => !al.leida).length;
    final pendingOtList = provider.solicitudesTiempoExtra
        .where((s) => s.pendienteSupervisor || s.pendienteAdmin)
        .toList()
      ..sort((a, b) => b.horasExtra.compareTo(a.horasExtra));
    final double pendingOtHours =
        pendingOtList.fold(0.0, (acc, s) => acc + s.horasExtra);
    final int pendingCambios = provider.solicitudesPendientesCount;
    final int pendingGastos = provider.gastosPendientesCount;
    final int pendingAudits = provider.pendingRetardosYContingenciasCount;
    final int totalPendingAll =
        pendingCambios + pendingOtList.length + pendingGastos + pendingAudits;
    final bool allClear = totalPendingAll == 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/admin'),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Centro de Auditoría',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              '${provider.obras.length} obra(s) · ${provider.empleados.length} colaboradores',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Eventualidades y notificaciones',
            icon: Badge(
              isLabelVisible: unreadAlerts > 0 || totalPendingAll > 0,
              label: Text(
                '${unreadAlerts > 0 ? unreadAlerts : totalPendingAll}',
              ),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => _openNotificationsSheet(context),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: Icon(Icons.logout_rounded, color: AppTheme.bsDanger),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. EXECUTIVE AUDIT STATUS HERO CARD
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDusk
                            ? [
                                const Color(0xFF182235),
                                const Color(0xFF101726),
                              ]
                            : [
                                const Color(0xFF0F2942),
                                const Color(0xFF1B3F66),
                              ],
                      ),
                      border: Border.all(
                        color: allClear
                            ? const Color(0xFF10B981).withValues(alpha: 0.45)
                            : const Color(0xFFF59E0B).withValues(alpha: 0.50),
                      ),
                      boxShadow: AppTheme.bsShadowSm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: (allClear
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFFF59E0B))
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                allClear
                                    ? Icons.verified_user_rounded
                                    : Icons.shield_outlined,
                                color: allClear
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFFFBBF24),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    allClear
                                        ? 'Operación verificada'
                                        : '$totalPendingAll pendientes por auditar',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    allClear
                                        ? 'Sin aprobaciones ni contingencias abiertas'
                                        : '${pendingOtList.length} extra · $pendingGastos presup. · $pendingAudits aud. · $pendingCambios obra/RH',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.78),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: allClear
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFF59E0B),
                                  foregroundColor: const Color(0xFF0B1120),
                                  minimumSize: const Size(0, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () =>
                                    context.push('/admin/aprobaciones'),
                                icon: Icon(
                                  allClear
                                      ? Icons.fact_check_rounded
                                      : Icons.gavel_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  allClear
                                      ? 'Abrir Aprobaciones'
                                      : 'Auditar ahora ($totalPendingAll)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              tooltip: 'Notificaciones',
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.12),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(44, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => _openNotificationsSheet(context),
                              icon: const Icon(
                                Icons.notifications_active_outlined,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. 2x2 INTERACTIVE AUDIT KPI TILES
                  Row(
                    children: [
                      Expanded(
                        child: _AuditKpiTile(
                          icon: Icons.how_to_reg_rounded,
                          accent: const Color(0xFF10B981),
                          value: '${provider.asistenciasHoyGlobal}',
                          label: 'Asistencias hoy',
                          sublabel: pendingAudits > 0
                              ? '$pendingAudits por auditar'
                              : 'Sin contingencias',
                          onTap: () => context.push('/admin/asistencias'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AuditKpiTile(
                          icon: Icons.more_time_rounded,
                          accent: const Color(0xFFF59E0B),
                          value: '+${pendingOtHours.toStringAsFixed(1)}h',
                          label: 'Tiempo Extra',
                          sublabel: '${pendingOtList.length} en revisión',
                          onTap: () => context.push('/admin/nominas'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _AuditKpiTile(
                          icon: Icons.receipt_long_rounded,
                          accent: const Color(0xFF3B82F6),
                          value: '$pendingGastos',
                          label: 'Presupuesto',
                          sublabel: '${provider.gastosTickets.length} registros',
                          onTap: () => context.push('/admin/gastos'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AuditKpiTile(
                          icon: Icons.precision_manufacturing_outlined,
                          accent: provider.activosConFallaCount > 0
                              ? AppTheme.bsDanger
                              : const Color(0xFF8B5CF6),
                          value: '${provider.activosConFallaCount}',
                          label: 'Alertas Activos',
                          sublabel: '${provider.activos.length} registrados',
                          onTap: () => context.push('/admin/activos'),
                        ),
                      ),
                    ],
                  ),

                  // 3. PRIORITY VERIFICATION STRIP (Top Pending Overtime / Requests)
                  if (pendingOtList.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'VERIFICACIÓN RÁPIDA · TIEMPO EXTRA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => context.push('/admin/nominas'),
                          child: Text(
                            'Ver todo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.bsAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final sol in pendingOtList.take(3))
                      TactileScale(
                        pressedScale: 0.985,
                        onTap: () => showOvertimeDetailModal(
                          context: context,
                          provider: provider,
                          solicitud: sol,
                          obraNombre: obraMap[sol.obraId]?.nombre ?? sol.obraId,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.cardBg,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: sol.pendienteAdmin
                                      ? AppTheme.bsAccent
                                      : AppTheme.bsWarning,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                      obraMap[sol.obraId]?.nombre ?? sol.obraId,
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

                  // 4. BENTO MODULE GRID (2-COLUMN VISUAL CARDS)
                  const SizedBox(height: 16),
                  Text(
                    'MÓDULOS DE CONTROL Y AUDITORÍA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.approval_rounded,
                          accent: const Color(0xFFF59E0B),
                          title: 'Aprobaciones',
                          subtitle: totalPendingAll > 0
                              ? '$totalPendingAll pendientes'
                              : 'Al día',
                          hasAlert: totalPendingAll > 0,
                          onTap: () => context.push('/admin/aprobaciones'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.fact_check_outlined,
                          accent: const Color(0xFF10B981),
                          title: 'Asistencias',
                          subtitle: '${provider.asistenciasHoyGlobal} hoy',
                          hasAlert: pendingAudits > 0,
                          onTap: () => context.push('/admin/asistencias'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.payments_outlined,
                          accent: const Color(0xFF0EA5E9),
                          title: 'Nóminas',
                          subtitle: '${pendingOtList.length} extra pend.',
                          hasAlert: pendingOtList.isNotEmpty,
                          onTap: () => context.push('/admin/nominas'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.groups_outlined,
                          accent: const Color(0xFF6366F1),
                          title: 'Recursos Humanos',
                          subtitle: '${provider.empleados.length} activos',
                          onTap: () => context.push('/admin/rh'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.local_shipping_outlined,
                          accent: const Color(0xFFEC4899),
                          title: 'Activos',
                          subtitle: '${provider.activos.length} equipos',
                          hasAlert: provider.activosConFallaCount > 0,
                          onTap: () => context.push('/admin/activos'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoModuleCard(
                          icon: Icons.receipt_long_outlined,
                          accent: const Color(0xFF14B8A6),
                          title: 'Gastos y Tickets',
                          subtitle: '${provider.gastosTickets.length} movs.',
                          hasAlert: pendingGastos > 0,
                          onTap: () => context.push('/admin/gastos'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _BentoModuleCard(
                    icon: Icons.architecture_rounded,
                    accent: const Color(0xFF8B5CF6),
                    title: 'Obra',
                    subtitle:
                        '${provider.obras.length} obras · ${provider.avancesObra.length} metas',
                    fullWidth: true,
                    onTap: () => context.push('/admin/avances'),
                  ),

                  // 5. TEST MODE SIMULATOR CARD (ONLY WHEN Opciones de prueba IS ON)
                  if (provider.isTestMode) ...[
                    const SizedBox(height: 16),
                    BsCard(
                      header: Row(
                        children: [
                          Icon(
                            Icons.science_outlined,
                            size: 18,
                            color: AppTheme.bsWarning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Opciones de prueba',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          const BsBadge(
                            text: 'TEST',
                            variant: BsVariant.warning,
                          ),
                        ],
                      ),
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 46),
                              alignment: Alignment.centerLeft,
                            ),
                            onPressed: () =>
                                AppSidePanel.showSeedThreeObrasDialog(
                              context,
                              provider,
                            ),
                            icon: Icon(
                              Icons.domain_add_rounded,
                              color: AppTheme.bsWarning,
                              size: 19,
                            ),
                            label: const Text(
                              'Cargar 3 obras de prueba (7 trab. + 1 sup. c/u)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 46),
                              alignment: Alignment.centerLeft,
                            ),
                            onPressed: () =>
                                AppSidePanel.showRandomWorkersPerObraDialog(
                              context,
                              provider,
                            ),
                            icon: Icon(
                              Icons.group_add_rounded,
                              color: AppTheme.bsWarning,
                              size: 19,
                            ),
                            label: const Text(
                              'Cargar 7 empleados random por obra',
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.bsWarning,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 46),
                              alignment: Alignment.centerLeft,
                            ),
                            onPressed: () =>
                                AppSidePanel.showRandomAttendanceDialog(
                              context,
                              provider,
                            ),
                            icon: const Icon(Icons.shuffle_rounded, size: 19),
                            label: const Text(
                              'Simular Check-In/Out aleatorio (elegir día)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (keyboardOpen)
            KeyboardSafeActionBar(
              label: 'Cerrar sesión',
              compactLabel: 'Cerrar sesión',
              icon: Icons.logout_rounded,
              destructive: true,
              isKeyboardOpen: true,
              onPressed: () => _logout(context),
            ),
        ],
      ),
    );
  }
}

class _AuditKpiTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String value;
  final String label;
  final String sublabel;
  final VoidCallback onTap;

  const _AuditKpiTile({
    required this.icon,
    required this.accent,
    required this.value,
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.975,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderSubtle),
          boxShadow: AppTheme.bsShadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              sublabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoModuleCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final bool hasAlert;
  final bool fullWidth;
  final VoidCallback onTap;

  const _BentoModuleCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    this.hasAlert = false,
    this.fullWidth = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.98,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasAlert
                ? accent.withValues(alpha: 0.45)
                : AppTheme.borderSubtle,
          ),
          boxShadow: AppTheme.bsShadowSm,
        ),
        child: fullWidth
            ? Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 20, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(icon, size: 20, color: accent),
                      ),
                      if (hasAlert)
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: hasAlert ? accent : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
