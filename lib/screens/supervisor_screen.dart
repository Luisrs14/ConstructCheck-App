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
import '../models/mensaje_obra_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/attendance_status_board.dart';
import '../widgets/aviso_cambio_dialog.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/liquid_glass_pill.dart';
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
/// - CC-22 + v3.4.0: Obra tab focuses on Sprint-style goals/progress, site
///   photo carousel (Supervisor & Admin), Admin↔Supervisor live chat, budget
///   requests, and a read-only check-in geofence map thumbnail at the bottom.
class SupervisorScreen extends StatefulWidget {
  const SupervisorScreen({super.key});

  @override
  State<SupervisorScreen> createState() => _SupervisorScreenState();
}

class _SupervisorScreenState extends State<SupervisorScreen> {
  int _activeSection = 0; // 0 = Personal, 1 = Obra, 2 = Asistencias
  int _sectionDirection = 1;
  DateTime _selectedAttendanceDate = DateTime.now();
  int _obraMetaTab = 0; // 0 = En curso, 1 = Pendientes, 2 = Completadas
  final TextEditingController _chatCtrl = TextEditingController();
  bool _sendingChat = false;
  bool _showingAvisoModal = false;

  @override
  void dispose() {
    _chatCtrl.dispose();
    super.dispose();
  }

  Future<void> _drainSupervisorAvisos(
    AppProvider provider,
    String obraId,
  ) async {
    if (_showingAvisoModal || !mounted) return;
    final pending = provider.avisosPendientesSupervisor(obraId);
    if (pending.isEmpty) return;

    _showingAvisoModal = true;
    try {
      for (final aviso in pending) {
        if (!mounted) break;
        await showAvisoCambioModal(
          context,
          aviso: aviso,
          paraTrabajador: false,
          onConfirm: () => provider.confirmarLecturaAvisoSupervisor(aviso.id),
        );
      }
    } finally {
      _showingAvisoModal = false;
    }
  }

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
    String estado = 'en_curso';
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
                          Icon(Icons.flag_outlined,
                              size: 20, color: AppTheme.bsAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Nueva meta / avance de obra',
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
                          labelText: 'Meta o avance',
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
                      Text(
                        'Estado de la meta',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final opt in const [
                            ('pendiente', 'Pendiente', 0.0),
                            ('en_curso', 'En curso', 50.0),
                            ('completado', 'Completada', 100.0),
                          ])
                            ChoiceChip(
                              label: Text(opt.$2),
                              selected: estado == opt.$1,
                              onSelected: (_) => setSheetState(() {
                                estado = opt.$1;
                                if (opt.$1 == 'pendiente') {
                                  porcentaje = 0;
                                } else if (opt.$1 == 'completado') {
                                  porcentaje = 100;
                                } else if (porcentaje == 0 ||
                                    porcentaje == 100) {
                                  porcentaje = opt.$3;
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                            variant: estado == 'completado'
                                ? BsVariant.success
                                : estado == 'en_curso'
                                    ? BsVariant.info
                                    : BsVariant.secondary,
                          ),
                        ],
                      ),
                      Slider(
                        value: porcentaje,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: estado == 'completado'
                            ? AppTheme.bsSuccess
                            : AppTheme.bsAccent,
                        onChanged: (v) => setSheetState(() {
                          porcentaje = v;
                          if (v >= 100) {
                            estado = 'completado';
                          } else if (v <= 0) {
                            estado = 'pendiente';
                          } else {
                            estado = 'en_curso';
                          }
                        }),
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
                                      estado: estado,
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
    final pendingAvisos = provider.avisosPendientesSupervisor(obra.id);
    if (pendingAvisos.isNotEmpty && !_showingAvisoModal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _drainSupervisorAvisos(provider, obra.id);
      });
    }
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

  // ==================== PESTANA 2: OBRA (SPRINTS, GALERÍA, CHAT, MAPA) ====================

  Future<void> _quickMoveMetaEstado(
    AvanceObraModel meta,
    String nextEstado,
  ) async {
    final provider = context.read<AppProvider>();
    final nextPct = switch (nextEstado) {
      'completado' => 100.0,
      'pendiente' => 0.0,
      _ => meta.porcentajeReal <= 0 || meta.porcentajeReal >= 100
          ? 50.0
          : meta.porcentajeReal,
    };
    try {
      await provider.actualizarAvanceObraProgress(
        avance: meta,
        estado: nextEstado,
        porcentajeReal: nextPct,
      );
      HapticFeedback.lightImpact();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('No se pudo actualizar la meta: $e'),
        ),
      );
    }
  }

  Future<void> _openMetaDetailModal(AvanceObraModel meta) async {
    final provider = context.read<AppProvider>();
    String estado = meta.estado;
    double pct = meta.porcentajeReal.clamp(0, 100);
    String? foto = meta.fotoBase64;
    final notesCtrl = TextEditingController(text: meta.descripcion);
    bool saving = false;
    final dateFmt = DateFormat('dd MMM yyyy · HH:mm');

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.48),
      transitionDuration: const Duration(milliseconds: 230),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, _) {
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
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    24,
                    18,
                    MediaQuery.viewInsetsOf(ctx).bottom + 24,
                  ),
                  child: Material(
                    color: AppTheme.cardBg,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.bsRadiusXl),
                      side: BorderSide(color: AppTheme.borderSubtle, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: StatefulBuilder(
                        builder: (modalCtx, setModalState) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            meta.titulo,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${meta.fasePlaneacion} · ${dateFmt.format(meta.fecha)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          Navigator.of(modalCtx).pop(),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                                if (foto != null && foto!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    onTap: () => _openPhotoLightbox(
                                      base64: foto!,
                                      title: meta.titulo,
                                      author: meta.reportadoPor,
                                      dateLabel: dateFmt.format(meta.fecha),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        base64Decode(foto!),
                                        height: 150,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Text(
                                  'Estado de la meta',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final opt in const [
                                      ('pendiente', 'Pendiente'),
                                      ('en_curso', 'En curso'),
                                      ('completado', 'Completada'),
                                    ])
                                      ChoiceChip(
                                        label: Text(opt.$2),
                                        selected: estado == opt.$1,
                                        onSelected: (_) => setModalState(() {
                                          estado = opt.$1;
                                          if (opt.$1 == 'completado') {
                                            pct = 100;
                                          } else if (opt.$1 == 'pendiente') {
                                            pct = 0;
                                          } else if (pct == 0 || pct == 100) {
                                            pct = 50;
                                          }
                                        }),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      'Avance',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const Spacer(),
                                    BsBadge(
                                      text: '${pct.round()}%',
                                      variant: estado == 'completado'
                                          ? BsVariant.success
                                          : estado == 'en_curso'
                                              ? BsVariant.info
                                              : BsVariant.secondary,
                                    ),
                                  ],
                                ),
                                Slider(
                                  value: pct,
                                  min: 0,
                                  max: 100,
                                  divisions: 20,
                                  activeColor: estado == 'completado'
                                      ? AppTheme.bsSuccess
                                      : AppTheme.bsAccent,
                                  onChanged: (v) => setModalState(() {
                                    pct = v;
                                    if (v >= 100) {
                                      estado = 'completado';
                                    } else if (v <= 0) {
                                      estado = 'pendiente';
                                    } else {
                                      estado = 'en_curso';
                                    }
                                  }),
                                ),
                                TextField(
                                  controller: notesCtrl,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Notas de campo',
                                    hintText:
                                        'Actualiza observaciones o bloqueos...',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    final captured =
                                        await showModalBottomSheet<String>(
                                      context: modalCtx,
                                      isScrollControlled: true,
                                      backgroundColor: AppTheme.cardBg,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(20),
                                        ),
                                      ),
                                      builder: (_) => const QuickPhotoSheet(
                                        title: 'Actualizar fotografía',
                                        preferBackCamera: true,
                                      ),
                                    );
                                    if (captured != null &&
                                        captured.isNotEmpty) {
                                      setModalState(() => foto = captured);
                                    }
                                  },
                                  icon: Icon(
                                    foto != null
                                        ? Icons.photo_camera_back_outlined
                                        : Icons.add_a_photo_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    foto != null
                                        ? 'Cambiar fotografía'
                                        : 'Adjuntar fotografía',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.bsDark,
                                    foregroundColor: AppTheme.inkOnDark,
                                    minimumSize: const Size(0, 46),
                                  ),
                                  onPressed: saving
                                      ? null
                                      : () async {
                                          setModalState(() => saving = true);
                                          try {
                                            await provider
                                                .actualizarAvanceObraProgress(
                                              avance: meta,
                                              estado: estado,
                                              porcentajeReal:
                                                  pct.roundToDouble(),
                                              descripcion:
                                                  notesCtrl.text.trim(),
                                              fotoBase64: foto,
                                            );
                                            HapticFeedback.mediumImpact();
                                            if (modalCtx.mounted) {
                                              Navigator.of(modalCtx).pop();
                                            }
                                          } catch (e) {
                                            setModalState(() => saving = false);
                                            if (mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  backgroundColor:
                                                      AppTheme.bsDanger,
                                                  content: Text(
                                                    'No se pudo guardar: $e',
                                                  ),
                                                ),
                                              );
                                            }
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    saving ? 'Guardando…' : 'Guardar cambios',
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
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

    notesCtrl.dispose();
  }

  Future<void> _openPhotoLightbox({
    required String base64,
    required String title,
    required String author,
    required String dateLabel,
  }) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, _) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 10 * curved.value,
            sigmaY: 10 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Material(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    elevation: 20,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 380),
                            child: InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 3.5,
                              child: Image.memory(
                                base64Decode(base64),
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Container(
                                  height: 180,
                                  color: AppTheme.wellBg,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$author · $dateLabel',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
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

  Future<void> _sendObraChatMessage(
    ObraModel obra, {
    String? fotoBase64,
    String? overrideText,
  }) async {
    if (_sendingChat) return;
    final text = (overrideText ?? _chatCtrl.text).trim();
    if (text.isEmpty && (fotoBase64 == null || fotoBase64.isEmpty)) return;
    setState(() => _sendingChat = true);
    try {
      await context.read<AppProvider>().enviarMensajeObra(
            obraId: obra.id,
            texto: text,
            fotoBase64: fotoBase64,
            autorRolOverride: 'SUPERVISOR',
          );
      if (overrideText == null) {
        _chatCtrl.clear();
      }
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsDanger,
            content: Text('No se pudo enviar: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingChat = false);
    }
  }

  Future<void> _captureAndSendSitePhoto(ObraModel obra) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final captured = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const QuickPhotoSheet(
        title: 'Fotografía de obra',
        preferBackCamera: true,
      ),
    );
    if (captured == null || captured.isEmpty || !mounted) return;
    final caption = _chatCtrl.text.trim();
    await _sendObraChatMessage(
      obra,
      fotoBase64: captured,
      overrideText: caption.isNotEmpty ? caption : 'Foto de avance en sitio',
    );
    if (caption.isNotEmpty) {
      _chatCtrl.clear();
    }
  }

  Widget _buildObraSection({
    required AppProvider provider,
    required ObraModel approvedObra,
  }) {
    final allMetas = provider.avancesObra
        .where((a) => a.obraId == approvedObra.id)
        .toList();
    final enCursoMetas =
        allMetas.where((a) => a.estado == 'en_curso').toList();
    final pendientesMetas =
        allMetas.where((a) => a.estado == 'pendiente').toList();
    final completadasMetas =
        allMetas.where((a) => a.estado == 'completado').toList();
    final faltantesCount = enCursoMetas.length + pendientesMetas.length;
    final avgProgress = allMetas.isEmpty
        ? 0.0
        : (allMetas.fold<double>(0, (acc, m) => acc + m.porcentajeReal) /
                allMetas.length)
            .clamp(0.0, 100.0);

    final visibleMetas = switch (_obraMetaTab) {
      0 => enCursoMetas,
      1 => pendientesMetas,
      _ => completadasMetas,
    };

    // Real-time chat messages for this site (chronological)
    final mensajes = provider.mensajesObra
        .where((m) => m.obraId == approvedObra.id)
        .toList();

    // Unified photo gallery combining site Avances + Admin/Supervisor chat photos
    final galleryItems = <({
      String id,
      String base64,
      String title,
      String author,
      bool isAdmin,
      DateTime fecha,
    })>[
      for (final a in allMetas)
        if (a.fotoBase64 != null && a.fotoBase64!.isNotEmpty)
          (
            id: 'av_${a.id}',
            base64: a.fotoBase64!,
            title: a.titulo,
            author: a.reportadoPor.toLowerCase().contains('admin')
                ? 'Admin'
                : 'Supervisor',
            isAdmin: a.reportadoPor.toLowerCase().contains('admin'),
            fecha: a.fecha,
          ),
      for (final m in mensajes)
        if (m.hasPhoto)
          (
            id: 'msg_${m.id}',
            base64: m.fotoBase64!,
            title: m.texto.isNotEmpty ? m.texto : 'Evidencia fotográfica',
            author: m.isAdmin ? 'Admin' : 'Supervisor',
            isAdmin: m.isAdmin,
            fecha: m.fecha,
          ),
    ]..sort((a, b) => b.fecha.compareTo(a.fecha));

    final presupuestos = provider.gastosTickets
        .where(
          (g) =>
              g.obraId == approvedObra.id && g.tipoGasto == 'PETICION_DINERO',
        )
        .take(5)
        .toList();
    final fmt = DateFormat('dd MMM · HH:mm');
    final moneyFmt = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

    return SingleChildScrollView(
      key: const ValueKey('supervisor_obra'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. SPRINT-STYLE HERO: METAS Y PROGRESO DE OBRA
          BsCard(
            bodyPadding: const EdgeInsets.all(16),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.bsAccentSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.flag_rounded,
                        color: AppTheme.bsAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 11),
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
                            'Progreso de metas de obra',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: allMetas.isEmpty
                            ? AppTheme.wellBg
                            : faltantesCount == 0
                                ? AppTheme.bsSuccess.withValues(alpha: 0.14)
                                : AppTheme.bsWarning.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        allMetas.isEmpty
                            ? 'SIN METAS'
                            : faltantesCount == 0
                                ? 'AL DÍA'
                                : 'FALTAN $faltantesCount',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: allMetas.isEmpty
                              ? AppTheme.textSecondary
                              : faltantesCount == 0
                                  ? AppTheme.bsSuccess
                                  : AppTheme.bsWarning,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${avgProgress.round()}%',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '${completadasMetas.length} de ${allMetas.length} completadas',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: avgProgress / 100.0),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: val.clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: AppTheme.wellBg,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        avgProgress >= 100
                            ? AppTheme.bsSuccess
                            : AppTheme.bsAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _miniSprintStat(
                      'En curso',
                      enCursoMetas.length,
                      AppTheme.bsAccent,
                    ),
                    const SizedBox(width: 8),
                    _miniSprintStat(
                      'Pendientes',
                      pendientesMetas.length,
                      AppTheme.bsWarning,
                    ),
                    const SizedBox(width: 8),
                    _miniSprintStat(
                      'Completadas',
                      completadasMetas.length,
                      AppTheme.bsSuccess,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.bsDark,
                          foregroundColor: AppTheme.inkOnDark,
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => _openSubirAvanceSheet(approvedObra),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Meta / Avance',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          side: BorderSide(color: AppTheme.bsAccent),
                          foregroundColor: AppTheme.bsAccent,
                        ),
                        onPressed: () =>
                            _openSolicitarPresupuestoSheet(approvedObra),
                        icon: const Icon(Icons.request_quote_outlined, size: 17),
                        label: const Text(
                          'Presupuesto',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. TABLERO DE METAS (ESTILO SPRINTS: EN CURSO / PENDIENTES / COMPLETADAS)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _metaFilterChip(
                  index: 0,
                  label: 'En curso',
                  count: enCursoMetas.length,
                  accent: AppTheme.bsAccent,
                ),
                const SizedBox(width: 8),
                _metaFilterChip(
                  index: 1,
                  label: 'Pendientes',
                  count: pendientesMetas.length,
                  accent: AppTheme.bsWarning,
                ),
                const SizedBox(width: 8),
                _metaFilterChip(
                  index: 2,
                  label: 'Completadas',
                  count: completadasMetas.length,
                  accent: AppTheme.bsSuccess,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            child: visibleMetas.isEmpty
                ? BsCard(
                    key: ValueKey('empty_meta_$_obraMetaTab'),
                    bodyPadding: const EdgeInsets.all(16),
                    body: Text(
                      _obraMetaTab == 0
                          ? 'No hay metas en curso ahora. Toca "Meta / Avance" para iniciar una o mueve una pendiente.'
                          : _obraMetaTab == 1
                              ? 'Sin metas pendientes en cola.'
                              : 'Aún no hay metas completadas en esta obra.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                : Column(
                    key: ValueKey('list_meta_$_obraMetaTab'),
                    children: [
                      for (int i = 0; i < visibleMetas.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _buildMetaSprintCard(visibleMetas[i], fmt),
                      ],
                    ],
                  ),
          ),

          const SizedBox(height: 18),

          // 3. CARRUSEL DE FOTOGRAFÍAS (SUPERVISOR + ADMIN)
          Row(
            children: [
              Icon(Icons.photo_library_outlined,
                  size: 17, color: AppTheme.bsAccent),
              const SizedBox(width: 7),
              Text(
                'Galería de obra',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              BsBadge(
                text: '${galleryItems.length}',
                variant: BsVariant.secondary,
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                onPressed: _sendingChat
                    ? null
                    : () => _captureAndSendSitePhoto(approvedObra),
                icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                label: const Text(
                  'Subir foto',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (galleryItems.isEmpty)
            BsCard(
              bodyPadding: const EdgeInsets.all(16),
              body: Row(
                children: [
                  Icon(
                    Icons.collections_outlined,
                    size: 22,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Las fotos que subas o las que envíe el Administrador aparecerán aquí en carrusel.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 158,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: galleryItems.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final item = galleryItems[idx];
                  final dateLabel = fmt.format(item.fecha);
                  return GestureDetector(
                    onTap: () => _openPhotoLightbox(
                      base64: item.base64,
                      title: item.title,
                      author: item.author,
                      dateLabel: dateLabel,
                    ),
                    child: Container(
                      width: 164,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderSubtle),
                        color: AppTheme.cardBg,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            base64Decode(item.base64),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppTheme.wellBg,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: (item.isAdmin
                                        ? AppTheme.bsAccent
                                        : AppTheme.bsDark)
                                    .withValues(alpha: 0.88),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.author,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(9, 18, 9, 8),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.78),
                                  ],
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    dateLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color:
                                          Colors.white.withValues(alpha: 0.82),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 18),

          // 4. CONVERSACIÓN ADMIN <-> SUPERVISOR
          BsCard(
            header: Row(
              children: [
                Icon(Icons.forum_outlined, size: 16, color: AppTheme.bsAccent),
                const SizedBox(width: 8),
                Text(
                  'Chat con Administrador',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                BsBadge(
                  text: '${mensajes.length}',
                  variant: BsVariant.secondary,
                ),
              ],
            ),
            bodyPadding: const EdgeInsets.all(12),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mensajes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Inicia una conversación con el Administrador sobre avances, instrucciones o dudas de esta obra.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 270),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: mensajes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final msg = mensajes[idx];
                        return _buildObraChatBubble(msg, fmt);
                      },
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Adjuntar foto',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.wellBg,
                        foregroundColor: AppTheme.bsAccent,
                      ),
                      onPressed: _sendingChat
                          ? null
                          : () => _captureAndSendSitePhoto(approvedObra),
                      icon: const Icon(Icons.camera_alt_outlined, size: 19),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _chatCtrl,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) =>
                            _sendObraChatMessage(approvedObra),
                        decoration: InputDecoration(
                          hintText: 'Mensaje al Administrador...',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          filled: true,
                          fillColor: AppTheme.wellBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Enviar',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.bsDark,
                        foregroundColor: AppTheme.inkOnDark,
                      ),
                      onPressed: _sendingChat
                          ? null
                          : () => _sendObraChatMessage(approvedObra),
                      icon: _sendingChat
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.inkOnDark,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 5. PRESUPUESTOS (SOLO SI HAY SOLICITUDES REGISTRADAS)
          if (presupuestos.isNotEmpty) ...[
            const SizedBox(height: 14),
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
              bodyPadding: EdgeInsets.zero,
              body: Column(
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

          const SizedBox(height: 16),

          // 6. MINIATURA DE GEOCERCA PARA CHECK-IN AL FINAL (SOLO LECTURA)
          BsCard(
            header: Row(
              children: [
                Icon(Icons.location_on_outlined,
                    size: 16, color: AppTheme.bsDanger),
                const SizedBox(width: 8),
                Text(
                  'Geocerca de Check-In',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                BsBadge(
                  text: '${approvedObra.radioMetros.round()} m',
                  variant: BsVariant.info,
                ),
              ],
            ),
            bodyPadding: const EdgeInsets.all(12),
            body: GeofenceMapThumbnail(
              latitude: approvedObra.latitud,
              longitude: approvedObra.longitud,
              radiusMeters: approvedObra.radioMetros,
              height: 165,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniSprintStat(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.wellBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              label,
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

  Widget _metaFilterChip({
    required int index,
    required String label,
    required int count,
    required Color accent,
  }) {
    final selected = _obraMetaTab == index;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppType.captionStrong.copyWith(
              fontSize: 13,
              color: selected ? Colors.white : AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: 0.22)
                  : AppTheme.wellBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: AppType.captionStrong.copyWith(
                fontSize: 11,
                color: selected ? Colors.white : AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: () => setState(() => _obraMetaTab = index),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: selected
            ? AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.bsAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: content,
              )
            : LiquidGlassContainer(
                borderRadius: 999,
                child: Center(child: content),
              ),
      ),
    );
  }

  Widget _buildMetaSprintCard(AvanceObraModel meta, DateFormat fmt) {
    final accentColor = meta.estado == 'completado'
        ? AppTheme.bsSuccess
        : meta.estado == 'en_curso'
            ? AppTheme.bsAccent
            : AppTheme.bsWarning;

    return BsCard(
      bodyPadding: EdgeInsets.zero,
      body: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openMetaDetailModal(meta),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meta.fotoBase64 != null &&
                      meta.fotoBase64!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        base64Decode(meta.fotoBase64!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.titulo,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${meta.fasePlaneacion} · ${fmt.format(meta.fecha)}',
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
                    text: '${meta.porcentajeReal.round()}%',
                    variant: meta.estado == 'completado'
                        ? BsVariant.success
                        : meta.estado == 'en_curso'
                            ? BsVariant.info
                            : BsVariant.warning,
                  ),
                ],
              ),
              if (meta.descripcion.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  meta.descripcion,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (meta.porcentajeReal / 100.0).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppTheme.wellBg,
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Toca para editar',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (meta.estado == 'pendiente')
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () => _quickMoveMetaEstado(meta, 'en_curso'),
                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: const Text(
                        'Iniciar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else if (meta.estado == 'en_curso')
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppTheme.bsSuccess,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () =>
                          _quickMoveMetaEstado(meta, 'completado'),
                      icon: const Icon(Icons.check_circle_outline_rounded,
                          size: 16),
                      label: const Text(
                        'Completar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppTheme.textSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () => _quickMoveMetaEstado(meta, 'en_curso'),
                      icon: const Icon(Icons.replay_rounded, size: 15),
                      label: const Text(
                        'Reabrir',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildObraChatBubble(MensajeObraModel msg, DateFormat fmt) {
    final isMine = msg.isSupervisor;
    final bubbleBg = isMine ? AppTheme.bsDark : AppTheme.wellBg;
    final textColor = isMine ? AppTheme.inkOnDark : AppTheme.textPrimary;
    final metaColor = isMine
        ? AppTheme.inkOnDark.withValues(alpha: 0.72)
        : AppTheme.textSecondary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: bubbleBg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isMine ? 14 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 14),
            ),
            border: isMine ? null : Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                msg.isAdmin ? 'Administrador' : 'Supervisor',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isMine ? AppTheme.inkOnDark.withValues(alpha: 0.8) : AppTheme.bsAccent,
                ),
              ),
              if (msg.hasPhoto) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _openPhotoLightbox(
                    base64: msg.fotoBase64!,
                    title: msg.texto.isNotEmpty
                        ? msg.texto
                        : 'Fotografía compartida',
                    author: msg.isAdmin ? 'Administrador' : 'Supervisor',
                    dateLabel: fmt.format(msg.fecha),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      base64Decode(msg.fotoBase64!),
                      width: 220,
                      height: 125,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
              if (msg.texto.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  msg.texto,
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  fmt.format(msg.fecha),
                  style: TextStyle(fontSize: 10, color: metaColor),
                ),
              ),
            ],
          ),
        ),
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
      asistencias: provider.asistencias,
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
            shrinkWrap: true,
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
