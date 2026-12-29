import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/avance_obra_model.dart';
import '../models/empleado_model.dart';
import '../models/gasto_ticket_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/attendance_status_board.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/network_status_badge.dart';
import '../widgets/quick_photo_sheet.dart';
import '../widgets/smooth_segmented_control.dart';

/// Minimalist Supervisor workspace aligned with Cosmic Light / Hallmark Dusk:
/// - CC-19: Removes "Presentes hoy" and "Turno" from Personal & Obra; shows
///   only "Presentes hoy" (without Turno) inside Asistencias.
/// - CC-20: Replaces prominent "Alta de personal" CTA with a clean
///   "Modificaciones" button/hub (Alta, Editar trabajador, Actualizar rostro,
///   Solicitar cambio de geocerca/horario).
/// - CC-21: Personal tab focuses on read-only RH info (Teléfono, WhatsApp,
///   IMSS, Turno asignado, contacto de emergencia) when tapping a worker.
/// - CC-22: Obra tab removes direct geofence/shift modification CTAs and
///   focuses on daily site execution: Subir avances + Solicitar presupuesto.
class SupervisorScreen extends StatefulWidget {
  const SupervisorScreen({super.key});

  @override
  State<SupervisorScreen> createState() => _SupervisorScreenState();
}

class _SupervisorScreenState extends State<SupervisorScreen> {
  int _activeSection = 0; // 0 = Personal, 1 = Obra, 2 = Asistencias
  int _sectionDirection = 1;
  DateTime _selectedAttendanceDate = DateTime.now();

  void _switchSection(int next) {
    if (next == _activeSection) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _sectionDirection = next > _activeSection ? 1 : -1;
      _activeSection = next;
    });
  }

  // ==================== CC-21: FICHA RH SOLO LECTURA ====================

  String _cleanPhoneDigits(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9+]'), '');
  }

  Future<void> _callPhone(String phone) async {
    final clean = _cleanPhoneDigits(phone);
    if (clean.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: clean);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWhatsApp(String phone, String workerName) async {
    final digitsOnly = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return;
    // Default Mexico country code (+52) if a 10-digit local number is stored
    final waNumber = digitsOnly.length == 10 ? '52$digitsOnly' : digitsOnly;
    final uri = Uri.parse(
      'https://wa.me/$waNumber?text=${Uri.encodeComponent('Hola $workerName, te contacto de obra.')}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWorkerRhProfileModal(
    EmpleadoModel emp,
    ObraModel obra,
  ) async {
    final phone = emp.telefono?.trim() ?? '';
    final imss = emp.numeroImss?.trim() ?? '';
    final turno = emp.jornada?.trim().isNotEmpty == true
        ? emp.jornada!.trim()
        : '${obra.horaEntrada}–${obra.horaSalida}';
    final emergName = emp.contactoEmergenciaNombre?.trim() ?? '';
    final emergPhone = emp.contactoEmergenciaTelefono?.trim() ?? '';

    Widget avatar;
    if (emp.fotoBase64 != null && emp.fotoBase64!.isNotEmpty) {
      try {
        avatar = CircleAvatar(
          radius: 26,
          backgroundImage: MemoryImage(base64Decode(emp.fotoBase64!)),
        );
      } catch (_) {
        avatar = _initialsCircle(emp.iniciales, radius: 26);
      }
    } else {
      avatar = _initialsCircle(emp.iniciales, radius: 26);
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.44),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, a1, a2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, sec, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 7 * curved.value,
            sigmaY: 7 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: MediaQuery.sizeOf(ctx).width * 0.92,
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppTheme.borderSubtle),
                      boxShadow: AppTheme.bsShadowHero,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              avatar,
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      emp.nombre,
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${emp.puesto} · ${emp.cuadrilla}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => Navigator.of(ctx).pop(),
                                icon: const Icon(Icons.close_rounded, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _RhDetailTile(
                            icon: Icons.phone_outlined,
                            label: 'Teléfono',
                            value: phone.isNotEmpty ? phone : 'No registrado',
                            trailing: phone.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Llamar',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _callPhone(phone),
                                    icon: Icon(
                                      Icons.call_rounded,
                                      size: 18,
                                      color: AppTheme.bsAccent,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 8),
                          _RhDetailTile(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: 'WhatsApp',
                            value: phone.isNotEmpty ? phone : 'No registrado',
                            trailing: phone.isNotEmpty
                                ? TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.bsSuccess,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    onPressed: () =>
                                        _openWhatsApp(phone, emp.nombre),
                                    child: const Text(
                                      'Abrir',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 8),
                          _RhDetailTile(
                            icon: Icons.health_and_safety_outlined,
                            label: 'Número IMSS',
                            value: imss.isNotEmpty ? imss : 'No registrado',
                          ),
                          const SizedBox(height: 8),
                          _RhDetailTile(
                            icon: Icons.schedule_rounded,
                            label: 'Turno asignado',
                            value: turno,
                          ),
                          if (emergName.isNotEmpty || emergPhone.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _RhDetailTile(
                              icon: Icons.emergency_outlined,
                              label: 'Contacto de emergencia',
                              value: [
                                if (emergName.isNotEmpty) emergName,
                                if (emergPhone.isNotEmpty) emergPhone,
                              ].join(' · '),
                              trailing: emergPhone.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Llamar emergencia',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _callPhone(emergPhone),
                                      icon: Icon(
                                        Icons.call_rounded,
                                        size: 18,
                                        color: AppTheme.bsDanger,
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              BsBadge(
                                text: emp.hasFaceDescriptor
                                    ? 'Rostro registrado'
                                    : 'Sin rostro',
                                variant: emp.hasFaceDescriptor
                                    ? BsVariant.success
                                    : BsVariant.warning,
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Cerrar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ==================== CC-20: CENTRO DE MODIFICACIONES ====================

  Future<void> _openModificacionesMenu(
    List<EmpleadoModel> trabajadores,
    ObraModel obra,
    List<SolicitudCambioModel> solicitudesObra,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        final recent = solicitudesObra.take(4).toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 20,
                        color: AppTheme.bsAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Modificaciones',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  Text(
                    'Todas las solicitudes requieren aprobación del Administrador.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ModActionTile(
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'Alta de personal',
                    subtitle: 'Registrar nuevo trabajador con 5 vistas faciales',
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _abrirAltaTrabajadorSheet();
                    },
                  ),
                  const SizedBox(height: 8),
                  _ModActionTile(
                    icon: Icons.manage_accounts_outlined,
                    title: 'Modificar datos de trabajador',
                    subtitle: 'Cambiar nombre, puesto, cuadrilla o turno',
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _pickWorkerThen(
                        trabajadores: trabajadores,
                        title: 'Selecciona el trabajador a editar',
                        onPicked: _solicitarEditarTrabajadorSheet,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _ModActionTile(
                    icon: Icons.face_retouching_natural_rounded,
                    title: 'Actualizar fotografía / rostro',
                    subtitle: 'Enviar nueva captura biométrica facial',
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _pickWorkerThen(
                        trabajadores: trabajadores,
                        title: 'Selecciona el trabajador',
                        onPicked: _solicitarBiometriaTrabajador,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _ModActionTile(
                    icon: Icons.edit_location_alt_outlined,
                    title: 'Solicitar ajuste de geocerca o turno',
                    subtitle: 'Proponer cambio de ubicación, radio u horario',
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _openSolicitarCambioObraSheet(obra);
                    },
                  ),
                  if (recent.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildRequestsCard('Solicitudes recientes', recent),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickWorkerThen({
    required List<EmpleadoModel> trabajadores,
    required String title,
    required Future<void> Function(EmpleadoModel) onPicked,
  }) async {
    if (trabajadores.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay trabajadores registrados en esta obra.')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<EmpleadoModel>(
      context: context,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: trabajadores.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final emp = trabajadores[i];
                  return ListTile(
                    leading: _initialsCircle(emp.iniciales, radius: 18),
                    title: Text(
                      emp.nombre,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      '${emp.puesto} · ${emp.cuadrilla}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: () => Navigator.of(ctx).pop(emp),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) {
      await onPicked(chosen);
    }
  }

  Future<void> _solicitarBiometriaTrabajador(EmpleadoModel empleado) async {
    final result = await showModalBottomSheet<FaceCaptureResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FaceEnrollmentSheet(workerName: empleado.nombre),
    );

    if (result != null && mounted) {
      await context.read<AppProvider>().solicitarBiometriaEmpleado(
            actual: empleado,
            fotoBase64: result.photoBase64 ?? empleado.fotoBase64,
            faceDescriptor: result.faceDescriptor,
            faceTemplates: result.faceTemplates,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsInfo,
            content: Text(
              'Biometría de ${empleado.nombre} enviada a aprobación del Administrador.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _solicitarEditarTrabajadorSheet(EmpleadoModel empleado) async {
    final provider = context.read<AppProvider>();
    final cat = provider.catalogos;
    final puestoOpts = cat.opcionesConActual(cat.puestos, empleado.puesto);
    final cuadrillaOpts =
        cat.opcionesConActual(cat.cuadrillas, empleado.cuadrilla);
    final turnoOpts = cat.opcionesConActual(
      cat.turnoEtiquetas,
      empleado.jornada,
    );

    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController(text: empleado.nombre);
    String selectedPuesto = empleado.puesto.isNotEmpty
        ? empleado.puesto
        : (puestoOpts.isNotEmpty ? puestoOpts.first : 'Oficial Albañil');
    String selectedCuadrilla = empleado.cuadrilla.isNotEmpty
        ? empleado.cuadrilla
        : (cuadrillaOpts.isNotEmpty ? cuadrillaOpts.first : 'Cuadrilla A');
    String selectedTurno = empleado.jornada?.trim().isNotEmpty == true
        ? empleado.jornada!.trim()
        : (turnoOpts.isNotEmpty ? turnoOpts.first : '');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 20),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Solicitar cambio de trabajador',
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
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: nombreCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo',
                        ),
                        validator: (v) => (v == null || v.trim().length < 3)
                            ? 'Ingresa el nombre completo'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedPuesto,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Puesto (catálogo)',
                        ),
                        items: puestoOpts
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => selectedPuesto = v);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedCuadrilla,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Cuadrilla (catálogo)',
                        ),
                        items: cuadrillaOpts
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => selectedCuadrilla = v);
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
                                  child:
                                      Text(t, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() => selectedTurno = v);
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => saving = true);
                                try {
                                  await context
                                      .read<AppProvider>()
                                      .solicitarEdicionEmpleado(
                                        actual: empleado,
                                        nombre: nombreCtrl.text,
                                        puesto: selectedPuesto,
                                        cuadrilla: selectedCuadrilla,
                                        jornada: selectedTurno,
                                      );
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsInfo,
                                        content: const Text(
                                          'Cambio enviado a aprobación del Administrador.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsDanger,
                                        content: Text('Error al enviar: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(
                          saving ? 'Enviando…' : 'Enviar a aprobación',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nombreCtrl.dispose();
  }

  Future<void> _abrirAltaTrabajadorSheet() async {
    final provider = context.read<AppProvider>();
    final cat = provider.catalogos;
    final puestoOpts = cat.puestos;
    final cuadrillaOpts = cat.cuadrillas;
    final turnoOpts = cat.turnoEtiquetas;

    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController();
    String selectedPuesto =
        puestoOpts.isNotEmpty ? puestoOpts.first : 'Oficial Albañil';
    String selectedCuadrilla =
        cuadrillaOpts.isNotEmpty ? cuadrillaOpts.first : 'Cuadrilla A';
    String selectedTurno = turnoOpts.isNotEmpty ? turnoOpts.first : '';

    String? photoBase64;
    List<double>? faceDescriptor;
    List<List<double>>? faceTemplates;
    bool perfilCapturado = false;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 20),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Solicitar alta de trabajador',
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: nombreCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().length < 3)
                            ? 'Ingresa el nombre completo'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedPuesto,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Puesto (catálogo)',
                          prefixIcon: Icon(Icons.work_outline_rounded),
                        ),
                        items: puestoOpts
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => selectedPuesto = v);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedCuadrilla,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Cuadrilla (catálogo)',
                          prefixIcon: Icon(Icons.engineering_outlined),
                        ),
                        items: cuadrillaOpts
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => selectedCuadrilla = v);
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
                            prefixIcon: Icon(Icons.schedule_rounded),
                          ),
                          items: turnoOpts
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child:
                                      Text(t, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() => selectedTurno = v);
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: perfilCapturado
                              ? AppTheme.bsSuccess
                              : AppTheme.textPrimary,
                          side: BorderSide(
                            color: perfilCapturado
                                ? AppTheme.bsSuccessBorder
                                : AppTheme.borderSubtle,
                          ),
                        ),
                        onPressed: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final capture =
                              await showModalBottomSheet<FaceCaptureResult>(
                            context: ctx,
                            isScrollControlled: true,
                            backgroundColor: AppTheme.cardBg,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (_) => FaceEnrollmentSheet(
                              workerName: nombreCtrl.text.trim().isEmpty
                                  ? null
                                  : nombreCtrl.text.trim(),
                            ),
                          );
                          if (capture != null) {
                            setSheetState(() {
                              perfilCapturado = true;
                              photoBase64 = capture.photoBase64;
                              faceDescriptor = capture.faceDescriptor;
                              faceTemplates = capture.faceTemplates;
                            });
                          }
                        },
                        icon: Icon(
                          perfilCapturado
                              ? Icons.verified_rounded
                              : Icons.face_retouching_natural_rounded,
                          size: 19,
                        ),
                        label: Text(
                          perfilCapturado
                              ? 'Biometría facial lista'
                              : 'Capturar 5 fotos faciales',
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                if (!perfilCapturado) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppTheme.bsWarning,
                                      content: const Text(
                                        'Captura primero el perfil facial del trabajador.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                setSheetState(() => saving = true);
                                try {
                                  final appProvider =
                                      context.read<AppProvider>();
                                  await appProvider.solicitarAltaEmpleado(
                                    nombre: nombreCtrl.text,
                                    puesto: selectedPuesto,
                                    cuadrilla: selectedCuadrilla,
                                    obraId: appProvider.activeObra.id,
                                    jornada: selectedTurno,
                                    perfilFacialRegistrado: true,
                                    fotoBase64: photoBase64,
                                    faceDescriptor: faceDescriptor,
                                    faceTemplates: faceTemplates,
                                  );
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsInfo,
                                        content: const Text(
                                          'Alta enviada a aprobación del Administrador.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsDanger,
                                        content: Text('Error al enviar: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(
                          saving ? 'Enviando…' : 'Enviar a aprobación',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nombreCtrl.dispose();
  }

  /// Moved out of Obra main CTA into Modificaciones so Obra remains focused on
  /// daily progress uploads & budget requests (CC-22).
  Future<void> _openSolicitarCambioObraSheet(ObraModel obra) async {
    double radio = obra.radioMetros.clamp(30.0, 250.0);
    final latCtrl = TextEditingController(text: obra.latitud.toStringAsFixed(6));
    final lngCtrl = TextEditingController(text: obra.longitud.toStringAsFixed(6));
    String horaIn = obra.horaEntrada;
    String horaOut = obra.horaSalida;
    bool sending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final turnos = ctx.watch<AppProvider>().catalogos.turnos;
            final matched = ctx
                .read<AppProvider>()
                .catalogos
                .findTurnoByHorario(horaIn, horaOut);
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Solicitar ajuste de geocerca / turno',
                            style: TextStyle(
                              fontSize: 16.5,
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
                    Row(
                      children: [
                        Text(
                          'Radio propuesto',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        BsBadge(
                          text: '${radio.round()} m',
                          variant: BsVariant.dark,
                        ),
                      ],
                    ),
                    Slider(
                      value: radio,
                      min: 30,
                      max: 250,
                      divisions: 22,
                      activeColor: AppTheme.bsAccent,
                      onChanged: (v) => setSheetState(() => radio = v),
                    ),
                    GeofenceMapPicker(
                      latitude: double.tryParse(latCtrl.text.trim()) ?? obra.latitud,
                      longitude: double.tryParse(lngCtrl.text.trim()) ?? obra.longitud,
                      radiusMeters: radio,
                      onUseCurrentGps: () async {
                        final p = context.read<AppProvider>();
                        await p.refreshLocation();
                        if (p.location.latitud != null &&
                            p.location.longitud != null) {
                          setSheetState(() {
                            latCtrl.text = p.location.latitud!.toStringAsFixed(6);
                            lngCtrl.text = p.location.longitud!.toStringAsFixed(6);
                          });
                        }
                      },
                      onLocationSelected: (lat, lng) {
                        setSheetState(() {
                          latCtrl.text = lat.toStringAsFixed(6);
                          lngCtrl.text = lng.toStringAsFixed(6);
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: matched?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Turno propuesto (catálogo RH)',
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                      hint: Text('Actual: $horaIn–$horaOut'),
                      items: turnos
                          .map(
                            (t) => DropdownMenuItem(
                              value: t.id,
                              child: Text(t.etiqueta, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final found = turnos.where((t) => t.id == val).firstOrNull;
                        if (found != null) {
                          setSheetState(() {
                            horaIn = found.horaEntrada;
                            horaOut = found.horaSalida;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: sending
                          ? null
                          : () async {
                              final lat = double.tryParse(
                                latCtrl.text.trim().replaceAll(',', '.'),
                              );
                              final lng = double.tryParse(
                                lngCtrl.text.trim().replaceAll(',', '.'),
                              );
                              if (lat == null || lng == null) return;
                              setSheetState(() => sending = true);
                              try {
                                await context.read<AppProvider>().solicitarCambioObra(
                                      actual: obra,
                                      latitud: lat,
                                      longitud: lng,
                                      radioMetros: radio.roundToDouble(),
                                      horaEntrada: horaIn,
                                      horaSalida: horaOut,
                                    );
                                if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppTheme.bsSuccess,
                                      content: const Text(
                                        'Solicitud de cambio enviada al Administrador.',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setSheetState(() => sending = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppTheme.bsDanger,
                                      content: Text('Error al enviar: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: Text(sending ? 'Enviando…' : 'Enviar a aprobación'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    latCtrl.dispose();
    lngCtrl.dispose();
  }

  // ==================== CC-22: SUBIR AVANCE DE OBRA ====================

  Future<void> _openSubirAvanceSheet(ObraModel obra) async {
    const fases = [
      'Cimentación',
      'Estructura',
      'Albañilería',
      'Instalaciones',
      'Acabados',
    ];
    final formKey = GlobalKey<FormState>();
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String fase = fases[1];
    double porcentaje = 50;
    String? fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 20),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.construction_rounded,
                              size: 20, color: AppTheme.bsAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Subir avance de obra',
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
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: tituloCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Título del avance',
                          hintText: 'Ej. Colado de losa nivel 2',
                        ),
                        validator: (v) => (v == null || v.trim().length < 3)
                            ? 'Ingresa un título breve'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: fase,
                        decoration: const InputDecoration(
                          labelText: 'Fase de construcción',
                        ),
                        items: fases
                            .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => fase = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'Avance físico',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          BsBadge(
                            text: '${porcentaje.round()}%',
                            variant: BsVariant.success,
                          ),
                        ],
                      ),
                      Slider(
                        value: porcentaje,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: AppTheme.bsSuccess,
                        onChanged: (v) => setSheetState(() => porcentaje = v),
                      ),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Notas o incidencias en obra',
                          hintText: 'Detalles relevantes del frente de trabajo...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final photo = await showModalBottomSheet<String>(
                            context: ctx,
                            isScrollControlled: true,
                            backgroundColor: AppTheme.cardBg,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (_) => const QuickPhotoSheet(
                              title: 'Evidencia fotográfica del avance',
                            ),
                          );
                          if (photo != null && photo.isNotEmpty) {
                            setSheetState(() => fotoBase64 = photo);
                          }
                        },
                        icon: Icon(
                          fotoBase64 != null
                              ? Icons.check_circle_outline_rounded
                              : Icons.camera_alt_outlined,
                          size: 18,
                          color: fotoBase64 != null ? AppTheme.bsSuccess : null,
                        ),
                        label: Text(
                          fotoBase64 != null
                              ? 'Foto de evidencia lista (cambiar)'
                              : 'Agregar foto de evidencia',
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => saving = true);
                                try {
                                  final provider = context.read<AppProvider>();
                                  await provider.crearAvanceObra(
                                    AvanceObraModel(
                                      id: '',
                                      obraId: obra.id,
                                      titulo: SecuritySanitizer.sanitizeText(
                                        tituloCtrl.text,
                                        maxLength: 140,
                                      ),
                                      fasePlaneacion: fase,
                                      periodo: 'Diario',
                                      porcentajeReal: porcentaje.roundToDouble(),
                                      porcentajePlaneado:
                                          porcentaje.roundToDouble(),
                                      descripcion: SecuritySanitizer.sanitizeText(
                                        descCtrl.text,
                                        maxLength: 1000,
                                      ),
                                      reportadoPor: provider.currentIdentity,
                                      fotoBase64: fotoBase64,
                                      fecha: DateTime.now(),
                                    ),
                                  );
                                  HapticFeedback.mediumImpact();
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsSuccess,
                                        content: const Text(
                                          'Avance de obra registrado correctamente.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsDanger,
                                        content: Text('No se pudo guardar: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.upload_rounded, size: 18),
                        label: Text(saving ? 'Guardando…' : 'Publicar avance'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    tituloCtrl.dispose();
    descCtrl.dispose();
  }

  // ==================== CC-22: SOLICITAR PRESUPUESTO ====================

  Future<void> _openSolicitarPresupuestoSheet(ObraModel obra) async {
    const categorias = [
      'Material',
      'Herramienta',
      'Refacción',
      'Combustible',
      'Viáticos',
    ];
    final formKey = GlobalKey<FormState>();
    final conceptoCtrl = TextEditingController();
    final montoCtrl = TextEditingController();
    String categoria = categorias.first;
    bool requiereFactura = false;
    String? fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 20),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.request_quote_outlined,
                              size: 20, color: AppTheme.bsWarning),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Solicitar presupuesto',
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
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: conceptoCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Concepto / justificación',
                          hintText: 'Ej. 20 bultos de cemento y grava para cimentación',
                        ),
                        validator: (v) => (v == null || v.trim().length < 3)
                            ? 'Describe para qué se solicita el presupuesto'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: categoria,
                              decoration: const InputDecoration(
                                labelText: 'Categoría',
                              ),
                              items: categorias
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => categoria = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: montoCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Monto (MXN)',
                                prefixText: '\$ ',
                              ),
                              validator: (v) {
                                final parsed = double.tryParse(
                                  (v ?? '').trim().replaceAll(',', '.'),
                                );
                                if (parsed == null || parsed <= 0) {
                                  return 'Monto válido';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Requiere factura (CFDI)',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        value: requiereFactura,
                        onChanged: (v) =>
                            setSheetState(() => requiereFactura = v),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final photo = await showModalBottomSheet<String>(
                            context: ctx,
                            isScrollControlled: true,
                            backgroundColor: AppTheme.cardBg,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (_) => const QuickPhotoSheet(
                              title: 'Foto de cotización o nota (opcional)',
                            ),
                          );
                          if (photo != null && photo.isNotEmpty) {
                            setSheetState(() => fotoBase64 = photo);
                          }
                        },
                        icon: Icon(
                          fotoBase64 != null
                              ? Icons.check_circle_outline_rounded
                              : Icons.receipt_long_outlined,
                          size: 18,
                          color: fotoBase64 != null ? AppTheme.bsSuccess : null,
                        ),
                        label: Text(
                          fotoBase64 != null
                              ? 'Cotización adjunta (cambiar)'
                              : 'Adjuntar foto de cotización (opcional)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                final monto = double.parse(
                                  montoCtrl.text.trim().replaceAll(',', '.'),
                                );
                                setSheetState(() => saving = true);
                                try {
                                  final provider = context.read<AppProvider>();
                                  await provider.crearGastoTicket(
                                    GastoTicketModel(
                                      id: '',
                                      empleadoId: 'supervisor_${obra.id}',
                                      empleadoNombre: provider.currentIdentity,
                                      obraId: obra.id,
                                      concepto: SecuritySanitizer.sanitizeText(
                                        conceptoCtrl.text,
                                        maxLength: 200,
                                      ),
                                      categoria: categoria,
                                      monto: monto,
                                      requiereFactura: requiereFactura,
                                      fotoTicketBase64: fotoBase64,
                                      fecha: DateTime.now(),
                                      tipoGasto: 'PETICION_DINERO',
                                    ),
                                  );
                                  HapticFeedback.mediumImpact();
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsSuccess,
                                        content: const Text(
                                          'Solicitud de presupuesto enviada al Administrador.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppTheme.bsDanger,
                                        content: Text('No se pudo enviar: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: Text(
                          saving ? 'Enviando…' : 'Enviar solicitud al Admin',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    conceptoCtrl.dispose();
    montoCtrl.dispose();
  }

  Future<void> _sincronizarManual() async {
    final res = await context.read<AppProvider>().sincronizarAhora();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: res.success ? AppTheme.bsSuccess : AppTheme.bsWarning,
        content: Text(res.message),
      ),
    );
  }

  Future<void> _cerrarSesion() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final presentes = provider.trabajadoresPresentesHoyObraActiva;
    final trabajadores = provider.empleadosObraActiva;
    final asistencias = provider.asistenciasObraActiva;
    final solicitudesObra = provider.solicitudesObraActiva;
    final pendingPersonal = solicitudesObra
        .where(
          (s) =>
              s.isPendiente &&
              s.tipo != SolicitudCambioModel.tipoObraConfig,
        )
        .length;
    final pendingObra = solicitudesObra
        .where(
          (s) =>
              s.isPendiente &&
              s.tipo == SolicitudCambioModel.tipoObraConfig,
        )
        .length;
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/supervisor'),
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
              'Supervisor',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              obra.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
            ),
          ],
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
            onPressed: _cerrarSesion,
            icon: Icon(Icons.logout_rounded, color: AppTheme.bsDanger),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: SmoothSegmentedControl(
              selectedIndex: _activeSection,
              onChanged: _switchSection,
              items: [
                SmoothSegmentItem(
                  label: 'Personal',
                  badgeCount: pendingPersonal,
                ),
                SmoothSegmentItem(
                  label: 'Obra',
                  badgeCount: pendingObra,
                ),
                const SmoothSegmentItem(label: 'Asistencias'),
              ],
            ),
          ),

          Expanded(
            child: SmoothContentSwitcher(
              direction: _sectionDirection,
              child: switch (_activeSection) {
                0 => _buildPersonalSection(
                    obra: obra,
                    trabajadores: trabajadores,
                    solicitudesObra: solicitudesObra,
                  ),
                1 => _buildObraSection(
                    provider: provider,
                    approvedObra: obra,
                  ),
                _ => _buildAsistenciasSection(
                    provider: provider,
                    trabajadores: trabajadores,
                    asistencias: asistencias,
                    presentesHoy: presentes,
                  ),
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
              onPressed: _cerrarSesion,
            ),
        ],
      ),
    );
  }

  // ==================== PESTANA 1: PERSONAL (CC-19, CC-20, CC-21) ====================

  Widget _buildPersonalSection({
    required ObraModel obra,
    required List<EmpleadoModel> trabajadores,
    required List<SolicitudCambioModel> solicitudesObra,
  }) {
    final pendingCount = solicitudesObra.where((s) => s.isPendiente).length;

    return ListView(
      key: const ValueKey('supervisor_personal'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        // CC-20: Clean secondary "Modificaciones" button instead of prominent Alta CTA
        Row(
          children: [
            Text(
              'Plantilla (${trabajadores.length})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                side: BorderSide(color: AppTheme.borderSubtle),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: () => _openModificacionesMenu(
                trabajadores,
                obra,
                solicitudesObra,
              ),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Modificaciones',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  if (pendingCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.bsWarning.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$pendingCount',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.bsWarning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (trabajadores.isEmpty)
          BsCard(
            body: Text(
              'Aún no hay personal registrado en esta obra.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          BsCard(
            bodyPadding: EdgeInsets.zero,
            body: Column(
              children: [
                for (int i = 0; i < trabajadores.length; i++) ...[
                  if (i > 0) const Divider(),
                  _buildWorkerRow(trabajadores[i], obra),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWorkerRow(EmpleadoModel emp, ObraModel obra) {
    final phone = emp.telefono?.trim() ?? '';
    final imss = emp.numeroImss?.trim() ?? '';
    final turno = emp.jornada?.trim().isNotEmpty == true
        ? emp.jornada!.trim()
        : '${obra.horaEntrada}–${obra.horaSalida}';

    Widget avatar;
    if (emp.fotoBase64 != null && emp.fotoBase64!.isNotEmpty) {
      try {
        avatar = CircleAvatar(
          radius: 20,
          backgroundImage: MemoryImage(base64Decode(emp.fotoBase64!)),
        );
      } catch (_) {
        avatar = _initialsCircle(emp.iniciales);
      }
    } else {
      avatar = _initialsCircle(emp.iniciales);
    }

    return InkWell(
      onTap: () => _openWorkerRhProfileModal(emp, obra),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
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
                    '${emp.puesto} · ${emp.cuadrilla}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      if (phone.isNotEmpty)
                        _MiniInfoTag(icon: Icons.phone_outlined, text: phone),
                      if (imss.isNotEmpty)
                        _MiniInfoTag(
                          icon: Icons.health_and_safety_outlined,
                          text: 'IMSS $imss',
                        ),
                      _MiniInfoTag(icon: Icons.schedule_rounded, text: turno),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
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

  Widget _initialsCircle(String initials, {double radius = 20}) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.wellBg,
      child: Text(
        initials,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: radius > 22 ? 15 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ==================== PESTANA 2: OBRA (CC-19, CC-22) ====================

  Widget _buildObraSection({
    required AppProvider provider,
    required ObraModel approvedObra,
  }) {
    final avances = provider.avancesObra
        .where((a) => a.obraId == approvedObra.id)
        .take(6)
        .toList();
    final presupuestos = provider.gastosTickets
        .where(
          (g) =>
              g.obraId == approvedObra.id && g.tipoGasto == 'PETICION_DINERO',
        )
        .take(6)
        .toList();
    final fmt = DateFormat('dd MMM · HH:mm');
    final moneyFmt = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

    return SingleChildScrollView(
      key: const ValueKey('supervisor_obra'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clean read-only Obra header (no direct geofence/shift editing CTAs)
          BsCard(
            bodyPadding: const EdgeInsets.all(16),
            body: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.bsAccentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.location_city_rounded,
                    color: AppTheme.bsAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        approvedObra.nombre,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Geocerca vigente: ${approvedObra.radioMetros.round()} m',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cómo llegar en Maps',
                  onPressed: () async {
                    final uri = Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${approvedObra.latitud},${approvedObra.longitud}',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  icon: Icon(
                    Icons.directions_outlined,
                    color: AppTheme.bsAccent,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // CC-22: 2 primary operational actions for Supervisor on site
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.bsDark,
                    foregroundColor: AppTheme.inkOnDark,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => _openSubirAvanceSheet(approvedObra),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: const Text(
                    'Subir avance',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(color: AppTheme.bsAccent),
                    foregroundColor: AppTheme.bsAccent,
                  ),
                  onPressed: () => _openSolicitarPresupuestoSheet(approvedObra),
                  icon: const Icon(Icons.request_quote_outlined, size: 18),
                  label: const Text(
                    'Presupuesto',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Recent Avances list
          BsCard(
            header: Row(
              children: [
                Icon(Icons.construction_rounded,
                    size: 16, color: AppTheme.bsSuccess),
                const SizedBox(width: 8),
                Text(
                  'Avances recientes',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                BsBadge(text: '${avances.length}', variant: BsVariant.secondary),
              ],
            ),
            bodyPadding: avances.isEmpty
                ? const EdgeInsets.all(16)
                : EdgeInsets.zero,
            body: avances.isEmpty
                ? Text(
                    'Sin avances registrados aún. Usa "Subir avance" para documentar el progreso.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  )
                : Column(
                    children: [
                      for (int i = 0; i < avances.length; i++) ...[
                        if (i > 0) const Divider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (avances[i].fotoBase64 != null &&
                                  avances[i].fotoBase64!.isNotEmpty) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    base64Decode(avances[i].fotoBase64!),
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      avances[i].titulo,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${avances[i].fasePlaneacion} · ${fmt.format(avances[i].fecha)}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    if (avances[i].descripcion.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        avances[i].descripcion,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              BsBadge(
                                text: '${avances[i].porcentajeReal.round()}%',
                                variant: BsVariant.success,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),

          const SizedBox(height: 14),

          // Recent Budget Requests
          BsCard(
            header: Row(
              children: [
                Icon(Icons.request_quote_outlined,
                    size: 16, color: AppTheme.bsWarning),
                const SizedBox(width: 8),
                Text(
                  'Solicitudes de presupuesto',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                BsBadge(
                  text: '${presupuestos.length}',
                  variant: BsVariant.secondary,
                ),
              ],
            ),
            bodyPadding: presupuestos.isEmpty
                ? const EdgeInsets.all(16)
                : EdgeInsets.zero,
            body: presupuestos.isEmpty
                ? Text(
                    'No hay solicitudes de presupuesto registradas en esta obra.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  )
                : Column(
                    children: [
                      for (int i = 0; i < presupuestos.length; i++) ...[
                        if (i > 0) const Divider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      presupuestos[i].concepto,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${presupuestos[i].categoria} · ${moneyFmt.format(presupuestos[i].monto)}',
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
                                text: presupuestos[i].estado,
                                variant: presupuestos[i].estado == 'Aprobado' ||
                                        presupuestos[i].estado == 'Reembolsado'
                                    ? BsVariant.success
                                    : presupuestos[i].estado == 'Rechazado'
                                        ? BsVariant.danger
                                        : BsVariant.warning,
                              ),
                            ],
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

  Widget _buildRequestsCard(
    String title,
    List<SolicitudCambioModel> items,
  ) {
    final fmt = DateFormat('dd MMM · HH:mm');
    return BsCard(
      header: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
      bodyPadding: EdgeInsets.zero,
      body: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].resumen,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          fmt.format(items[i].fechaSolicitud) +
                              (items[i].notaAdmin != null &&
                                      items[i].notaAdmin!.isNotEmpty
                                  ? ' · ${items[i].notaAdmin}'
                                  : ''),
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
                    text: items[i].isPendiente
                        ? 'Pendiente'
                        : items[i].isAprobada
                            ? 'Aprobada'
                            : 'Rechazada',
                    variant: items[i].isPendiente
                        ? BsVariant.warning
                        : items[i].isAprobada
                            ? BsVariant.success
                            : BsVariant.danger,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openSupervisorEventualidadCommentDialog({
    required AppProvider provider,
    required String eventualidadId,
    required String obraId,
    required String empleadoId,
    required String empleadoNombre,
    required String fecha,
    required String resumen,
    String? currentComment,
  }) async {
    final ctrl = TextEditingController(text: currentComment ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar comentario al Admin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              resumen,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Escribe tu nota para el Administrador...',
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    final txt = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && txt.isNotEmpty) {
      await provider.guardarComentarioEventualidad(
        eventualidadId: eventualidadId,
        obraId: obraId,
        empleadoId: empleadoId,
        empleadoNombre: empleadoNombre,
        fechaIso: fecha,
        tipo: resumen,
        comentario: txt,
        esSupervisor: true,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Comentario enviado al Administrador.'),
          ),
        );
      }
    }
  }

  Future<void> _openSupervisorOvertimeReviewDialog({
    required AppProvider provider,
    required String solicitudId,
    required String empleadoNombre,
    required double horasExtra,
    required String fechaClave,
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revisar Tiempo Extra'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$empleadoNombre · +${horasExtra.toStringAsFixed(1)} h ($fechaClave)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Motivo o validación del trabajo realizado...',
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Enviar a Admin'),
          ),
        ],
      ),
    );
    final txt = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true) {
      await provider.revisarTiempoExtraSupervisor(
        solicitudId: solicitudId,
        comentarioSupervisor:
            txt.isEmpty ? 'Validado en campo por Supervisor.' : txt,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tiempo extra enviado a aprobación del Administrador.'),
          ),
        );
      }
    }
  }

  // ==================== PESTANA 3: ASISTENCIAS (CC-19) ====================

  Widget _buildAsistenciasSection({
    required AppProvider provider,
    required List<EmpleadoModel> trabajadores,
    required List<dynamic> asistencias,
    required int presentesHoy,
  }) {
    final rows = buildWorkerDayAttendances(
      empleados: trabajadores,
      asistencias: provider.asistenciasObraActiva,
      date: _selectedAttendanceDate,
      resolveObra: provider.getObraById,
      fallbackObra: provider.activeObra,
    );

    final obra = provider.activeObra;
    final selectedDateKey =
        DateFormat('yyyy-MM-dd').format(_selectedAttendanceDate);

    int parseMin(String hhmm, int fallback) {
      final p = hhmm.split(':');
      if (p.length < 2) return fallback;
      final h = int.tryParse(p[0].trim());
      final m = int.tryParse(p[1].trim());
      return (h == null || m == null) ? fallback : h * 60 + m;
    }

    final pendingOvertime = provider.solicitudesTiempoExtra
        .where((s) => s.obraId == obra.id && s.pendienteSupervisor)
        .toList();

    final List<({
      String id,
      String empleadoId,
      String empleadoNombre,
      String resumen,
    })> dayEventualities = [];
    final schedIn = parseMin(obra.horaEntrada, 8 * 60);

    for (final a in provider.asistenciasObraActiva) {
      final dKey = DateFormat('yyyy-MM-dd').format(a.timestamp);
      if (dKey != selectedDateKey) continue;
      if (a.esEntrada && !a.esTiempoExtra) {
        final actual = a.timestamp.hour * 60 + a.timestamp.minute;
        if (actual > schedIn + obra.toleranciaDespuesMinutos) {
          dayEventualities.add((
            id: 'retardo_${a.id}',
            empleadoId: a.empleadoId,
            empleadoNombre: a.empleadoNombre,
            resumen:
                '${a.empleadoNombre} · Retardo +${actual - schedIn} min (${DateFormat('HH:mm').format(a.timestamp)})',
          ));
        } else if (actual < schedIn - obra.toleranciaAntesMinutos) {
          dayEventualities.add((
            id: 'anticipada_${a.id}',
            empleadoId: a.empleadoId,
            empleadoNombre: a.empleadoNombre,
            resumen:
                '${a.empleadoNombre} · Entrada anticipada -${schedIn - actual} min (${DateFormat('HH:mm').format(a.timestamp)})',
          ));
        }
      }
      if (a.requiereAuditoria) {
        dayEventualities.add((
          id: 'audit_${a.id}',
          empleadoId: a.empleadoId,
          empleadoNombre: a.empleadoNombre,
          resumen: '${a.empleadoNombre} · Contingencia 60s',
        ));
      }
    }

    return SingleChildScrollView(
      key: const ValueKey('supervisor_asistencias'),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // CC-19: Show ONLY "Presentes hoy" inside Asistencias (omit Turno)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                Icon(
                  Icons.people_alt_outlined,
                  size: 16,
                  color: AppTheme.bsSuccess,
                ),
                const SizedBox(width: 6),
                Text(
                  'Presentes hoy: $presentesHoy de ${trabajadores.length}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          AttendanceStatusBoard(
            selectedDate: _selectedAttendanceDate,
            onDateChanged: (d) => setState(() => _selectedAttendanceDate = d),
            rows: rows,
            showObraName: false,
            isAdmin: false,
          ),

          if (pendingOvertime.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BsCard(
                header: Row(
                  children: [
                    Icon(Icons.more_time_rounded,
                        size: 18, color: AppTheme.bsWarning),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tiempo Extra por Revisar',
                        style:
                            TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                    BsBadge(
                      text: '${pendingOvertime.length}',
                      variant: BsVariant.warning,
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    for (final s in pendingOvertime)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${s.empleadoNombre} · +${s.horasExtra.toStringAsFixed(1)} h',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${s.fechaClave} · ${s.origen == 'DETECTADO_SALIDA_TARDIA' ? 'Salida tardía' : 'Check-in extra'}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                minimumSize: const Size(0, 36),
                              ),
                              onPressed: () =>
                                  _openSupervisorOvertimeReviewDialog(
                                provider: provider,
                                solicitudId: s.id,
                                empleadoNombre: s.empleadoNombre,
                                horasExtra: s.horasExtra,
                                fechaClave: s.fechaClave,
                              ),
                              child: const Text(
                                'Revisar',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],

          if (dayEventualities.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BsCard(
                header: Row(
                  children: [
                    Icon(Icons.comment_outlined,
                        size: 18, color: AppTheme.bsAccent),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Eventualidades del día',
                        style:
                            TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                    BsBadge(
                      text: '${dayEventualities.length}',
                      variant: BsVariant.info,
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    for (final ev in dayEventualities) ...[
                      Builder(
                        builder: (context) {
                          final nota = provider.notaForEventualidad(ev.id);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ev.resumen,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      if (nota?.comentarioSupervisor != null &&
                                          nota!.comentarioSupervisor!
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'Tu nota: ${nota.comentarioSupervisor}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.bsAccent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    minimumSize: const Size(0, 34),
                                  ),
                                  onPressed: () =>
                                      _openSupervisorEventualidadCommentDialog(
                                    provider: provider,
                                    eventualidadId: ev.id,
                                    obraId: obra.id,
                                    empleadoId: ev.empleadoId,
                                    empleadoNombre: ev.empleadoNombre,
                                    fecha: selectedDateKey,
                                    resumen: ev.resumen,
                                    currentComment: nota?.comentarioSupervisor,
                                  ),
                                  child: Text(
                                    nota?.comentarioSupervisor != null
                                        ? 'Editar nota'
                                        : 'Comentar',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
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
            ),
          ],
        ],
      ),
    );
  }
}

class _RhDetailTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _RhDetailTile({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _MiniInfoTag extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MiniInfoTag({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppTheme.textSecondary),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ModActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.bsAccentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: AppTheme.bsAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
