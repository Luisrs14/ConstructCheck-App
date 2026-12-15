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
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/network_status_badge.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  static const String _webDashboardUrl = 'https://constructcheck-uvm.web.app';

  late final TabController _tabController;

  String _selectedObraFilter = 'TODAS';
  DateTime? _selectedDateFilter;
  bool _onlyPendingAuditoria = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickDateFilter() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateFilter ?? now,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDateFilter = picked);
    }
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
        const SnackBar(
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
        const SnackBar(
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
      const SnackBar(
        backgroundColor: AppTheme.greenSuccess,
        content: Text('Enlace del Portal Web copiado al portapapeles.'),
      ),
    );
  }

  Future<void> _volverAKiosco() async {
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) context.go('/kiosco');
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
                        style: const TextStyle(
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
          const SnackBar(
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
              style: const TextStyle(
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
          const SnackBar(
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
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final puestoCtrl = TextEditingController(text: existing?.puesto ?? '');
    final cuadrillaCtrl =
        TextEditingController(text: existing?.cuadrilla ?? '');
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
                    TextFormField(
                      controller: puestoCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Puesto'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: cuadrillaCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Cuadrilla'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedObraId,
                      decoration: const InputDecoration(
                        labelText: 'Obra asignada',
                      ),
                      items: obras
                          .map(
                            (o) => DropdownMenuItem(
                              value: o.id,
                              child: Text(o.nombre),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedObraId = val);
                        }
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
        await provider.crearEmpleado(
          nombre: nombreCtrl.text,
          puesto: puestoCtrl.text,
          cuadrilla: cuadrillaCtrl.text,
          obraId: selectedObraId,
        );
      } else {
        await provider.actualizarEmpleado(
          existing.copyWith(
            nombre: nombreCtrl.text.trim(),
            puesto: puestoCtrl.text.trim(),
            cuadrilla: cuadrillaCtrl.text.trim(),
            obraId: selectedObraId,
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
    puestoCtrl.dispose();
    cuadrillaCtrl.dispose();
  }

  Future<void> _vincularHuellaEmpleado(EmpleadoModel emp) async {
    final res = await context.read<AppProvider>().vincularHuellaEmpleado(emp);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            res.success ? AppTheme.greenSuccess : AppTheme.orangeAction,
        content: Text(res.message),
      ),
    );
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
          const SnackBar(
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
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          existing == null ? 'Nueva Obra' : 'Editar Obra (${existing.id})',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: SingleChildScrollView(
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
                  decoration: const InputDecoration(labelText: 'Nombre Obra'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Latitud'),
                        validator: (v) =>
                            double.tryParse(v ?? '') == null ? 'Inválido' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration:
                            const InputDecoration(labelText: 'Longitud'),
                        validator: (v) =>
                            double.tryParse(v ?? '') == null ? 'Inválido' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: radioCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Radio Geocerca (m)'),
                  validator: (v) =>
                      double.tryParse(v ?? '') == null ? 'Inválido' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: entradaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Entrada (HH:mm)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: salidaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Salida (HH:mm)',
                        ),
                      ),
                    ),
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
      );
      await provider.guardarObra(obra);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTheme.greenSuccess,
            content: Text('Obra guardada en Firestore.'),
          ),
        );
      }
    }

    idCtrl.dispose();
    nombreCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
    radioCtrl.dispose();
    entradaCtrl.dispose();
    salidaCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obras = provider.obras;
    final dateFmt = DateFormat('dd/MM/yyyy');
    final dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');

    // Filtered asistencias
    final filteredAsistencias = provider.asistencias.where((a) {
      final matchObra =
          _selectedObraFilter == 'TODAS' || a.obraId == _selectedObraFilter;
      final matchDate = _selectedDateFilter == null ||
          (a.timestamp.year == _selectedDateFilter!.year &&
              a.timestamp.month == _selectedDateFilter!.month &&
              a.timestamp.day == _selectedDateFilter!.day);
      final matchPending = !_onlyPendingAuditoria || a.pendienteAuditoria;
      return matchObra && matchDate && matchPending;
    }).toList();

    // Filtered empleados
    final filteredEmpleados = provider.empleados.where((e) {
      return _selectedObraFilter == 'TODAS' || e.obraId == _selectedObraFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Dashboard Multi-Obra — Admin',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900),
            ),
            Text(
              provider.currentIdentity,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sincronizar con Firestore ahora',
            onPressed: provider.isSyncing ? null : _sincronizarManual,
            icon: provider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync_rounded, color: Colors.white),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: NetworkStatusBadge(
              isOnline: provider.isOnline,
              pendingCount: provider.pendingSyncCount,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.fact_check_rounded), text: 'ASISTENCIAS'),
            Tab(icon: Icon(Icons.people_alt_rounded), text: 'EMPLEADOS'),
            Tab(icon: Icon(Icons.apartment_rounded), text: 'OBRAS'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Consolidated Global Metrics Strip + Manual Sync Action
          Container(
            color: AppTheme.navyPrimary.withValues(alpha: 0.06),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    _AdminMetric(
                      label: 'Obras',
                      value: '${obras.length}',
                      color: AppTheme.navyPrimary,
                    ),
                    const SizedBox(width: 8),
                    _AdminMetric(
                      label: 'Empleados',
                      value: '${provider.empleados.length}',
                      color: AppTheme.navyLight,
                    ),
                    const SizedBox(width: 8),
                    _AdminMetric(
                      label: 'Checadas Hoy',
                      value: '${provider.asistenciasHoyGlobal}',
                      color: AppTheme.greenSuccess,
                    ),
                    const SizedBox(width: 8),
                    _AdminMetric(
                      label: 'Pend. Sync',
                      value: '${provider.pendingSyncCount}',
                      color: AppTheme.orangeAction,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Compact Web Portal Link + WhatsApp Share Row
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppTheme.navyPrimary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.language_rounded,
                        size: 20,
                        color: AppTheme.navyPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: _abrirPortalWeb,
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Portal Web de Reportes y Excel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.navyPrimary,
                                ),
                              ),
                              Text(
                                'constructcheck-uvm.web.app',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF2563EB),
                                  decoration: TextDecoration.underline,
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
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Abrir en navegador',
                        visualDensity: VisualDensity.compact,
                        onPressed: _abrirPortalWeb,
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: 19,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _compartirPorWhatsApp,
                        icon: const Icon(Icons.share_rounded, size: 15),
                        label: const Text('WhatsApp'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 44),
                      backgroundColor: Colors.white,
                      foregroundColor: provider.pendingSyncCount > 0
                          ? AppTheme.orangeAction
                          : AppTheme.navyPrimary,
                      side: BorderSide(
                        color: provider.pendingSyncCount > 0
                            ? AppTheme.orangeAction
                            : AppTheme.navyPrimary,
                        width: 1.5,
                      ),
                    ),
                    onPressed: provider.isSyncing ? null : _sincronizarManual,
                    icon: provider.isSyncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 19),
                    label: Text(
                      provider.isSyncing
                          ? 'Sincronizando con Firestore...'
                          : provider.pendingSyncCount > 0
                              ? 'Sincronizar ${provider.pendingSyncCount} pendiente(s) ahora'
                              : 'Sincronizar con Cloud Firestore',
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: ASISTENCIAS (READ + AUDITED UPDATE + DELETE)
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedObraFilter,
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Filtrar por obra',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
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
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: _pickDateFilter,
                            icon: const Icon(Icons.calendar_month, size: 18),
                            label: Text(
                              _selectedDateFilter == null
                                  ? 'Fecha'
                                  : dateFmt.format(_selectedDateFilter!),
                            ),
                          ),
                          if (_selectedDateFilter != null)
                            IconButton(
                              tooltip: 'Mostrar todas las fechas',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () =>
                                  setState(() => _selectedDateFilter = null),
                            ),
                        ],
                      ),
                    ),
                    if (provider.pendingAuditoriaCount > 0 ||
                        _onlyPendingAuditoria)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FilterChip(
                            selected: _onlyPendingAuditoria,
                            selectedColor: AppTheme.orangeSoft,
                            avatar: const Icon(
                              Icons.pending_actions_rounded,
                              size: 17,
                              color: AppTheme.orangeAction,
                            ),
                            label: Text(
                              'Pendientes de Auditoría (${provider.pendingAuditoriaCount})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.orangeAction,
                              ),
                            ),
                            onSelected: (v) =>
                                setState(() => _onlyPendingAuditoria = v),
                          ),
                        ),
                      ),
                    Expanded(
                      child: filteredAsistencias.isEmpty
                          ? const Center(
                              child: Text(
                                'No hay registros con los filtros aplicados.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                              itemCount: filteredAsistencias.length,
                              itemBuilder: (context, index) {
                                final item = filteredAsistencias[index];
                                final obra = provider.getObraById(item.obraId);
                                final accent = item.esEntrada
                                    ? AppTheme.greenSuccess
                                    : AppTheme.orangeAction;

                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: accent,
                                              radius: 18,
                                              child: Icon(
                                                item.esEntrada
                                                    ? Icons.login_rounded
                                                    : Icons.logout_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.empleadoNombre,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${item.tipo} • ${dateTimeFmt.format(item.timestamp)} • ${obra?.nombre ?? item.obraId}',
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppTheme
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Editar con auditoría',
                                              icon: const Icon(
                                                Icons.edit_note_rounded,
                                                color: AppTheme.navyPrimary,
                                              ),
                                              onPressed: () =>
                                                  _showEditAsistenciaDialog(
                                                item,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Eliminar registro',
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: AppTheme.redDanger,
                                              ),
                                              onPressed: () =>
                                                  _confirmDeleteAsistencia(
                                                item,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Dist: ${item.distanciaMetros.toStringAsFixed(1)}m • Facial: ${item.confianzaFacial.toStringAsFixed(1)}% • Sync: ${item.estadoSync}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                        if (item.requiereAuditoria) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: item.pendienteAuditoria
                                                  ? AppTheme.redSoft
                                                  : item.estadoAuditoria ==
                                                          'APROBADO'
                                                      ? AppTheme.greenSoft
                                                      : AppTheme.redSoft,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: item.pendienteAuditoria
                                                    ? AppTheme.redDanger
                                                    : item.estadoAuditoria ==
                                                            'APROBADO'
                                                        ? AppTheme.greenSuccess
                                                        : AppTheme.redDanger,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    if (item.fotoEvidenciaBase64 !=
                                                            null &&
                                                        item.fotoEvidenciaBase64!
                                                            .isNotEmpty)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                          right: 10,
                                                        ),
                                                        child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                          child: Image.memory(
                                                            base64Decode(
                                                              item.fotoEvidenciaBase64!,
                                                            ),
                                                            width: 48,
                                                            height: 48,
                                                            fit: BoxFit.cover,
                                                          ),
                                                        ),
                                                      ),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            'CONTINGENCIA 60s • ${item.estadoAuditoria ?? 'PENDIENTE_AUDITORIA'}',
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight.w900,
                                                              color: item
                                                                      .pendienteAuditoria
                                                                  ? AppTheme
                                                                      .redDanger
                                                                  : item.estadoAuditoria ==
                                                                          'APROBADO'
                                                                      ? AppTheme
                                                                          .greenSuccess
                                                                      : AppTheme
                                                                          .redDanger,
                                                            ),
                                                          ),
                                                          if (item.motivoExcepcion !=
                                                              null)
                                                            Text(
                                                              item.motivoExcepcion!,
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (item.pendienteAuditoria) ...[
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: FilledButton.icon(
                                                          style: FilledButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                AppTheme
                                                                    .greenSuccess,
                                                            minimumSize:
                                                                const Size(
                                                              0,
                                                              38,
                                                            ),
                                                          ),
                                                          onPressed: () =>
                                                              _resolverAuditoria(
                                                            item,
                                                            aprobar: true,
                                                          ),
                                                          icon: const Icon(
                                                            Icons.check_rounded,
                                                            size: 16,
                                                          ),
                                                          label: const Text(
                                                            'Aprobar',
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: FilledButton.icon(
                                                          style: FilledButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                AppTheme
                                                                    .redDanger,
                                                            minimumSize:
                                                                const Size(
                                                              0,
                                                              38,
                                                            ),
                                                          ),
                                                          onPressed: () =>
                                                              _resolverAuditoria(
                                                            item,
                                                            aprobar: false,
                                                          ),
                                                          icon: const Icon(
                                                            Icons.close_rounded,
                                                            size: 16,
                                                          ),
                                                          label: const Text(
                                                            'Rechazar',
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                        if (item.fueEditado) ...[
                                          const SizedBox(height: 6),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: AppTheme.orangeSoft,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'AUDITADO por ${item.editadoPor}: "${item.motivoAuditoria}"'
                                              '${item.fechaEdicion != null ? ' (${dateTimeFmt.format(item.fechaEdicion!)})' : ''}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.orangeAction,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // TAB 2: EMPLEADOS (FULL CRUD)
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.greenSuccess,
                          minimumSize: const Size(double.infinity, 52),
                        ),
                        onPressed: () => _showEmpleadoFormDialog(),
                        icon: const Icon(Icons.person_add_rounded),
                        label: const Text('NUEVO EMPLEADO'),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                        itemCount: filteredEmpleados.length,
                        itemBuilder: (context, index) {
                          final emp = filteredEmpleados[index];
                          final obra = provider.getObraById(emp.obraId);
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.navyPrimary,
                                child: Text(
                                  emp.iniciales,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              title: Text(
                                emp.nombre,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                '${emp.puesto} • ${emp.cuadrilla}\nObra: ${obra?.nombre ?? emp.obraId} • ${emp.hasFaceDescriptor ? 'Rostro OK' : 'Sin rostro'} • ${emp.huellaVinculada ? 'Huella OK' : 'Sin huella'}',
                              ),
                              isThreeLine: true,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Enrolar / Actualizar Rostro',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.face_retouching_natural_rounded,
                                      color: emp.hasFaceDescriptor
                                          ? AppTheme.greenSuccess
                                          : AppTheme.orangeAction,
                                    ),
                                    onPressed: () => _enrolarRostroEmpleado(emp),
                                  ),
                                  IconButton(
                                    tooltip: 'Vincular Huella Dactilar',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.fingerprint_rounded,
                                      color: emp.huellaVinculada
                                          ? AppTheme.greenSuccess
                                          : AppTheme.navyPrimary,
                                    ),
                                    onPressed: () =>
                                        _vincularHuellaEmpleado(emp),
                                  ),
                                  IconButton(
                                    tooltip: 'Editar empleado',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.edit_rounded,
                                      color: AppTheme.navyPrimary,
                                    ),
                                    onPressed: () => _showEmpleadoFormDialog(
                                      existing: emp,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar empleado',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.delete_forever_rounded,
                                      color: AppTheme.redDanger,
                                    ),
                                    onPressed: () =>
                                        _confirmDeleteEmpleado(emp),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                // TAB 3: OBRAS (CREATE / READ / UPDATE)
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.orangeAction,
                          minimumSize: const Size(double.infinity, 52),
                        ),
                        onPressed: () => _showObraFormDialog(),
                        icon: const Icon(Icons.add_business_rounded),
                        label: const Text('CREAR NUEVA OBRA'),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                        itemCount: obras.length,
                        itemBuilder: (context, index) {
                          final obra = obras[index];
                          final isSelectedKiosco =
                              obra.id == provider.activeObra.id;
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isSelectedKiosco
                                    ? AppTheme.greenSuccess
                                    : AppTheme.navyPrimary,
                                child: const Icon(
                                  Icons.location_city_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                '${obra.nombre} (${obra.id})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                'GPS: ${obra.latitud.toStringAsFixed(4)}, ${obra.longitud.toStringAsFixed(4)} • Radio: ${obra.radioMetros.round()}m\nHorario: ${obra.horaEntrada} - ${obra.horaSalida}',
                              ),
                              isThreeLine: true,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!isSelectedKiosco)
                                    IconButton(
                                      tooltip: 'Activar en Quiosco',
                                      icon: const Icon(
                                        Icons.check_circle_outline_rounded,
                                        color: AppTheme.greenSuccess,
                                      ),
                                      onPressed: () {
                                        provider.setActiveObra(obra.id);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Obra activa del quiosco: ${obra.nombre}',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  IconButton(
                                    tooltip: 'Editar obra',
                                    icon: const Icon(
                                      Icons.edit_location_alt_rounded,
                                      color: AppTheme.navyPrimary,
                                    ),
                                    onPressed: () =>
                                        _showObraFormDialog(existing: obra),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          color: Colors.white,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.navyPrimary,
              minimumSize: const Size(double.infinity, 56),
            ),
            onPressed: _volverAKiosco,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Volver a Modo Quiosco'),
          ),
        ),
      ),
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
