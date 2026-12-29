import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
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

/// Minimalist Supervisor workspace aligned with Cosmic Light / Hallmark Dusk.
/// - Personal: worker roster + request creation/edits/biometrics (sent for Admin approval)
/// - Obra: geofence & schedule proposal (sent for Admin approval; current approved state stays active)
/// - Asistencias: traffic-light Check-In / Check-Out board grouped by worker name (read-only)
class SupervisorScreen extends StatefulWidget {
  const SupervisorScreen({super.key});

  @override
  State<SupervisorScreen> createState() => _SupervisorScreenState();
}

class _SupervisorScreenState extends State<SupervisorScreen> {
  int _activeSection = 0; // 0 = Personal, 1 = Obra, 2 = Asistencias
  int _sectionDirection = 1;
  DateTime _selectedAttendanceDate = DateTime.now();

  // Proposed obra geofence / schedule state (kept local until approved by Admin)
  double _radioMetros = 100;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  String _horaEntrada = '08:00';
  String _horaSalida = '17:00';
  String? _loadedObraSnapshotKey;
  bool _isSendingObraRequest = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final obra = context.read<AppProvider>().activeObra;
    final key =
        '${obra.id}|${obra.latitud}|${obra.longitud}|${obra.radioMetros}|${obra.horaEntrada}|${obra.horaSalida}';
    if (_loadedObraSnapshotKey != key) {
      _syncObraFields(obra);
      _loadedObraSnapshotKey = key;
    }
  }

  void _syncObraFields(ObraModel obra) {
    _radioMetros = obra.radioMetros.clamp(30.0, 250.0);
    _latCtrl.text = obra.latitud.toStringAsFixed(6);
    _lngCtrl.text = obra.longitud.toStringAsFixed(6);
    _horaEntrada = obra.horaEntrada;
    _horaSalida = obra.horaSalida;
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  void _switchSection(int next) {
    if (next == _activeSection) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _sectionDirection = next > _activeSection ? 1 : -1;
      _activeSection = next;
    });
  }

  Future<void> _abrirAccionesTrabajador(EmpleadoModel empleado) async {
    await showModalBottomSheet<void>(
      context: context,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            empleado.nombre,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            '${empleado.puesto} · ${empleado.cuadrilla}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _solicitarEditarTrabajadorSheet(empleado);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Solicitar cambio de datos'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _solicitarBiometriaTrabajador(empleado);
                  },
                  icon: const Icon(
                    Icons.face_retouching_natural_rounded,
                    size: 18,
                  ),
                  label: const Text('Solicitar actualización facial'),
                ),
              ],
            ),
          ),
        );
      },
    );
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

  Future<void> _usarUbicacionActual() async {
    final provider = context.read<AppProvider>();
    await provider.refreshLocation();
    if (!mounted) return;

    final lat = provider.location.latitud;
    final lng = provider.location.longitud;
    if (lat != null && lng != null) {
      setState(() {
        _latCtrl.text = lat.toStringAsFixed(6);
        _lngCtrl.text = lng.toStringAsFixed(6);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: const Text('Coordenadas cargadas. Envíalas a aprobación.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsWarning,
          content: Text(
            provider.location.error ??
                'No se obtuvo señal GPS. Puedes editarlas manualmente.',
          ),
        ),
      );
    }
  }

  Future<void> _enviarSolicitudObra() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final lat = double.tryParse(_latCtrl.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngCtrl.text.trim().replaceAll(',', '.'));
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content:
              const Text('Ingresa coordenadas válidas de latitud y longitud.'),
        ),
      );
      return;
    }

    setState(() => _isSendingObraRequest = true);
    try {
      final provider = context.read<AppProvider>();
      await provider.solicitarCambioObra(
        actual: provider.activeObra,
        latitud: lat,
        longitud: lng,
        radioMetros: _radioMetros.roundToDouble(),
        horaEntrada: _horaEntrada,
        horaSalida: _horaSalida,
      );

      // Revert editor fields to the active approved state so Supervisor sees
      // that current live parameters stay unchanged until approved
      _syncObraFields(provider.activeObra);

      if (!mounted) return;
      setState(() => _isSendingObraRequest = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: const Text(
            'Solicitud confirmada y enviada al Administrador. Los valores vigentes se mantienen hasta su aprobación.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSendingObraRequest = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          duration: const Duration(seconds: 5),
          content: Text('No se pudo enviar la solicitud al servidor: $e'),
        ),
      );
    }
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
            tooltip: 'Registrar gasto de obra',
            onPressed: () => context.push('/gastos/nuevo'),
            icon: Icon(Icons.receipt_long_outlined, color: AppTheme.textPrimary),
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
          if (!keyboardOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Text(
                    'Presentes hoy: $presentes de ${trabajadores.length}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${obra.horaEntrada}–${obra.horaSalida}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: EdgeInsets.fromLTRB(16, keyboardOpen ? 10 : 6, 16, 10),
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
                0 => _buildPersonalSection(trabajadores, solicitudesObra),
                1 => _buildObraSection(obra, solicitudesObra),
                _ => _buildAsistenciasSection(
                    provider,
                    trabajadores,
                    asistencias,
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

  Widget _buildPersonalSection(
    List<EmpleadoModel> trabajadores,
    List<SolicitudCambioModel> solicitudesObra,
  ) {
    final workerRequests = solicitudesObra
        .where((s) => s.tipo != SolicitudCambioModel.tipoObraConfig)
        .take(5)
        .toList();

    return ListView(
      key: const ValueKey('supervisor_personal'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ElevatedButton.icon(
          onPressed: _abrirAltaTrabajadorSheet,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: const Text('Solicitar alta de trabajador'),
        ),
        if (workerRequests.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildRequestsCard('Solicitudes de personal', workerRequests),
        ],
        const SizedBox(height: 14),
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
                  _buildWorkerRow(trabajadores[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWorkerRow(EmpleadoModel emp) {
    final enrolled = emp.hasFaceDescriptor;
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
      onTap: () => _abrirAccionesTrabajador(emp),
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
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (!enrolled)
              const BsBadge(text: 'Sin rostro', variant: BsVariant.warning)
            else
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

  Widget _initialsCircle(String initials) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: AppTheme.wellBg,
      child: Text(
        initials,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildObraSection(
    ObraModel approvedObra,
    List<SolicitudCambioModel> solicitudesObra,
  ) {
    final obraRequests = solicitudesObra
        .where((s) => s.tipo == SolicitudCambioModel.tipoObraConfig)
        .take(4)
        .toList();

    return SingleChildScrollView(
      key: const ValueKey('supervisor_obra'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BsAlert(
            variant: BsVariant.info,
            icon: Icons.verified_user_outlined,
            message:
                'Estado vigente aprobado: ${approvedObra.horaEntrada}–${approvedObra.horaSalida} · ${approvedObra.radioMetros.round()} m. Los cambios requieren aprobación del Administrador.',
          ),
          const SizedBox(height: 12),
          BsCard(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Radio de geocerca',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    BsBadge(
                      text: '${_radioMetros.round()} m',
                      variant: BsVariant.dark,
                    ),
                  ],
                ),
                Slider(
                  value: _radioMetros,
                  min: 30,
                  max: 250,
                  divisions: 22,
                  activeColor: AppTheme.bsAccent,
                  onChanged: (val) => setState(() => _radioMetros = val),
                ),
                const SizedBox(height: 8),
                GeofenceMapPicker(
                  latitude: double.tryParse(_latCtrl.text.trim()) ??
                      approvedObra.latitud,
                  longitude: double.tryParse(_lngCtrl.text.trim()) ??
                      approvedObra.longitud,
                  radiusMeters: _radioMetros,
                  onUseCurrentGps: _usarUbicacionActual,
                  onLocationSelected: (lat, lng) {
                    setState(() {
                      _latCtrl.text = lat.toStringAsFixed(6);
                      _lngCtrl.text = lng.toStringAsFixed(6);
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _latCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Latitud'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _lngCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration:
                            const InputDecoration(labelText: 'Longitud'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _usarUbicacionActual,
                  icon: const Icon(Icons.my_location_rounded, size: 17),
                  label: const Text('Usar ubicación GPS actual'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (ctx) {
              final turnos = ctx.watch<AppProvider>().catalogos.turnos;
              final matched = ctx
                  .read<AppProvider>()
                  .catalogos
                  .findTurnoByHorario(_horaEntrada, _horaSalida);
              return BsCard(
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Turno oficial de obra',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: matched?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Seleccionar turno (catálogo RH)',
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                      hint: Text('Actual: $_horaEntrada–$_horaSalida'),
                      items: turnos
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
                        final found =
                            turnos.where((t) => t.id == val).firstOrNull;
                        if (found != null) {
                          setState(() {
                            _horaEntrada = found.horaEntrada;
                            _horaSalida = found.horaSalida;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        BsBadge(
                          text: 'Entrada: $_horaEntrada',
                          variant: BsVariant.success,
                        ),
                        BsBadge(
                          text: 'Salida: $_horaSalida',
                          variant: BsVariant.info,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isSendingObraRequest ? null : _enviarSolicitudObra,
            icon: _isSendingObraRequest
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.inkOnDark,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: const Text('Enviar cambios a aprobación'),
          ),
          if (obraRequests.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildRequestsCard('Solicitudes de obra', obraRequests),
          ],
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

  Widget _buildAsistenciasSection(
    AppProvider provider,
    List<EmpleadoModel> trabajadores,
    List<dynamic> asistencias,
  ) {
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

    return KeyedSubtree(
      key: const ValueKey('supervisor_asistencias'),
      child: Column(
        children: [
          AttendanceStatusBoard(
            selectedDate: _selectedAttendanceDate,
            onDateChanged: (d) => setState(() => _selectedAttendanceDate = d),
            rows: rows,
            showObraName: false,
            isAdmin: false,
          ),
          if (pendingOvertime.isNotEmpty) ...[
            const SizedBox(height: 12),
            BsCard(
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
                                  '${s.fechaClave} · ${s.origen == 'DETECTADO_SALIDA_TARDIA' ? 'Salida tardía detectada' : 'Check-in extra'}',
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
          ],
          if (dayEventualities.isNotEmpty) ...[
            const SizedBox(height: 12),
            BsCard(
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
          ],
        ],
      ),
    );
  }
}
