import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/network_status_badge.dart';

/// Minimalist, uncluttered Capataz workspace aligned with Cosmic Light / Hallmark Dusk.
/// Three clean sections: Personal (with modal enrollment), Obra (geofence & hours), Asistencias (read-only).
class CapatazScreen extends StatefulWidget {
  const CapatazScreen({super.key});

  @override
  State<CapatazScreen> createState() => _CapatazScreenState();
}

class _CapatazScreenState extends State<CapatazScreen> {
  int _activeSection = 0; // 0 = Personal, 1 = Obra, 2 = Asistencias

  // Obra geofence / schedule state
  double _radioMetros = 100;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  String _horaEntrada = '08:00';
  String _horaSalida = '17:00';
  bool _obraFieldsLoaded = false;
  bool _isSavingObra = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_obraFieldsLoaded) {
      final obra = context.read<AppProvider>().activeObra;
      _syncObraFields(obra);
      _obraFieldsLoaded = true;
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

  Future<void> _enrolarRostroExistente(EmpleadoModel empleado) async {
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
      await context.read<AppProvider>().actualizarEmpleado(
            empleado.copyWith(
              perfilFacialRegistrado: true,
              fotoBase64: result.photoBase64 ?? empleado.fotoBase64,
              faceDescriptor: result.faceDescriptor,
              faceTemplates: result.faceTemplates,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsSuccess,
            content: Text(
              'Biometría facial actualizada para ${empleado.nombre}.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _abrirAltaTrabajadorSheet() async {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController();
    final puestoCtrl = TextEditingController();
    final cuadrillaCtrl = TextEditingController();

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
                              'Nuevo trabajador',
                              style: TextStyle(
                                fontSize: 18,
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
                      TextFormField(
                        controller: puestoCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Puesto (ej. Oficial Albañil)',
                          prefixIcon: Icon(Icons.work_outline_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Ingresa el puesto'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: cuadrillaCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Cuadrilla (ej. Cuadrilla A)',
                          prefixIcon: Icon(Icons.engineering_outlined),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Ingresa la cuadrilla'
                            : null,
                      ),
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
                              ? 'Biometría facial lista (toca para repetir)'
                              : 'Capturar 5 fotos faciales (requerido)',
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
                                  final provider = context.read<AppProvider>();
                                  await provider.crearEmpleado(
                                    nombre: nombreCtrl.text,
                                    puesto: puestoCtrl.text,
                                    cuadrilla: cuadrillaCtrl.text,
                                    obraId: provider.activeObra.id,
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
                                        backgroundColor: AppTheme.bsSuccess,
                                        content: const Text(
                                          'Trabajador dado de alta correctamente.',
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
                                        content: Text('Error al guardar: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(
                          saving ? 'Guardando…' : 'Guardar trabajador',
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
    puestoCtrl.dispose();
    cuadrillaCtrl.dispose();
  }

  Future<void> _pickHora({required bool isEntrada}) async {
    final current = isEntrada ? _horaEntrada : _horaSalida;
    final parts = current.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '8') ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      final formatted =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isEntrada) {
          _horaEntrada = formatted;
        } else {
          _horaSalida = formatted;
        }
      });
    }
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
          content: const Text('Coordenadas actualizadas con el GPS actual.'),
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

  Future<void> _guardarParametrosObra() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: const Text('Ingresa coordenadas válidas de latitud y longitud.'),
        ),
      );
      return;
    }

    setState(() => _isSavingObra = true);
    try {
      final provider = context.read<AppProvider>();
      final updated = provider.activeObra.copyWith(
        latitud: lat,
        longitud: lng,
        radioMetros: _radioMetros.roundToDouble(),
        horaEntrada: _horaEntrada,
        horaSalida: _horaSalida,
      );
      await provider.guardarObra(updated);

      if (!mounted) return;
      setState(() => _isSavingObra = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: const Text('Parámetros de obra guardados.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingObra = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('Error al actualizar obra: $e'),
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

  Future<void> _volverAKiosco() async {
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
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/capataz'),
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
              'Capataz',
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
            tooltip: 'Sincronizar ahora',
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
          // Quiet single-line summary + minimalist 3-way segmented switcher
          if (!keyboardOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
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
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  _CapatazSegment(
                    label: 'Personal',
                    selected: _activeSection == 0,
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _activeSection = 0);
                    },
                  ),
                  _CapatazSegment(
                    label: 'Obra',
                    selected: _activeSection == 1,
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _activeSection = 1);
                    },
                  ),
                  _CapatazSegment(
                    label: 'Asistencias',
                    selected: _activeSection == 2,
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _activeSection = 2);
                    },
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: switch (_activeSection) {
                0 => _buildPersonalSection(trabajadores),
                1 => _buildObraSection(),
                _ => _buildAsistenciasSection(asistencias),
              },
            ),
          ),

          KeyboardSafeActionBar(
            label: 'Cerrar sesión',
            compactLabel: 'Cerrar sesión',
            icon: Icons.logout_rounded,
            destructive: true,
            isKeyboardOpen: keyboardOpen,
            onPressed: _volverAKiosco,
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalSection(List<EmpleadoModel> trabajadores) {
    return ListView(
      key: const ValueKey('capataz_personal'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ElevatedButton.icon(
          onPressed: _abrirAltaTrabajadorSheet,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: const Text('Nuevo trabajador'),
        ),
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
      onTap: () => _enrolarRostroExistente(emp),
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
                Icons.face_retouching_natural_rounded,
                size: 19,
                color: AppTheme.bsAccent,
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

  Widget _buildObraSection() {
    return SingleChildScrollView(
      key: const ValueKey('capataz_obra'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _latCtrl,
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
          Row(
            children: [
              Expanded(
                child: _TimeSelectorCard(
                  label: 'Entrada',
                  timeText: _horaEntrada,
                  icon: Icons.wb_sunny_outlined,
                  onTap: () => _pickHora(isEntrada: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeSelectorCard(
                  label: 'Salida',
                  timeText: _horaSalida,
                  icon: Icons.nights_stay_outlined,
                  onTap: () => _pickHora(isEntrada: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isSavingObra ? null : _guardarParametrosObra,
            icon: _isSavingObra
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.inkOnDark,
                    ),
                  )
                : const Icon(Icons.check_rounded, size: 19),
            label: const Text('Guardar cambios'),
          ),
        ],
      ),
    );
  }

  Widget _buildAsistenciasSection(List<AsistenciaModel> asistencias) {
    final fmt = DateFormat('dd MMM · HH:mm');
    return ListView(
      key: const ValueKey('capataz_asistencias'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Solo lectura · Registro inmutable',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (asistencias.isEmpty)
          BsCard(
            body: Text(
              'Aún no hay registros de asistencia en esta obra.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          BsCard(
            bodyPadding: EdgeInsets.zero,
            body: Column(
              children: [
                for (int i = 0; i < asistencias.length; i++) ...[
                  if (i > 0) const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: asistencias[i].esEntrada
                                ? AppTheme.bsSuccessSoft
                                : AppTheme.bsWarningSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            asistencias[i].esEntrada
                                ? Icons.login_rounded
                                : Icons.logout_rounded,
                            size: 18,
                            color: asistencias[i].esEntrada
                                ? AppTheme.bsSuccess
                                : AppTheme.bsWarning,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                asistencias[i].empleadoNombre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                '${asistencias[i].tipo} · ${fmt.format(asistencias[i].timestamp)} · ${asistencias[i].distanciaMetros.toStringAsFixed(0)} m',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (asistencias[i].hasPendingWrites)
                          const BsBadge(
                            text: 'Pendiente',
                            variant: BsVariant.warning,
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CapatazSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CapatazSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppTheme.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected ? AppTheme.bsShadowSm : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeSelectorCard extends StatelessWidget {
  final String label;
  final String timeText;
  final IconData icon;
  final VoidCallback onTap;

  const _TimeSelectorCard({
    required this.label,
    required this.timeText,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderSubtle),
          boxShadow: AppTheme.bsShadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              timeText,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
