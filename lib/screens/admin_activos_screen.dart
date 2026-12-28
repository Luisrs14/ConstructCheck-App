import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/activo_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/quick_photo_sheet.dart';

/// Módulo B: Activos y Maquinaria (camionetas, maquinaria, kilometraje, fallas, refacciones y fotografías)
class AdminActivosScreen extends StatefulWidget {
  const AdminActivosScreen({super.key});

  @override
  State<AdminActivosScreen> createState() => _AdminActivosScreenState();
}

class _AdminActivosScreenState extends State<AdminActivosScreen> {
  static const _categorias = ['Camioneta', 'Maquinaria', 'Herramienta'];
  static const _estados = ['Operativo', 'En Mantenimiento', 'Con Falla'];

  bool _seeding = false;

  Future<void> _cargarDemo() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      final count = await context.read<AppProvider>().cargarActivosDemo();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: Text(
            count > 0
                ? 'Se cargaron $count activos de prueba con ilustraciones.'
                : 'Los 7 activos de prueba ya estaban cargados.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsDanger,
            content: Text('No se pudieron cargar los datos de prueba: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  void _verFoto(BuildContext context, ActivoModel a) {
    if (a.fotoBase64 == null || a.fotoBase64!.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                a.nombre,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  base64Decode(a.fotoBase64!),
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openActivoEditor(BuildContext context, {ActivoModel? existing}) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;
    final empleados = provider.empleados;

    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final placasCtrl = TextEditingController(text: existing?.placasSerie ?? '');
    final kmCtrl = TextEditingController(
      text: existing != null ? existing.kilometrajeActual.toStringAsFixed(0) : '0',
    );
    final fallasCtrl = TextEditingController(text: existing?.fallasActuales ?? '');
    final refaccionesCtrl = TextEditingController(
      text: existing?.refaccionesPendientes ?? '',
    );

    String categoria = existing?.categoria ?? _categorias.first;
    String estado = existing?.estado ?? _estados.first;
    String obraId = existing?.obraId ??
        (obras.isNotEmpty ? obras.first.id : provider.activeObra.id);
    String? respId = existing?.responsableId;
    String? fotoBase64 = existing?.fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Nuevo activo / unidad' : 'Editar ${existing.nombre}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                // Photo preview + camera capture
                Row(
                  children: [
                    if (fotoBase64 != null && fotoBase64!.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          base64Decode(fotoBase64!),
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppTheme.wellBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.local_shipping_outlined,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final captured = await showModalBottomSheet<String?>(
                            context: ctx,
                            isScrollControlled: true,
                            builder: (_) => const QuickPhotoSheet(
                              title: 'Fotografía del activo / maquinaria',
                              preferBackCamera: true,
                            ),
                          );
                          if (captured != null) {
                            setModalState(() => fotoBase64 = captured);
                          }
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text(
                          fotoBase64 == null ? 'Tomar fotografía' : 'Cambiar fotografía',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre o modelo',
                    hintText: 'Ej. Toyota Hilux 2024 o Retroexcavadora CAT',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: categoria,
                        decoration: const InputDecoration(labelText: 'Categoría'),
                        items: _categorias
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => categoria = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: estado,
                        decoration: const InputDecoration(labelText: 'Estado'),
                        items: _estados
                            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => estado = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: placasCtrl,
                        decoration: const InputDecoration(labelText: 'Placas / Serie'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: kmCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Km / Horas'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: obraId,
                  decoration: const InputDecoration(labelText: 'Obra asignada'),
                  items: obras
                      .map((o) => DropdownMenuItem(value: o.id, child: Text(o.nombre)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => obraId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: empleados.any((e) => e.id == respId) ? respId : null,
                  decoration: const InputDecoration(labelText: 'Responsable asignado'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin asignar'),
                    ),
                    ...empleados.map(
                      (e) => DropdownMenuItem<String?>(
                        value: e.id,
                        child: Text(e.nombre),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => respId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fallasCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Fallas reportadas',
                    hintText: 'Ej. Ruido en balatas delanteras',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refaccionesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Refacciones requeridas',
                    hintText: 'Ej. Filtro hidráulico y juego de balatas',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (nombreCtrl.text.trim().isEmpty) return;
                          setModalState(() => saving = true);
                          final resp = respId == null
                              ? null
                              : provider.getEmpleadoById(respId!);
                          final km = double.tryParse(kmCtrl.text.trim()) ?? 0;
                          final nuevo = ActivoModel(
                            id: existing?.id ?? '',
                            nombre: nombreCtrl.text.trim(),
                            categoria: categoria,
                            placasSerie: placasCtrl.text.trim(),
                            obraId: obraId,
                            responsableId: resp?.id,
                            responsableNombre: resp?.nombre,
                            kilometrajeActual: km,
                            estado: estado,
                            fallasActuales: fallasCtrl.text.trim(),
                            refaccionesPendientes: refaccionesCtrl.text.trim(),
                            fotoBase64: fotoBase64,
                            historial: existing?.historial ?? const [],
                            actualizadoEn: DateTime.now(),
                          );
                          await provider.guardarActivo(nuevo);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Guardando…' : 'Guardar activo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    nombreCtrl.dispose();
    placasCtrl.dispose();
    kmCtrl.dispose();
    fallasCtrl.dispose();
    refaccionesCtrl.dispose();
  }

  Future<void> _openFuelMeasurementSheet(
    BuildContext context,
    ActivoModel activo,
  ) async {
    final provider = context.read<AppProvider>();
    final empleados = provider.empleados;

    String? selectedEmpId =
        empleados.any((e) => e.id == activo.responsableId)
            ? activo.responsableId
            : null;
    double tankPct = activo.nivelTanquePorcentaje;
    final kmCtrl = TextEditingController(
      text: activo.kilometrajeActual.toStringAsFixed(0),
    );
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final parsedKm =
              double.tryParse(kmCtrl.text.trim()) ?? activo.kilometrajeActual;
          final eval = ActivoModel.evaluarMedicion(
            nivelAnteriorPct: activo.nivelTanquePorcentaje,
            nivelNuevoPct: tankPct,
            kmAnterior: activo.kilometrajeActual,
            kmNuevo: parsedKm,
            capacidadLitros: activo.capacidadTanqueLitros,
            consumoEsperadoPor100Km: activo.consumoEsperadoPor100Km,
          );

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Combustible y Km · ${activo.nombre}',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Previo: ${activo.nivelTanquePorcentaje.round()}% tanque · ${activo.kilometrajeActual.toStringAsFixed(0)} km',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedEmpId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Trabajador asignado',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Sin asignar'),
                      ),
                      ...empleados.map(
                        (e) => DropdownMenuItem<String?>(
                          value: e.id,
                          child: Text(e.nombre, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setModalState(() => selectedEmpId = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nivel del tanque',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      BsBadge(
                        text: '${tankPct.round()}%',
                        variant: tankPct <= 20
                            ? BsVariant.danger
                            : BsVariant.info,
                      ),
                    ],
                  ),
                  Slider(
                    value: tankPct,
                    min: 0,
                    max: 100,
                    divisions: 20,
                    activeColor: AppTheme.bsAccent,
                    onChanged: (v) => setModalState(() => tankPct = v),
                  ),
                  TextField(
                    controller: kmCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Kilometraje actual',
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: eval.anomalia
                          ? AppTheme.bsDangerSoft
                          : AppTheme.wellBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: eval.anomalia
                            ? AppTheme.bsDangerBorder
                            : AppTheme.borderSubtle,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Consumo: ${eval.consumoPorcentaje}% (~${eval.litrosEstimados} L) · Avance: ${eval.deltaKm} km',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        if (eval.anomalia && eval.motivo != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Anomalía: ${eval.motivo} Se notificará al Administrador.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.bsDangerText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setModalState(() => saving = true);
                            final emp = selectedEmpId == null
                                ? null
                                : provider.getEmpleadoById(selectedEmpId!);
                            final res =
                                await provider.registrarMedicionCombustible(
                              activo: activo,
                              nivelNuevoPct: tankPct,
                              kmNuevo: parsedKm,
                              responsableId: emp?.id,
                              responsableNombre: emp?.nombre,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  backgroundColor: res.anomalia
                                      ? AppTheme.bsDanger
                                      : AppTheme.bsSuccess,
                                  content: Text(
                                    res.anomalia
                                        ? 'Anomalía registrada: notificación enviada al Administrador.'
                                        : 'Medición guardada (${tankPct.round()}% tanque, consumo ${res.consumoPorcentaje}%).',
                                  ),
                                ),
                              );
                            }
                          },
                    child: Text(
                      saving ? 'Guardando…' : 'Registrar medición',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    kmCtrl.dispose();
  }

  Future<void> _openBitacoraSheet(
    BuildContext context,
    ActivoModel initialActivo,
  ) async {
    final descCtrl = TextEditingController();
    final conceptoCtrl = TextEditingController();
    final montoCtrl = TextEditingController();
    String eventTipo = 'Falla';
    String nextEstado = initialActivo.estado;
    String? nextRespId = initialActivo.responsableId;
    String tipoGasto = 'PETICION_DINERO';
    bool showEventForm = false;
    bool showMoneyForm = false;
    String? ticketFoto;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final provider = ctx.watch<AppProvider>();
          final activo = provider.activos.firstWhere(
            (a) => a.id == initialActivo.id,
            orElse: () => initialActivo,
          );
          final empleados = provider.empleados;
          final linkedGastos = provider.gastosTickets
              .where((g) => g.activoId == activo.id)
              .toList();

          // Build unified chronological timeline
          final timeline = <({
            String id,
            DateTime fecha,
            String badge,
            BsVariant variant,
            String title,
            String subtitle,
          })>[];

          for (final m in activo.historialCombustible) {
            timeline.add((
              id: 'fuel_${m.id}',
              fecha: DateTime.tryParse(m.fechaIso) ?? DateTime.now(),
              badge: m.anomalia ? 'Anomalía' : 'Entrega / Combustible',
              variant: m.anomalia ? BsVariant.danger : BsVariant.info,
              title:
                  '${m.empleadoNombre} entregó con ${m.nivelNuevoPct.round()}% tanque · ${m.kmNuevo.toStringAsFixed(0)} km',
              subtitle: m.anomalia
                  ? (m.motivoAnomalia ?? 'Consumo anómalo detectado')
                  : 'Consumo ${m.consumoPorcentaje.toStringAsFixed(1)}% (~${m.litrosEstimados.toStringAsFixed(1)} L)',
            ));
          }

          for (final ev in activo.historial) {
            final v = ev.tipo == 'Falla'
                ? BsVariant.danger
                : ev.tipo == 'Petición de Dinero' || ev.tipo == 'Ticket de Compra'
                    ? BsVariant.warning
                    : ev.tipo == 'Asignación'
                        ? BsVariant.info
                        : BsVariant.secondary;
            timeline.add((
              id: 'ev_${ev.id}',
              fecha: DateTime.tryParse(ev.fechaIso) ?? DateTime.now(),
              badge: ev.tipo,
              variant: v,
              title: ev.descripcion,
              subtitle: ev.costo != null
                  ? 'Monto: \$${ev.costo!.toStringAsFixed(2)} MXN'
                  : (ev.kilometraje != null
                      ? '${ev.kilometraje!.toStringAsFixed(0)} km/hrs'
                      : 'Registro de bitácora'),
            ));
          }

          for (final g in linkedGastos) {
            timeline.add((
              id: 'gas_${g.id}',
              fecha: g.fecha,
              badge: g.tipoGasto == 'PETICION_DINERO'
                  ? 'Petición dinero'
                  : 'Ticket compra',
              variant: g.estado == 'Aprobado' || g.estado == 'Reembolsado'
                  ? BsVariant.success
                  : BsVariant.warning,
              title: '${g.concepto} · \$${g.monto.toStringAsFixed(2)}',
              subtitle: '${g.empleadoNombre} · Estado: ${g.estado}',
            ));
          }

          timeline.sort((a, b) => b.fecha.compareTo(a.fecha));

          return DraggableScrollableSheet(
            initialChildSize: 0.82,
            minChildSize: 0.55,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: ListView(
                controller: scrollCtrl,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activo.nombre,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Bitácora operativa · ${activo.nivelTanquePorcentaje.round()}% tanque · ${activo.kilometrajeActual.toStringAsFixed(0)} km',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Editar ficha',
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openActivoEditor(this.context, existing: activo);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openFuelMeasurementSheet(this.context, activo);
                        },
                        icon: const Icon(Icons.local_gas_station_outlined, size: 16),
                        label: const Text('Gasolina / Km'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => setModalState(() {
                          showEventForm = !showEventForm;
                          if (showEventForm) showMoneyForm = false;
                        }),
                        icon: const Icon(Icons.build_outlined, size: 16),
                        label: const Text('Registrar evento / falla'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => setModalState(() {
                          showMoneyForm = !showMoneyForm;
                          if (showMoneyForm) showEventForm = false;
                        }),
                        icon: const Icon(Icons.receipt_long_outlined, size: 16),
                        label: const Text('Pedir dinero / Ticket'),
                      ),
                    ],
                  ),
                  if (showEventForm) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.wellBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Nuevo registro en bitácora',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: eventTipo,
                            decoration: const InputDecoration(labelText: 'Tipo de evento'),
                            items: const [
                              DropdownMenuItem(value: 'Falla', child: Text('Falla / Daño')),
                              DropdownMenuItem(value: 'Asignación', child: Text('Cambio de operador')),
                              DropdownMenuItem(value: 'Mantenimiento', child: Text('Mantenimiento')),
                              DropdownMenuItem(value: 'Refacción', child: Text('Refacción requerida')),
                            ],
                            onChanged: (v) {
                              if (v != null) setModalState(() => eventTipo = v);
                            },
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String?>(
                            initialValue: empleados.any((e) => e.id == nextRespId)
                                ? nextRespId
                                : null,
                            decoration: const InputDecoration(labelText: 'Operador asignado'),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Sin asignar'),
                              ),
                              ...empleados.map(
                                (e) => DropdownMenuItem<String?>(
                                  value: e.id,
                                  child: Text(e.nombre),
                                ),
                              ),
                            ],
                            onChanged: (v) => setModalState(() => nextRespId = v),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: nextEstado,
                            decoration: const InputDecoration(labelText: 'Estado del activo'),
                            items: _estados
                                .map((st) => DropdownMenuItem(value: st, child: Text(st)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => nextEstado = v);
                            },
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: descCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: '¿Qué sucedió?',
                              hintText: 'Ej. Se rompió el disco de corte de concreto',
                            ),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    if (descCtrl.text.trim().isEmpty) return;
                                    setModalState(() => saving = true);
                                    final emp = nextRespId == null
                                        ? null
                                        : provider.getEmpleadoById(nextRespId!);
                                    await provider.registrarEventoActivo(
                                      activo: activo,
                                      tipo: eventTipo,
                                      descripcion: descCtrl.text.trim(),
                                      nuevoEstado: nextEstado,
                                      nuevoResponsableId: emp?.id,
                                      nuevoResponsableNombre: emp?.nombre,
                                    );
                                    descCtrl.clear();
                                    setModalState(() {
                                      saving = false;
                                      showEventForm = false;
                                    });
                                  },
                            child: Text(saving ? 'Guardando…' : 'Guardar en bitácora'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (showMoneyForm) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.wellBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Petición de dinero o ticket de refacción',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'PETICION_DINERO',
                                label: Text('Pedir dinero'),
                              ),
                              ButtonSegment(
                                value: 'TICKET_COMPRA',
                                label: Text('Ya compré (Ticket)'),
                              ),
                            ],
                            selected: {tipoGasto},
                            onSelectionChanged: (s) =>
                                setModalState(() => tipoGasto = s.first),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: conceptoCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Concepto / Refacción',
                              hintText: 'Ej. Disco diamante 14" para cortadora',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: montoCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Monto estimado / pagado (MXN)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final captured = await showModalBottomSheet<String?>(
                                context: ctx,
                                isScrollControlled: true,
                                builder: (_) => const QuickPhotoSheet(
                                  title: 'Foto de ticket o evidencia',
                                  preferBackCamera: true,
                                ),
                              );
                              if (captured != null) {
                                setModalState(() => ticketFoto = captured);
                              }
                            },
                            icon: const Icon(Icons.camera_alt_outlined, size: 17),
                            label: Text(
                              ticketFoto == null
                                  ? 'Adjuntar foto (opcional)'
                                  : 'Foto adjuntada ✓',
                            ),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    final monto =
                                        double.tryParse(montoCtrl.text.trim()) ?? 0;
                                    if (conceptoCtrl.text.trim().isEmpty ||
                                        monto <= 0) {
                                      return;
                                    }
                                    setModalState(() => saving = true);
                                    await provider.registrarEventoActivo(
                                      activo: activo,
                                      tipo: tipoGasto == 'PETICION_DINERO'
                                          ? 'Petición de Dinero'
                                          : 'Ticket de Compra',
                                      descripcion: conceptoCtrl.text.trim(),
                                      montoSolicitud: monto,
                                      tipoGasto: tipoGasto,
                                      fotoTicketBase64: ticketFoto,
                                    );
                                    conceptoCtrl.clear();
                                    montoCtrl.clear();
                                    setModalState(() {
                                      saving = false;
                                      ticketFoto = null;
                                      showMoneyForm = false;
                                    });
                                  },
                            child: Text(
                              saving
                                  ? 'Enviando…'
                                  : (tipoGasto == 'PETICION_DINERO'
                                      ? 'Enviar petición al Admin'
                                      : 'Subir ticket vinculado'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'Historial cronológico (${timeline.length})',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (timeline.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.wellBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Sin eventos registrados aún. Usa los botones de arriba para documentar entregas, fallas o refacciones.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final item in timeline) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                BsBadge(text: item.badge, variant: item.variant),
                                Text(
                                  '${item.fecha.day.toString().padLeft(2, '0')}/${item.fecha.month.toString().padLeft(2, '0')} ${item.fecha.hour.toString().padLeft(2, '0')}:${item.fecha.minute.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          );
        },
      ),
    );

    descCtrl.dispose();
    conceptoCtrl.dispose();
    montoCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final activos = provider.activos;
    final unreadAlerts =
        provider.alertasAdmin.where((al) => !al.leida).toList();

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
          'Activos y Maquinaria',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          if (activos.length < 7)
            IconButton(
              tooltip: 'Cargar 7 ejemplos con fotos',
              icon: _seeding
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              onPressed: _seeding ? null : _cargarDemo,
            ),
          IconButton(
            tooltip: 'Registrar activo',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _openActivoEditor(context),
          ),
        ],
      ),
      body: activos.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 46,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Sin activos registrados aún.',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _seeding ? null : _cargarDemo,
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: Text(
                        _seeding
                            ? 'Cargando catálogo…'
                            : 'Cargar 7 activos de prueba',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openActivoEditor(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Registrar manualmente'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (unreadAlerts.isNotEmpty) ...[
                  BsCard(
                    bodyPadding: const EdgeInsets.all(12),
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: AppTheme.bsDangerText,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${unreadAlerts.length} alerta(s) de consumo / km',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.bsDangerText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final al in unreadAlerts.take(3)) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${al.titulo}: ${al.mensaje}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    provider.marcarAlertaLeida(al.id),
                                child: const Text('Atendida'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                for (int index = 0; index < activos.length; index++) ...[
                  if (index > 0) const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final a = activos[index];
                      final obra = provider.getObraById(a.obraId);
                      final statusVariant = a.estado == 'Operativo'
                          ? BsVariant.success
                          : a.estado == 'En Mantenimiento'
                              ? BsVariant.warning
                              : BsVariant.danger;

                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openBitacoraSheet(context, a),
                        child: BsCard(
                          bodyPadding: const EdgeInsets.all(14),
                          body: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (a.fotoBase64 != null &&
                                      a.fotoBase64!.isNotEmpty) ...[
                                    GestureDetector(
                                      onTap: () => _verFoto(context, a),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(11),
                                        child: Image.memory(
                                          base64Decode(a.fotoBase64!),
                                          width: 62,
                                          height: 62,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          a.nombre,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${a.categoria} · ${a.placasSerie.isEmpty ? 'Sin serie' : a.placasSerie}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            BsBadge(
                                              text: a.estado,
                                              variant: statusVariant,
                                            ),
                                            if (a.alertaAnomalia)
                                              BsBadge(
                                                text:
                                                    'Anomalía (${a.ultimoConsumoPorcentaje.toStringAsFixed(0)}%)',
                                                variant: BsVariant.danger,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Gasolina y kilometraje',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.local_gas_station_outlined,
                                      size: 19,
                                    ),
                                    onPressed: () =>
                                        _openFuelMeasurementSheet(context, a),
                                  ),
                                  IconButton(
                                    tooltip: 'Editar ficha',
                                    visualDensity: VisualDensity.compact,
                                    icon:
                                        const Icon(Icons.edit_outlined, size: 18),
                                    onPressed: () =>
                                        _openActivoEditor(context, existing: a),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  BsBadge(
                                    text:
                                        'Tanque ${a.nivelTanquePorcentaje.round()}%',
                                    variant: a.nivelTanquePorcentaje <= 20
                                        ? BsVariant.danger
                                        : BsVariant.info,
                                  ),
                                  BsBadge(
                                    text:
                                        '${a.kilometrajeActual.toStringAsFixed(0)} km/hrs',
                                    variant: BsVariant.secondary,
                                  ),
                                  BsBadge(
                                    text: obra?.nombre ?? a.obraId,
                                    variant: BsVariant.info,
                                  ),
                                  if ((a.responsableNombre ?? '').isNotEmpty)
                                    BsBadge(
                                      text: a.responsableNombre!,
                                      variant: BsVariant.secondary,
                                    ),
                                ],
                              ),
                              if (a.alertaAnomalia &&
                                  (a.motivoAnomalia ?? '').isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Alerta: ${a.motivoAnomalia}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.bsDangerText,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              if ((a.fallasActuales ?? '').isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Falla: ${a.fallasActuales}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.bsDangerText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if ((a.refaccionesPendientes ?? '').isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Refacciones: ${a.refaccionesPendientes}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}
