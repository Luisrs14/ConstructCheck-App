import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/catalogos_operacion_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/quick_photo_sheet.dart';
import '../widgets/smooth_segmented_control.dart';

/// Módulo A: Recursos Humanos (RH) — Expediente integral + Catálogos Maestros
/// (Turnos, Puestos, Cuadrillas y Obras) sincronizados con Supervisor y Admin.
class AdminRhScreen extends StatefulWidget {
  const AdminRhScreen({super.key});

  @override
  State<AdminRhScreen> createState() => _AdminRhScreenState();
}

class _AdminRhScreenState extends State<AdminRhScreen> {
  int _sectionIndex = 0; // 0 = Expedientes, 1 = Catálogos
  int _catalogTab = 0; // 0 = Turnos, 1 = Puestos, 2 = Cuadrillas, 3 = Obras
  String _query = '';
  String _obraFilter = 'ALL';
  String _cuadrillaFilter = 'ALL';

  // -------------------- EXPEDIENTE RH (SELECTORES ESTRICTOS) --------------------

  Future<void> _openRhEditor(
    BuildContext context, {
    EmpleadoModel? existing,
  }) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;
    final cat = provider.catalogos;

    final puestoOpts = cat.opcionesConActual(cat.puestos, existing?.puesto);
    final cuadrillaOpts =
        cat.opcionesConActual(cat.cuadrillas, existing?.cuadrilla);
    final turnoOpts = cat.opcionesConActual(
      cat.turnoEtiquetas,
      existing?.jornada,
    );

    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final direccionCtrl = TextEditingController(text: existing?.direccion ?? '');
    final telefonoCtrl = TextEditingController(text: existing?.telefono ?? '');
    final imssCtrl = TextEditingController(text: existing?.numeroImss ?? '');
    final vacCtrl = TextEditingController(
      text: '${existing?.vacacionesDisponibles ?? 12}',
    );
    final salarioDiarioCtrl = TextEditingController(
      text: existing?.salarioDiario != null
          ? existing!.salarioDiario!.toStringAsFixed(0)
          : '',
    );
    final pagoSemanalCtrl = TextEditingController(
      text: existing?.pagoSemanal != null
          ? existing!.pagoSemanal!.toStringAsFixed(0)
          : '',
    );
    final permisosCtrl = TextEditingController(
      text: existing?.permisosResumen ?? '',
    );
    final emergNombreCtrl = TextEditingController(
      text: existing?.contactoEmergenciaNombre ?? '',
    );
    final emergTelCtrl = TextEditingController(
      text: existing?.contactoEmergenciaTelefono ?? '',
    );

    String selectedPuesto = existing?.puesto.isNotEmpty == true
        ? existing!.puesto
        : (puestoOpts.isNotEmpty ? puestoOpts.first : 'Oficial Albañil');
    String selectedCuadrilla = existing?.cuadrilla.isNotEmpty == true
        ? existing!.cuadrilla
        : (cuadrillaOpts.isNotEmpty ? cuadrillaOpts.first : 'Cuadrilla A');
    String selectedObraId = existing?.obraId ??
        (obras.isNotEmpty ? obras.first.id : provider.activeObra.id);
    if (!obras.any((o) => o.id == selectedObraId) && obras.isNotEmpty) {
      selectedObraId = obras.first.id;
    }
    String selectedTurno = (existing?.jornada?.trim().isNotEmpty == true)
        ? existing!.jornada!.trim()
        : (turnoOpts.isNotEmpty
            ? turnoOpts.first
            : CatalogosOperacionModel.defaults.turnos.first.etiqueta);

    int diasSemana = existing?.diasLaborablesSemana ?? 6;
    bool puedeRegistrarGastos = existing?.puedeRegistrarGastos ?? false;
    String? fotoBase64 = existing?.fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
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
                      existing == null
                          ? 'Nuevo expediente RH'
                          : 'Expediente RH: ${existing.nombre}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Photo preview + capture
                    Row(
                      children: [
                        if (fotoBase64 != null && fotoBase64!.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              base64Decode(fotoBase64!),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.wellBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.person_outline_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final captured =
                                  await showModalBottomSheet<String?>(
                                context: ctx,
                                isScrollControlled: true,
                                builder: (_) => const QuickPhotoSheet(
                                  title: 'Foto de expediente RH',
                                  preferBackCamera: false,
                                ),
                              );
                              if (captured != null) {
                                setModalState(() => fotoBase64 = captured);
                              }
                            },
                            icon:
                                const Icon(Icons.camera_alt_outlined, size: 18),
                            label: Text(
                              fotoBase64 == null
                                  ? 'Tomar foto'
                                  : 'Cambiar foto',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: nombreCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Nombre completo'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPuesto,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Puesto'),
                      items: puestoOpts
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(p, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedPuesto = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedCuadrilla,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Cuadrilla',
                            ),
                            items: cuadrillaOpts
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedCuadrilla = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedObraId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Obra',
                            ),
                            items: obras
                                .map(
                                  (o) => DropdownMenuItem(
                                    value: o.id,
                                    child: Text(
                                      o.nombre,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedObraId = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTurno,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Turno',
                      ),
                      items: turnoOpts
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedTurno = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: salarioDiarioCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Sueldo diario',
                            ),
                            onChanged: (val) {
                              final d = double.tryParse(val.trim());
                              if (d != null && d > 0) {
                                pagoSemanalCtrl.text =
                                    (d * diasSemana).round().toString();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: pagoSemanalCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Nómina semanal',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Autorizado para registrar gastos (comisión)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: puedeRegistrarGastos,
                      activeTrackColor: AppTheme.bsAccent,
                      onChanged: (v) =>
                          setModalState(() => puedeRegistrarGastos = v),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: direccionCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Dirección completa',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: telefonoCtrl,
                            keyboardType: TextInputType.phone,
                            decoration:
                                const InputDecoration(labelText: 'Teléfono'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: imssCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Número IMSS'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: vacCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Vacaciones (días)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: permisosCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Permisos / incidencias',
                              hintText: 'Ej. Permiso médico 12/dic',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: emergNombreCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Contacto emergencia',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: emergTelCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Tel. emergencia',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (nombreCtrl.text.trim().isEmpty) return;
                              setModalState(() => saving = true);
                              final vac =
                                  int.tryParse(vacCtrl.text.trim()) ?? 12;
                              final salDia = double.tryParse(
                                salarioDiarioCtrl.text.trim(),
                              );
                              final pagSem = double.tryParse(
                                pagoSemanalCtrl.text.trim(),
                              );
                              try {
                                if (existing == null) {
                                  final created = await provider.crearEmpleado(
                                    nombre: nombreCtrl.text.trim(),
                                    puesto: selectedPuesto,
                                    cuadrilla: selectedCuadrilla,
                                    obraId: selectedObraId,
                                    fotoBase64: fotoBase64,
                                  );
                                  await provider.actualizarEmpleado(
                                    created.copyWith(
                                      direccion: direccionCtrl.text.trim(),
                                      telefono: telefonoCtrl.text.trim(),
                                      jornada: selectedTurno,
                                      numeroImss: imssCtrl.text.trim(),
                                      vacacionesDisponibles: vac,
                                      permisosResumen:
                                          permisosCtrl.text.trim(),
                                      contactoEmergenciaNombre:
                                          emergNombreCtrl.text.trim(),
                                      contactoEmergenciaTelefono:
                                          emergTelCtrl.text.trim(),
                                      salarioDiario: salDia,
                                      pagoSemanal: pagSem,
                                      diasLaborablesSemana: diasSemana,
                                      puedeRegistrarGastos:
                                          puedeRegistrarGastos,
                                    ),
                                  );
                                } else {
                                  await provider.actualizarEmpleado(
                                    existing.copyWith(
                                      nombre: nombreCtrl.text.trim(),
                                      puesto: selectedPuesto,
                                      cuadrilla: selectedCuadrilla,
                                      obraId: selectedObraId,
                                      fotoBase64: fotoBase64,
                                      direccion: direccionCtrl.text.trim(),
                                      telefono: telefonoCtrl.text.trim(),
                                      jornada: selectedTurno,
                                      numeroImss: imssCtrl.text.trim(),
                                      vacacionesDisponibles: vac,
                                      permisosResumen:
                                          permisosCtrl.text.trim(),
                                      contactoEmergenciaNombre:
                                          emergNombreCtrl.text.trim(),
                                      contactoEmergenciaTelefono:
                                          emergTelCtrl.text.trim(),
                                      salarioDiario: salDia,
                                      pagoSemanal: pagSem,
                                      diasLaborablesSemana: diasSemana,
                                      puedeRegistrarGastos:
                                          puedeRegistrarGastos,
                                    ),
                                  );
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              } finally {
                                if (ctx.mounted) {
                                  setModalState(() => saving = false);
                                }
                              }
                            },
                      child:
                          Text(saving ? 'Guardando…' : 'Guardar expediente RH'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nombreCtrl.dispose();
    direccionCtrl.dispose();
    telefonoCtrl.dispose();
    imssCtrl.dispose();
    vacCtrl.dispose();
    salarioDiarioCtrl.dispose();
    pagoSemanalCtrl.dispose();
    permisosCtrl.dispose();
    emergNombreCtrl.dispose();
    emergTelCtrl.dispose();
  }

  Future<void> _openQuickReassignObra(
    BuildContext context,
    EmpleadoModel emp,
  ) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;
    if (obras.isEmpty) return;

    String targetObraId = obras.any((o) => o.id == emp.obraId)
        ? emp.obraId
        : obras.first.id;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Cambiar obra · ${emp.nombre}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: DropdownButtonFormField<String>(
            initialValue: targetObraId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Obra asignada'),
            items: obras
                .map(
                  (o) => DropdownMenuItem(
                    value: o.id,
                    child: Text(o.nombre, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setDialogState(() => targetObraId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      await provider.actualizarEmpleado(
                        emp.copyWith(obraId: targetObraId),
                      );
                      if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                    },
              child: Text(saving ? 'Guardando…' : 'Cambiar'),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------- CRUD: CATÁLOGOS DE OPERACIÓN --------------------

  Future<void> _openStringCatalogDialog({
    required String title,
    required String fieldLabel,
    String? initialValue,
    required Future<void> Function(String newValue) onSave,
  }) async {
    final ctrl = TextEditingController(text: initialValue ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: fieldLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final value = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && value.isNotEmpty) {
      await onSave(value);
    }
  }

  Future<void> _openTurnoDialog({TurnoCatalogoModel? existing}) async {
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final diasCtrl =
        TextEditingController(text: existing?.dias ?? 'Lunes a Sábado');
    String horaEntrada = existing?.horaEntrada ?? '08:00';
    String horaSalida = existing?.horaSalida ?? '17:00';

    Future<String?> pickTimeStr(BuildContext ctx, String current) async {
      final parts = current.split(':');
      final picked = await showTimePicker(
        context: ctx,
        initialTime: TimeOfDay(
          hour: int.tryParse(parts.isNotEmpty ? parts[0] : '8') ?? 8,
          minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
        ),
      );
      if (picked == null) return null;
      return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Nuevo Turno Oficial' : 'Editar Turno',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del turno (ej. Matutino)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: diasCtrl,
                decoration: const InputDecoration(
                  labelText: 'Días (ej. Lunes a Sábado)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final res = await pickTimeStr(ctx, horaEntrada);
                        if (res != null) {
                          setModalState(() => horaEntrada = res);
                        }
                      },
                      icon: const Icon(Icons.wb_sunny_outlined, size: 16),
                      label: Text('Ent: $horaEntrada'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final res = await pickTimeStr(ctx, horaSalida);
                        if (res != null) {
                          setModalState(() => horaSalida = res);
                        }
                      },
                      icon: const Icon(Icons.nights_stay_outlined, size: 16),
                      label: Text('Sal: $horaSalida'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && nombreCtrl.text.trim().isNotEmpty && mounted) {
      final provider = context.read<AppProvider>();
      final current = provider.catalogos;
      final item = TurnoCatalogoModel(
        id: existing?.id ?? 'turno_${DateTime.now().millisecondsSinceEpoch}',
        nombre: nombreCtrl.text.trim(),
        dias: diasCtrl.text.trim().isEmpty
            ? 'Lunes a Sábado'
            : diasCtrl.text.trim(),
        horaEntrada: horaEntrada,
        horaSalida: horaSalida,
      );
      final updatedList = existing == null
          ? [...current.turnos, item]
          : current.turnos.map((t) => t.id == existing.id ? item : t).toList();
      await provider.guardarCatalogosOperacion(
        current.copyWith(turnos: updatedList),
      );
    }

    nombreCtrl.dispose();
    diasCtrl.dispose();
  }

  Future<void> _openObraDialog({ObraModel? existing}) async {
    final provider = context.read<AppProvider>();
    final cat = provider.catalogos;
    final idCtrl = TextEditingController(
      text: existing?.id ?? 'obra_0${provider.obras.length + 1}',
    );
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final tolAntesCtrl = TextEditingController(
      text: (existing?.toleranciaAntesMinutos ?? 15).toString(),
    );
    final tolDespuesCtrl = TextEditingController(
      text: (existing?.toleranciaDespuesMinutos ?? 10).toString(),
    );
    double lat = existing?.latitud ?? 20.5881;
    double lng = existing?.longitud ?? -100.3899;
    double radio = existing?.radioMetros ?? 100;
    final matchedTurno = existing != null
        ? cat.findTurnoByHorario(existing.horaEntrada, existing.horaSalida)
        : null;
    String selectedTurnoId = matchedTurno?.id ??
        (cat.turnos.isNotEmpty ? cat.turnos.first.id : '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Nueva Obra' : 'Editar Obra',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (existing == null) ...[
                    TextField(
                      controller: idCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ID de obra (ej. obra_02)',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: nombreCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Nombre de la obra'),
                  ),
                  const SizedBox(height: 10),
                  if (cat.turnos.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue:
                          cat.turnos.any((t) => t.id == selectedTurnoId)
                              ? selectedTurnoId
                              : cat.turnos.first.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Turno oficial de obra',
                      ),
                      items: cat.turnos
                          .map(
                            (t) => DropdownMenuItem(
                              value: t.id,
                              child: Text(
                                t.etiqueta,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => selectedTurnoId = v);
                        }
                      },
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tolAntesCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Antes (min)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: tolDespuesCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Después / Late (min)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GeofenceMapPicker(
                    height: 175,
                    latitude: lat,
                    longitude: lng,
                    radiusMeters: radio,
                    onLocationSelected: (newLat, newLng) {
                      setModalState(() {
                        lat = newLat;
                        lng = newLng;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Radio:'),
                      Expanded(
                        child: Slider(
                          value: radio.clamp(30.0, 500.0),
                          min: 30,
                          max: 500,
                          divisions: 47,
                          onChanged: (v) => setModalState(() => radio = v),
                        ),
                      ),
                      Text('${radio.round()} m'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && nombreCtrl.text.trim().isNotEmpty && mounted) {
      final turnoObj = cat.turnos.firstWhere(
        (t) => t.id == selectedTurnoId,
        orElse: () => CatalogosOperacionModel.defaults.turnos.first,
      );
      final obra = ObraModel(
        id: existing?.id ??
            (idCtrl.text.trim().isEmpty
                ? 'obra_${DateTime.now().millisecondsSinceEpoch}'
                : idCtrl.text.trim()),
        nombre: nombreCtrl.text.trim(),
        latitud: lat,
        longitud: lng,
        radioMetros: radio.roundToDouble(),
        horaEntrada: turnoObj.horaEntrada,
        horaSalida: turnoObj.horaSalida,
        toleranciaAntesMinutos:
            (int.tryParse(tolAntesCtrl.text.trim()) ?? 15).clamp(0, 180),
        toleranciaDespuesMinutos:
            (int.tryParse(tolDespuesCtrl.text.trim()) ?? 10).clamp(0, 180),
      );
      await provider.guardarObra(obra);
    }

    idCtrl.dispose();
    nombreCtrl.dispose();
    tolAntesCtrl.dispose();
    tolDespuesCtrl.dispose();
  }

  Future<bool> _confirmDelete(String label) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Confirmar eliminación',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text('¿Deseas eliminar "$label" del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.redDanger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final cat = provider.catalogos;

    return Scaffold(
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
          'Recursos Humanos (RH)',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          if (_sectionIndex == 0)
            IconButton(
              tooltip: 'Agregar empleado RH',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () => _openRhEditor(context),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SmoothSegmentedControl(
              selectedIndex: _sectionIndex,
              onChanged: (v) => setState(() => _sectionIndex = v),
              items: const [
                SmoothSegmentItem(
                  label: 'Expedientes',
                  icon: Icons.badge_outlined,
                ),
                SmoothSegmentItem(
                  label: 'Catálogos',
                  icon: Icons.tune_rounded,
                ),
              ],
            ),
          ),
          Expanded(
            child: SmoothContentSwitcher(
              child: _sectionIndex == 0
                  ? _buildExpedientesTab(provider)
                  : _buildCatalogosTab(provider, cat),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpedientesTab(AppProvider provider) {
    final q = _query.trim().toLowerCase();
    final cuadrillaSet = <String>{
      ...provider.catalogos.cuadrillas,
      ...provider.empleados
          .map((e) => e.cuadrilla.trim())
          .where((c) => c.isNotEmpty),
    };
    final cuadrillaOpts = cuadrillaSet.toList()..sort();

    final list = provider.empleados.where((e) {
      if (_obraFilter != 'ALL' && e.obraId != _obraFilter) return false;
      if (_cuadrillaFilter != 'ALL' && e.cuadrilla.trim() != _cuadrillaFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.nombre.toLowerCase().contains(q) ||
          e.puesto.toLowerCase().contains(q) ||
          e.cuadrilla.toLowerCase().contains(q) ||
          (e.numeroImss ?? '').toLowerCase().contains(q);
    }).toList();

    final bool useGroupedPrefilter =
        q.isEmpty && _obraFilter == 'ALL' && _cuadrillaFilter == 'ALL';

    Widget buildWorkerCard(EmpleadoModel emp) {
      final obra = provider.getObraById(emp.obraId);
      return BsCard(
        bodyPadding: const EdgeInsets.all(14),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (emp.fotoBase64 != null && emp.fotoBase64!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      base64Decode(emp.fotoBase64!),
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.wellBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      emp.iniciales,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        emp.nombre,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${emp.puesto} · ${emp.cuadrilla} · ${obra?.nombre ?? emp.obraId}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (emp.tieneDispositivoVinculado)
                  IconButton(
                    tooltip: 'Desvincular celular personal',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.phonelink_erase_rounded,
                      size: 19,
                      color: AppTheme.bsDanger,
                    ),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text(
                            'Desvincular celular',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          content: Text(
                            '¿Desvincular el teléfono personal de ${emp.nombre}?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.bsDanger,
                              ),
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text('Desvincular'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && mounted) {
                        await provider.desvincularDispositivoEmpleado(emp);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppTheme.bsSuccess,
                              content: Text(
                                'Celular desvinculado de ${emp.nombre}.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                IconButton(
                  tooltip: 'Cambiar obra',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                  onPressed: () => _openQuickReassignObra(context, emp),
                ),
                IconButton(
                  tooltip: 'Editar expediente RH',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  onPressed: () => _openRhEditor(context, existing: emp),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (emp.pagoSemanalEfectivo > 0)
                  BsBadge(
                    text: '\$${emp.pagoSemanalEfectivo.toStringAsFixed(0)}/sem',
                    variant: BsVariant.success,
                  ),
                if (emp.puedeRegistrarGastos)
                  const BsBadge(
                    text: 'Comisión gastos',
                    variant: BsVariant.info,
                  ),
                if (emp.tieneDispositivoVinculado)
                  const BsBadge(
                    text: 'Celular personal',
                    variant: BsVariant.success,
                    icon: Icons.phonelink_lock_rounded,
                  ),
                if ((emp.jornada ?? '').isNotEmpty)
                  BsBadge(
                    text: emp.jornada!,
                    variant: BsVariant.secondary,
                  ),
                if ((emp.numeroImss ?? '').isNotEmpty)
                  BsBadge(
                    text: 'IMSS: ${emp.numeroImss}',
                    variant: BsVariant.secondary,
                  ),
              ],
            ),
            if ((emp.direccion ?? '').isNotEmpty ||
                (emp.contactoEmergenciaNombre ?? '').isNotEmpty ||
                (emp.permisosResumen ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 8),
              if ((emp.direccion ?? '').isNotEmpty)
                Text(
                  'Dirección: ${emp.direccion}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              if ((emp.contactoEmergenciaNombre ?? '').isNotEmpty)
                Text(
                  'Emergencia: ${emp.contactoEmergenciaNombre} (${emp.contactoEmergenciaTelefono ?? ''})',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              if ((emp.permisosResumen ?? '').isNotEmpty)
                Text(
                  'Permisos: ${emp.permisosResumen}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
            ],
          ],
        ),
      );
    }

    // Build Obra -> Cuadrilla nested structure for default pre-filter view
    final Map<String, Map<String, List<EmpleadoModel>>> grouped = {};
    if (useGroupedPrefilter) {
      for (final emp in list) {
        final obraName = provider.getObraById(emp.obraId)?.nombre ?? emp.obraId;
        final cuadName =
            emp.cuadrilla.trim().isEmpty ? 'Sin cuadrilla' : emp.cuadrilla.trim();
        grouped
            .putIfAbsent(obraName, () => {})
            .putIfAbsent(cuadName, () => [])
            .add(emp);
      }
    }

    return Column(
      key: const ValueKey('rh_expedientes'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Buscar por nombre, puesto, cuadrilla o IMSS…',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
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
                    ...provider.obras.map(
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
                child: DropdownButtonFormField<String>(
                  initialValue: cuadrillaOpts.contains(_cuadrillaFilter)
                      ? _cuadrillaFilter
                      : 'ALL',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cuadrilla',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'ALL',
                      child: Text('Todas las cuadrillas'),
                    ),
                    ...cuadrillaOpts.map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _cuadrillaFilter = v);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    'Sin colaboradores que coincidan con el filtro.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                )
              : useGroupedPrefilter
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        for (final obraEntry in grouped.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppTheme.bsAccent,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    obraEntry.key,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                BsBadge(
                                  text:
                                      '${obraEntry.value.values.fold<int>(0, (acc, l) => acc + l.length)}',
                                  variant: BsVariant.secondary,
                                ),
                              ],
                            ),
                          ),
                          for (final cuadEntry in obraEntry.value.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 4, 0, 6),
                              child: Text(
                                '• ${cuadEntry.key} (${cuadEntry.value.length})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textSecondary,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            for (final emp in cuadEntry.value)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 12,
                                  bottom: 8,
                                ),
                                child: buildWorkerCard(emp),
                              ),
                          ],
                        ],
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          buildWorkerCard(list[index]),
                    ),
        ),
      ],
    );
  }

  Widget _buildCatalogosTab(
    AppProvider provider,
    CatalogosOperacionModel cat,
  ) {
    return Column(
      key: const ValueKey('rh_catalogos'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: SmoothSegmentedControl(
            selectedIndex: _catalogTab,
            onChanged: (v) => setState(() => _catalogTab = v),
            items: const [
              SmoothSegmentItem(label: 'Turnos'),
              SmoothSegmentItem(label: 'Puestos'),
              SmoothSegmentItem(label: 'Cuadrillas'),
              SmoothSegmentItem(label: 'Obras'),
            ],
          ),
        ),
        Expanded(
          child: SmoothContentSwitcher(
            child: _catalogTab == 0
                ? _buildTurnosList(provider, cat)
                : _catalogTab == 1
                    ? _buildSimpleStringList(
                        keyValue: 'cat_puestos',
                        title: 'Puestos autorizados',
                        emptyLabel: 'Agrega los puestos oficiales de tu obra.',
                        items: cat.puestos,
                        onAdd: () => _openStringCatalogDialog(
                          title: 'Nuevo puesto',
                          fieldLabel: 'Nombre del puesto',
                          onSave: (val) async {
                            if (cat.puestos.contains(val)) return;
                            await provider.guardarCatalogosOperacion(
                              cat.copyWith(puestos: [...cat.puestos, val]),
                            );
                          },
                        ),
                        onEdit: (idx, current) => _openStringCatalogDialog(
                          title: 'Editar puesto',
                          fieldLabel: 'Nombre del puesto',
                          initialValue: current,
                          onSave: (val) async {
                            final next = [...cat.puestos];
                            next[idx] = val;
                            await provider.guardarCatalogosOperacion(
                              cat.copyWith(puestos: next),
                            );
                          },
                        ),
                        onDelete: (idx, current) async {
                          if (cat.puestos.length <= 1) return;
                          if (!await _confirmDelete(current)) return;
                          final next = [...cat.puestos]..removeAt(idx);
                          await provider.guardarCatalogosOperacion(
                            cat.copyWith(puestos: next),
                          );
                        },
                      )
                    : _catalogTab == 2
                        ? _buildSimpleStringList(
                            keyValue: 'cat_cuadrillas',
                            title: 'Cuadrillas oficiales',
                            emptyLabel:
                                'Define las cuadrillas para evitar errores de captura.',
                            items: cat.cuadrillas,
                            onAdd: () => _openStringCatalogDialog(
                              title: 'Nueva cuadrilla',
                              fieldLabel: 'Nombre de cuadrilla',
                              onSave: (val) async {
                                if (cat.cuadrillas.contains(val)) return;
                                await provider.guardarCatalogosOperacion(
                                  cat.copyWith(
                                    cuadrillas: [...cat.cuadrillas, val],
                                  ),
                                );
                              },
                            ),
                            onEdit: (idx, current) => _openStringCatalogDialog(
                              title: 'Editar cuadrilla',
                              fieldLabel: 'Nombre de cuadrilla',
                              initialValue: current,
                              onSave: (val) async {
                                final next = [...cat.cuadrillas];
                                next[idx] = val;
                                await provider.guardarCatalogosOperacion(
                                  cat.copyWith(cuadrillas: next),
                                );
                              },
                            ),
                            onDelete: (idx, current) async {
                              if (cat.cuadrillas.length <= 1) return;
                              if (!await _confirmDelete(current)) return;
                              final next = [...cat.cuadrillas]..removeAt(idx);
                              await provider.guardarCatalogosOperacion(
                                cat.copyWith(cuadrillas: next),
                              );
                            },
                          )
                        : _buildObrasCatalogList(provider),
          ),
        ),
      ],
    );
  }

  Widget _buildTurnosList(AppProvider provider, CatalogosOperacionModel cat) {
    return ListView(
      key: const ValueKey('cat_turnos'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ElevatedButton.icon(
          onPressed: () => _openTurnoDialog(),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Nuevo turno oficial'),
        ),
        const SizedBox(height: 10),
        for (final turno in cat.turnos) ...[
          BsCard(
            bodyPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            body: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        turno.nombre,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${turno.dias} · ${turno.horaEntrada}–${turno.horaSalida}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Editar turno',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _openTurnoDialog(existing: turno),
                ),
                if (cat.turnos.length > 1)
                  IconButton(
                    tooltip: 'Eliminar turno',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppTheme.redDanger,
                    ),
                    onPressed: () async {
                      if (!await _confirmDelete(turno.nombre)) return;
                      await provider.guardarCatalogosOperacion(
                        cat.copyWith(
                          turnos: cat.turnos
                              .where((t) => t.id != turno.id)
                              .toList(),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildSimpleStringList({
    required String keyValue,
    required String title,
    required String emptyLabel,
    required List<String> items,
    required VoidCallback onAdd,
    required void Function(int idx, String current) onEdit,
    required Future<void> Function(int idx, String current) onDelete,
  }) {
    return ListView(
      key: ValueKey(keyValue),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ElevatedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text('Agregar a $title'),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Text(emptyLabel, style: TextStyle(color: AppTheme.textSecondary)),
        for (int i = 0; i < items.length; i++) ...[
          BsCard(
            bodyPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            body: Row(
              children: [
                Expanded(
                  child: Text(
                    items[i],
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => onEdit(i, items[i]),
                ),
                if (items.length > 1)
                  IconButton(
                    tooltip: 'Eliminar',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppTheme.redDanger,
                    ),
                    onPressed: () => onDelete(i, items[i]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildObrasCatalogList(AppProvider provider) {
    return ListView(
      key: const ValueKey('cat_obras'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ElevatedButton.icon(
          onPressed: () => _openObraDialog(),
          icon: const Icon(Icons.add_business_rounded, size: 18),
          label: const Text('Nueva obra'),
        ),
        const SizedBox(height: 10),
        for (final obra in provider.obras) ...[
          BsCard(
            bodyPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            body: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        obra.nombre,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${obra.horaEntrada}–${obra.horaSalida} · Radio ${obra.radioMetros.round()} m',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Editar obra',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _openObraDialog(existing: obra),
                ),
                if (provider.obras.length > 1)
                  IconButton(
                    tooltip: 'Eliminar obra',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppTheme.redDanger,
                    ),
                    onPressed: () async {
                      if (!await _confirmDelete(obra.nombre)) return;
                      await provider.eliminarObra(obra.id);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
