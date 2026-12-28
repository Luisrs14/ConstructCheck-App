import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/attendance_status_board.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/network_status_badge.dart';
import '../widgets/smooth_segmented_control.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  static const String _webDashboardUrl = 'https://constructcheck-uvm.web.app';

  int _activeTab = 0; // 0 = Asistencias, 1 = Empleados, 2 = Obras
  int _tabDirection = 1;

  String _selectedObraFilter = 'TODAS';
  DateTime _selectedDate = DateTime.now();
  bool _onlyPendingAuditoria = false;

  void _switchTab(int idx) {
    if (idx == _activeTab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tabDirection = idx > _activeTab ? 1 : -1;
      _activeTab = idx;
    });
  }

  Future<void> _sincronizarManual() async {
    final res = await context.read<AppProvider>().sincronizarAhora();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            res.success ? AppTheme.greenSuccess : AppTheme.orangeAction,
        content: Text(res.message),
      ),
    );
  }

  Future<void> _abrirPortalWeb() async {
    final uri = Uri.parse(_webDashboardUrl);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      await Clipboard.setData(const ClipboardData(text: _webDashboardUrl));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.orangeAction,
          content: Text(
            'No se pudo abrir el navegador. Enlace copiado al portapapeles.',
          ),
        ),
      );
    }
  }

  Future<void> _compartirPorWhatsApp() async {
    const message =
        'Hola, te comparto el enlace al Portal Web Analítico de ConstructCheck (acceso Admin / Dev): $_webDashboardUrl';
    final whatsappUri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(message)}',
    );
    final launched = await launchUrl(
      whatsappUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      await Clipboard.setData(const ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.orangeAction,
          content: Text(
            'WhatsApp no disponible en este dispositivo. Mensaje copiado al portapapeles.',
          ),
        ),
      );
    }
  }

  Future<void> _copiarEnlaceWeb() async {
    await Clipboard.setData(const ClipboardData(text: _webDashboardUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.greenSuccess,
        content: Text('Enlace del Portal Web copiado al portapapeles.'),
      ),
    );
  }

  Future<void> _volverAKiosco() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) context.go('/');
  }

  // -------------------- ASISTENCIA: UPDATE (AUDITED) --------------------

  Future<void> _showEditAsistenciaDialog(AsistenciaModel item) async {
    final motivoCtrl = TextEditingController(text: item.motivoAuditoria ?? '');
    String selectedTipo = item.tipo;
    DateTime selectedTimestamp = item.timestamp;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final dateFmt = DateFormat('dd/MM/yyyy');
            final timeFmt = DateFormat('HH:mm');
            return AlertDialog(
              title: const Text(
                'Editar Asistencia (Auditado)',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        item.empleadoNombre,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyPrimary,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'ENTRADA',
                            label: Text('ENTRADA'),
                            icon: Icon(Icons.login_rounded),
                          ),
                          ButtonSegment(
                            value: 'SALIDA',
                            label: Text('SALIDA'),
                            icon: Icon(Icons.logout_rounded),
                          ),
                        ],
                        selected: {selectedTipo},
                        onSelectionChanged: (set) {
                          setModalState(() => selectedTipo = set.first);
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: ctx,
                                  initialDate: selectedTimestamp,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(2030),
                                );
                                if (d != null) {
                                  setModalState(() {
                                    selectedTimestamp = DateTime(
                                      d.year,
                                      d.month,
                                      d.day,
                                      selectedTimestamp.hour,
                                      selectedTimestamp.minute,
                                    );
                                  });
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(dateFmt.format(selectedTimestamp)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () async {
                                final t = await showTimePicker(
                                  context: ctx,
                                  initialTime: TimeOfDay.fromDateTime(
                                    selectedTimestamp,
                                  ),
                                );
                                if (t != null) {
                                  setModalState(() {
                                    selectedTimestamp = DateTime(
                                      selectedTimestamp.year,
                                      selectedTimestamp.month,
                                      selectedTimestamp.day,
                                      t.hour,
                                      t.minute,
                                    );
                                  });
                                }
                              },
                              icon: const Icon(Icons.access_time, size: 16),
                              label: Text(timeFmt.format(selectedTimestamp)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: motivoCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de auditoría *',
                          hintText:
                              'Ej. Corrección de hora por fallo de conectividad en turno matutino',
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 5) {
                            return 'Obligatorio: ingresa un motivo de auditoría (mín. 5 caracteres).';
                          }
                          return null;
                        },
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
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(120, 46),
                    backgroundColor: AppTheme.orangeAction,
                  ),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(dialogCtx).pop(true);
                    }
                  },
                  child: const Text('Guardar Cambio'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      await context.read<AppProvider>().actualizarAsistenciaConAuditoria(
            asistencia: item,
            nuevoTipo: selectedTipo,
            nuevoTimestamp: selectedTimestamp,
            motivoAuditoria: motivoCtrl.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.greenSuccess,
            content: Text('Registro actualizado con traza de auditoría.'),
          ),
        );
      }
    }
    motivoCtrl.dispose();
  }

  Future<void> _resolverAuditoria(
    AsistenciaModel item, {
    required bool aprobar,
  }) async {
    final motivoCtrl = TextEditingController(
      text: aprobar
          ? 'Identidad verificada visualmente por Admin'
          : 'Registro rechazado tras revisión de evidencia',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          aprobar
              ? 'Aprobar Registro Excepcional'
              : 'Rechazar Registro Excepcional',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${item.empleadoNombre} • ${item.tipo}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.navyPrimary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: motivoCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Nota de auditoría *',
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
              minimumSize: const Size(110, 44),
              backgroundColor:
                  aprobar ? AppTheme.greenSuccess : AppTheme.redDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(aprobar ? 'Aprobar' : 'Rechazar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AppProvider>().resolverAuditoriaExcepcion(
            asistencia: item,
            aprobar: aprobar,
            motivoAuditoria: motivoCtrl.text.trim().isEmpty
                ? (aprobar ? 'Aprobado por Admin' : 'Rechazado por Admin')
                : motivoCtrl.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                aprobar ? AppTheme.greenSuccess : AppTheme.redDanger,
            content: Text(
              aprobar
                  ? 'Registro excepcional APROBADO en auditoría.'
                  : 'Registro excepcional RECHAZADO en auditoría.',
            ),
          ),
        );
      }
    }
    motivoCtrl.dispose();
  }

  Future<void> _confirmDeleteAsistencia(AsistenciaModel item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Eliminar Registro de Asistencia',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          '¿Deseas eliminar permanentemente el registro de ${item.tipo} de ${item.empleadoNombre}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(110, 46),
              backgroundColor: AppTheme.redDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await context.read<AppProvider>().eliminarAsistencia(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.redDanger,
            content: Text('Registro de asistencia eliminado de Firestore.'),
          ),
        );
      }
    }
  }

  // -------------------- EMPLEADOS: CREATE / UPDATE / DELETE --------------------

  Future<void> _showEmpleadoFormDialog({EmpleadoModel? existing}) async {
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
    String selectedPuesto = existing?.puesto.isNotEmpty == true
        ? existing!.puesto
        : (puestoOpts.isNotEmpty ? puestoOpts.first : 'Oficial Albañil');
    String selectedCuadrilla = existing?.cuadrilla.isNotEmpty == true
        ? existing!.cuadrilla
        : (cuadrillaOpts.isNotEmpty ? cuadrillaOpts.first : 'Cuadrilla A');
    String selectedTurno = existing?.jornada?.trim().isNotEmpty == true
        ? existing!.jornada!.trim()
        : (turnoOpts.isNotEmpty ? turnoOpts.first : '');
    String selectedObraId = existing?.obraId ??
        (obras.isNotEmpty ? obras.first.id : ObraModel.defaultObra.id);
    if (!obras.any((o) => o.id == selectedObraId) && obras.isNotEmpty) {
      selectedObraId = obras.first.id;
    }

    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => AlertDialog(
            title: Text(
              existing == null ? 'Alta de Empleado' : 'Editar Empleado',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nombreCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nombre completo',
                      ),
                      validator: (v) => (v == null || v.trim().length < 3)
                          ? 'Requerido'
                          : null,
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
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedPuesto = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCuadrilla,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Cuadrilla'),
                      items: cuadrillaOpts
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedCuadrilla = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedObraId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Obra asignada',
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
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedObraId = val);
                        }
                      },
                    ),
                    if (turnoOpts.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedTurno,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Turno oficial',
                        ),
                        items: turnoOpts
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => selectedTurno = val);
                          }
                        },
                      ),
                    ],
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
                style: FilledButton.styleFrom(
                  minimumSize: const Size(110, 46),
                  backgroundColor: AppTheme.greenSuccess,
                ),
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.of(dialogCtx).pop(true);
                  }
                },
                child: const Text('Guardar'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      if (existing == null) {
        final created = await provider.crearEmpleado(
          nombre: nombreCtrl.text,
          puesto: selectedPuesto,
          cuadrilla: selectedCuadrilla,
          obraId: selectedObraId,
        );
        if (selectedTurno.isNotEmpty) {
          await provider.actualizarEmpleado(
            created.copyWith(jornada: selectedTurno),
          );
        }
      } else {
        await provider.actualizarEmpleado(
          existing.copyWith(
            nombre: nombreCtrl.text.trim(),
            puesto: selectedPuesto,
            cuadrilla: selectedCuadrilla,
            obraId: selectedObraId,
            jornada: selectedTurno.isEmpty ? existing.jornada : selectedTurno,
          ),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.greenSuccess,
            content: Text(
              existing == null
                  ? 'Empleado creado en Firestore.'
                  : 'Empleado actualizado en Firestore.',
            ),
          ),
        );
      }
    }

    nombreCtrl.dispose();
  }

  Future<void> _enrolarRostroEmpleado(EmpleadoModel emp) async {
    final result = await showModalBottomSheet<FaceCaptureResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FaceEnrollmentSheet(workerName: emp.nombre),
    );

    if (result != null && mounted) {
      await context.read<AppProvider>().actualizarEmpleado(
            emp.copyWith(
              perfilFacialRegistrado: true,
              fotoBase64: result.photoBase64 ?? emp.fotoBase64,
              faceDescriptor: result.faceDescriptor,
              faceTemplates: result.faceTemplates,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.greenSuccess,
            content: Text('Biometría facial actualizada para ${emp.nombre}.'),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteEmpleado(EmpleadoModel emp) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Dar de Baja y Eliminar Empleado',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          '¿Confirmas eliminar a "${emp.nombre}" (${emp.puesto}) de Firestore?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(110, 46),
              backgroundColor: AppTheme.redDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await context.read<AppProvider>().eliminarEmpleado(emp.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.redDanger,
            content: Text('Empleado eliminado de Firestore.'),
          ),
        );
      }
    }
  }

  // -------------------- OBRAS: CREATE / UPDATE --------------------

  Future<void> _showObraFormDialog({ObraModel? existing}) async {
    final provider = context.read<AppProvider>();
    final idCtrl = TextEditingController(
      text: existing?.id ?? 'obra_0${provider.obras.length + 1}',
    );
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final latCtrl = TextEditingController(
      text: (existing?.latitud ?? 20.5881).toString(),
    );
    final lngCtrl = TextEditingController(
      text: (existing?.longitud ?? -100.3899).toString(),
    );
    final radioCtrl = TextEditingController(
      text: (existing?.radioMetros ?? 100).round().toString(),
    );
    final entradaCtrl =
        TextEditingController(text: existing?.horaEntrada ?? '08:00');
    final salidaCtrl =
        TextEditingController(text: existing?.horaSalida ?? '17:00');
    final tolAntesCtrl = TextEditingController(
      text: (existing?.toleranciaAntesMinutos ?? 15).toString(),
    );
    final tolDespuesCtrl = TextEditingController(
      text: (existing?.toleranciaDespuesMinutos ?? 10).toString(),
    );
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Nueva Obra' : 'Editar Obra (${existing.id})',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (existing == null) ...[
                      TextFormField(
                        controller: idCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ID de Obra (ej. obra_02)',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      controller: nombreCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Nombre Obra'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 10),
                    GeofenceMapPicker(
                      height: 190,
                      latitude: double.tryParse(latCtrl.text.trim()) ??
                          (existing?.latitud ?? 20.5881),
                      longitude: double.tryParse(lngCtrl.text.trim()) ??
                          (existing?.longitud ?? -100.3899),
                      radiusMeters: (double.tryParse(radioCtrl.text.trim()) ??
                              (existing?.radioMetros ?? 100))
                          .clamp(30.0, 1000.0),
                      onLocationSelected: (lat, lng) {
                        setModalState(() {
                          latCtrl.text = lat.toStringAsFixed(6);
                          lngCtrl.text = lng.toStringAsFixed(6);
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: latCtrl,
                            onChanged: (_) => setModalState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration:
                                const InputDecoration(labelText: 'Latitud'),
                            validator: (v) => double.tryParse(v ?? '') == null
                                ? 'Inválido'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: lngCtrl,
                            onChanged: (_) => setModalState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration:
                                const InputDecoration(labelText: 'Longitud'),
                            validator: (v) => double.tryParse(v ?? '') == null
                                ? 'Inválido'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: radioCtrl,
                      onChanged: (_) => setModalState(() {}),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Radio Geocerca (m)',
                      ),
                      validator: (v) =>
                          double.tryParse(v ?? '') == null ? 'Inválido' : null,
                    ),
                    const SizedBox(height: 10),
                    if (provider.catalogos.turnos.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: provider.catalogos
                            .findTurnoByHorario(
                              entradaCtrl.text.trim(),
                              salidaCtrl.text.trim(),
                            )
                            ?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Turno oficial (catálogo RH)',
                        ),
                        hint: const Text('Seleccionar turno oficial…'),
                        items: provider.catalogos.turnos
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
                        onChanged: (val) {
                          if (val == null) return;
                          final found = provider.catalogos.turnos
                              .where((t) => t.id == val)
                              .firstOrNull;
                          if (found != null) {
                            setModalState(() {
                              entradaCtrl.text = found.horaEntrada;
                              salidaCtrl.text = found.horaSalida;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: entradaCtrl,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'Entrada (HH:mm)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: salidaCtrl,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'Salida (HH:mm)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: tolAntesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Antes (min)',
                              helperText: 'Válido antes',
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              return (n == null || n < 0 || n > 180)
                                  ? '0–180'
                                  : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: tolDespuesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Después / Late (min)',
                              helperText: 'Tolerancia retardo',
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              return (n == null || n < 0 || n > 180)
                                  ? '0–180'
                                  : null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(110, 46),
                backgroundColor: AppTheme.navyPrimary,
              ),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogCtx).pop(true);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final obra = ObraModel(
        id: existing?.id ?? idCtrl.text.trim(),
        nombre: nombreCtrl.text.trim(),
        latitud: double.parse(latCtrl.text.trim()),
        longitud: double.parse(lngCtrl.text.trim()),
        radioMetros: double.parse(radioCtrl.text.trim()).clamp(30.0, 1000.0),
        horaEntrada: entradaCtrl.text.trim().isEmpty
            ? '08:00'
            : entradaCtrl.text.trim(),
        horaSalida: salidaCtrl.text.trim().isEmpty
            ? '17:00'
            : salidaCtrl.text.trim(),
        toleranciaAntesMinutos:
            (int.tryParse(tolAntesCtrl.text.trim()) ?? 15).clamp(0, 180),
        toleranciaDespuesMinutos:
            (int.tryParse(tolDespuesCtrl.text.trim()) ?? 10).clamp(0, 180),
      );

      final bool locationChanged = existing == null ||
          (existing.latitud - obra.latitud).abs() > 0.00001 ||
          (existing.longitud - obra.longitud).abs() > 0.00001 ||
          (existing.radioMetros - obra.radioMetros).abs() > 0.5;

      bool proceed = true;
      if (locationChanged && mounted) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (confirmCtx) => AlertDialog(
            title: const Text(
              'Confirmar ubicación de Check-In',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            content: Text(
              '¿Confirmas aplicar de inmediato la nueva ubicación de "${obra.nombre}"?\n\n'
              '• Coordenadas: ${obra.latitud.toStringAsFixed(6)}, ${obra.longitud.toStringAsFixed(6)}\n'
              '• Radio geocerca: ${obra.radioMetros.round()} m\n'
              '• Horario: ${obra.horaEntrada} – ${obra.horaSalida}\n'
              '• Ventana Check-In: -${obra.toleranciaAntesMinutos} / +${obra.toleranciaDespuesMinutos} min',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(confirmCtx).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(110, 44),
                  backgroundColor: AppTheme.navyPrimary,
                ),
                onPressed: () => Navigator.of(confirmCtx).pop(true),
                child: const Text('Confirmar'),
              ),
            ],
          ),
        );
        proceed = ok == true;
      }

      if (proceed && mounted) {
        await provider.guardarObra(obra);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.greenSuccess,
              content: Text('Ubicación y obra actualizadas en Firestore.'),
            ),
          );
        }
      }
    }

    idCtrl.dispose();
    nombreCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
    radioCtrl.dispose();
    entradaCtrl.dispose();
    salidaCtrl.dispose();
    tolAntesCtrl.dispose();
    tolDespuesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obras = provider.obras;
    final dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');

    final filteredEmpleados = provider.empleados.where((e) {
      return _selectedObraFilter == 'TODAS' || e.obraId == _selectedObraFilter;
    }).toList();

    final filteredAsistencias = provider.asistencias.where((a) {
      return _selectedObraFilter == 'TODAS' || a.obraId == _selectedObraFilter;
    }).toList();

    final pendingAuditItems = filteredAsistencias
        .where((a) => a.pendienteAuditoria)
        .toList();

    final attendanceRows = buildWorkerDayAttendances(
      empleados: filteredEmpleados.where((e) => e.activo).toList(),
      asistencias: filteredAsistencias,
      date: _selectedDate,
      resolveObra: provider.getObraById,
      fallbackObra: provider.activeObra,
    );

    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/admin/asistencias'),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            context.go('/admin');
          },
        ),
        title: Text(
          'Asistencias y Obras',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          if (showOfflineException)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: NetworkStatusBadge(
                  isOnline: provider.isOnline,
                  pendingCount: provider.pendingSyncCount,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Sincronizar',
            onPressed: provider.isSyncing ? null : _sincronizarManual,
            icon: provider.isSyncing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.textPrimary,
                    ),
                  )
                : Icon(Icons.sync_rounded, color: AppTheme.textPrimary),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: _volverAKiosco,
            icon: Icon(Icons.logout_rounded, color: AppTheme.bsDanger),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!keyboardOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      _AdminMetric(
                        label: 'Obras',
                        value: '${obras.length}',
                        color: AppTheme.textPrimary,
                      ),
                      const SizedBox(width: 8),
                      _AdminMetric(
                        label: 'Personal',
                        value: '${provider.empleados.length}',
                        color: AppTheme.bsInfo,
                      ),
                      const SizedBox(width: 8),
                      _AdminMetric(
                        label: 'Hoy',
                        value: '${provider.asistenciasHoyGlobal}',
                        color: AppTheme.bsSuccess,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Compact Web Portal strip (tap strip to open; copy & WhatsApp actions without redundant open button)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _abrirPortalWeb,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.language_rounded,
                                  size: 18,
                                  color: AppTheme.bsAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Portal Web y Excel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copiar enlace',
                          visualDensity: VisualDensity.compact,
                          onPressed: _copiarEnlaceWeb,
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 17,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Compartir por WhatsApp',
                          visualDensity: VisualDensity.compact,
                          onPressed: _compartirPorWhatsApp,
                          icon: Icon(
                            Icons.share_rounded,
                            size: 17,
                            color: AppTheme.bsSuccess,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SmoothSegmentedControl(
              selectedIndex: _activeTab,
              onChanged: _switchTab,
              items: [
                SmoothSegmentItem(
                  label: 'Asistencias',
                  badgeCount: provider.pendingAuditoriaCount,
                ),
                const SmoothSegmentItem(label: 'Empleados'),
                const SmoothSegmentItem(label: 'Obras'),
              ],
            ),
          ),

          Expanded(
            child: SmoothContentSwitcher(
              direction: _tabDirection,
              child: switch (_activeTab) {
                0 => _buildAsistenciasTab(
                    provider: provider,
                    obras: obras,
                    attendanceRows: attendanceRows,
                    pendingAuditItems: pendingAuditItems,
                    dateTimeFmt: dateTimeFmt,
                  ),
                1 => _buildEmpleadosTab(provider, filteredEmpleados),
                _ => _buildObrasTab(provider, obras),
              },
            ),
          ),

          if (keyboardOpen)
            KeyboardSafeActionBar(
              label: 'Cerrar sesión',
              compactLabel: 'Cerrar sesión',
              icon: Icons.logout_rounded,
              destructive: true,
              isKeyboardOpen: true,
              onPressed: _volverAKiosco,
            ),
        ],
      ),
    );
  }

  Widget _buildAsistenciasTab({
    required AppProvider provider,
    required List<ObraModel> obras,
    required List<WorkerDayAttendance> attendanceRows,
    required List<AsistenciaModel> pendingAuditItems,
    required DateFormat dateTimeFmt,
  }) {
    return Column(
      key: const ValueKey('admin_tab_asistencias'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedObraFilter,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Obra',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'TODAS',
                      child: Text('Todas las obras'),
                    ),
                    ...obras.map(
                      (o) => DropdownMenuItem(
                        value: o.id,
                        child: Text(
                          o.nombre,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedObraFilter = val);
                    }
                  },
                ),
              ),
              if (provider.pendingAuditoriaCount > 0 ||
                  _onlyPendingAuditoria) ...[
                const SizedBox(width: 8),
                FilterChip(
                  selected: _onlyPendingAuditoria,
                  selectedColor: AppTheme.bsWarningSoft,
                  label: Text(
                    'Auditar (${provider.pendingAuditoriaCount})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.bsWarning,
                    ),
                  ),
                  onSelected: (v) => setState(() => _onlyPendingAuditoria = v),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _onlyPendingAuditoria
              ? _buildPendingAuditList(provider, pendingAuditItems, dateTimeFmt)
              : AttendanceStatusBoard(
                  selectedDate: _selectedDate,
                  onDateChanged: (d) => setState(() => _selectedDate = d),
                  rows: attendanceRows,
                  showObraName: _selectedObraFilter == 'TODAS',
                  isAdmin: true,
                  onEditRecord: _showEditAsistenciaDialog,
                  onDeleteRecord: _confirmDeleteAsistencia,
                  onResolveAuditoria: (rec, approve) =>
                      _resolverAuditoria(rec, aprobar: approve),
                ),
        ),
      ],
    );
  }

  Widget _buildPendingAuditList(
    AppProvider provider,
    List<AsistenciaModel> items,
    DateFormat dateTimeFmt,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'Sin registros pendientes de auditoría.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        final obra = provider.getObraById(item.obraId);
        return BsCard(
          bodyPadding: const EdgeInsets.all(13),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (item.fotoEvidenciaBase64 != null &&
                      item.fotoEvidenciaBase64!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        base64Decode(item.fotoEvidenciaBase64!),
                        width: 46,
                        height: 46,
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
                          item.empleadoNombre,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '${item.tipo} · ${dateTimeFmt.format(item.timestamp)} · ${obra?.nombre ?? item.obraId}',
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
              if (item.motivoExcepcion != null) ...[
                const SizedBox(height: 6),
                Text(
                  item.motivoExcepcion!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.bsDanger,
                        side: BorderSide(color: AppTheme.bsDangerBorder),
                      ),
                      onPressed: () =>
                          _resolverAuditoria(item, aprobar: false),
                      child: const Text('Rechazar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.bsSuccess,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _resolverAuditoria(item, aprobar: true),
                      child: const Text('Aprobar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmpleadosTab(
    AppProvider provider,
    List<EmpleadoModel> filteredEmpleados,
  ) {
    return Column(
      key: const ValueKey('admin_tab_empleados'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: ElevatedButton.icon(
            onPressed: () => _showEmpleadoFormDialog(),
            icon: const Icon(Icons.person_add_rounded, size: 19),
            label: const Text('Nuevo empleado'),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: filteredEmpleados.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final emp = filteredEmpleados[index];
              final obra = provider.getObraById(emp.obraId);
              return BsCard(
                bodyPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                body: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppTheme.wellBg,
                      child: Text(
                        emp.iniciales,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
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
                            '${emp.puesto} · ${obra?.nombre ?? emp.obraId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Biometría facial',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.face_retouching_natural_rounded,
                        size: 19,
                        color: emp.hasFaceDescriptor
                            ? AppTheme.bsSuccess
                            : AppTheme.bsWarning,
                      ),
                      onPressed: () => _enrolarRostroEmpleado(emp),
                    ),
                    IconButton(
                      tooltip: 'Editar',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: AppTheme.textPrimary,
                      ),
                      onPressed: () => _showEmpleadoFormDialog(existing: emp),
                    ),
                    IconButton(
                      tooltip: 'Eliminar',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppTheme.bsDanger,
                      ),
                      onPressed: () => _confirmDeleteEmpleado(emp),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildObrasTab(AppProvider provider, List<ObraModel> obras) {
    return Column(
      key: const ValueKey('admin_tab_obras'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: ElevatedButton.icon(
            onPressed: () => _showObraFormDialog(),
            icon: const Icon(Icons.add_business_rounded, size: 19),
            label: const Text('Nueva obra'),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: obras.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final obra = obras[index];
              final isSelected = obra.id == provider.activeObra.id;
              return BsCard(
                bodyPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                body: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.bsSuccessSoft
                            : AppTheme.wellBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.location_city_rounded,
                        size: 20,
                        color: isSelected
                            ? AppTheme.bsSuccess
                            : AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            obra.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            '${obra.horaEntrada}–${obra.horaSalida} · ${obra.radioMetros.round()} m',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isSelected)
                      IconButton(
                        tooltip: 'Activar obra',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppTheme.bsSuccess,
                          size: 20,
                        ),
                        onPressed: () {
                          provider.setActiveObra(obra.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Obra activa: ${obra.nombre}'),
                            ),
                          );
                        },
                      ),
                    IconButton(
                      tooltip: 'Editar obra',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.edit_location_alt_outlined,
                        color: AppTheme.textPrimary,
                        size: 20,
                      ),
                      onPressed: () => _showObraFormDialog(existing: obra),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AdminMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _AdminMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
