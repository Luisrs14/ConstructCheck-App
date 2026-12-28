import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/keyboard_safe_action_bar.dart';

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
            return (
              key: k,
              label: k == todayKey
                  ? 'Hoy · ${DateFormat('dd/MM').format(dt)}'
                  : DateFormat('EEE dd/MM', 'es').format(dt),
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
    final int unreadAlerts =
        provider.alertasAdmin.where((al) => !al.leida).length;

    return Scaffold(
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
              'Administrador',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              provider.currentIdentity,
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
              isLabelVisible: unreadAlerts > 0,
              label: Text('$unreadAlerts'),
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
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                children: [
                  BsCard(
                    bodyPadding: EdgeInsets.zero,
                    body: Column(
                      children: [
                        _AdminModuleRow(
                          icon: Icons.approval_outlined,
                          title: 'Aprobaciones',
                          quietCount: '${provider.solicitudesCambio.length}',
                          exceptionText: provider.solicitudesPendientesCount > 0
                              ? '${provider.solicitudesPendientesCount} pend.'
                              : null,
                          exceptionVariant: BsVariant.warning,
                          onTap: () => context.push('/admin/aprobaciones'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.fact_check_outlined,
                          title: 'Asistencias y Obras',
                          quietCount: '${provider.asistenciasHoyGlobal} hoy',
                          exceptionText: provider.pendingAuditoriaCount > 0
                              ? '${provider.pendingAuditoriaCount} auditar'
                              : null,
                          exceptionVariant: BsVariant.danger,
                          onTap: () => context.push('/admin/asistencias'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.payments_outlined,
                          title: 'Nóminas y Tiempo Extra',
                          quietCount:
                              '${provider.solicitudesTiempoExtra.length} TE',
                          exceptionText:
                              provider.tiempoExtraPendienteAdminCount > 0
                                  ? '${provider.tiempoExtraPendienteAdminCount} revisar'
                                  : null,
                          exceptionVariant: BsVariant.warning,
                          onTap: () => context.push('/admin/nominas'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.groups_outlined,
                          title: 'Recursos Humanos',
                          quietCount: '${provider.empleados.length}',
                          onTap: () => context.push('/admin/rh'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.local_shipping_outlined,
                          title: 'Activos y Maquinaria',
                          quietCount: '${provider.activos.length}',
                          exceptionText: provider.activosConFallaCount > 0
                              ? '${provider.activosConFallaCount} alerta'
                              : null,
                          exceptionVariant: BsVariant.warning,
                          onTap: () => context.push('/admin/activos'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.receipt_long_outlined,
                          title: 'Gastos y Tickets',
                          quietCount: '${provider.gastosTickets.length}',
                          exceptionText: provider.gastosPendientesCount > 0
                              ? '${provider.gastosPendientesCount} pend.'
                              : null,
                          exceptionVariant: BsVariant.warning,
                          onTap: () => context.push('/admin/gastos'),
                        ),
                        const Divider(),
                        _AdminModuleRow(
                          icon: Icons.architecture_rounded,
                          title: 'Avances de Obra',
                          quietCount: '${provider.avancesObra.length}',
                          onTap: () => context.push('/admin/avances'),
                        ),
                      ],
                    ),
                  ),
                  if (provider.isTestMode) ...[
                    const SizedBox(height: 14),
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

class _AdminModuleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String quietCount;
  final String? exceptionText;
  final BsVariant exceptionVariant;
  final VoidCallback onTap;

  const _AdminModuleRow({
    required this.icon,
    required this.title,
    required this.quietCount,
    this.exceptionText,
    this.exceptionVariant = BsVariant.warning,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppTheme.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (exceptionText != null)
              BsBadge(text: exceptionText!, variant: exceptionVariant)
            else
              Text(
                quietCount,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
