import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/face_enrollment_sheet.dart';
import '../widgets/network_status_badge.dart';

class CapatazScreen extends StatefulWidget {
  const CapatazScreen({super.key});

  @override
  State<CapatazScreen> createState() => _CapatazScreenState();
}

class _CapatazScreenState extends State<CapatazScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // CREATE Empleado form controllers
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _puestoCtrl = TextEditingController();
  final _cuadrillaCtrl = TextEditingController();
  String? _capturedPhotoBase64;
  List<double>? _capturedFaceDescriptor;
  List<List<double>>? _capturedFaceTemplates;
  bool _perfilFacialCapturado = false;
  bool _isSavingEmpleado = false;

  // UPDATE Obra geofence/schedule state
  double _radioMetros = 100;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  String _horaEntrada = '08:00';
  String _horaSalida = '17:00';
  bool _obraFieldsLoaded = false;
  bool _isSavingObra = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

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
    _tabController.dispose();
    _nombreCtrl.dispose();
    _puestoCtrl.dispose();
    _cuadrillaCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _capturarPerfilFacial() async {
    final result = await showModalBottomSheet<FaceCaptureResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FaceEnrollmentSheet(
        workerName:
            _nombreCtrl.text.trim().isEmpty ? null : _nombreCtrl.text.trim(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _perfilFacialCapturado = true;
        _capturedPhotoBase64 = result.photoBase64;
        _capturedFaceDescriptor = result.faceDescriptor;
        _capturedFaceTemplates = result.faceTemplates;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.greenSuccess,
          content: Text(result.summary),
        ),
      );
    }
  }

  Future<void> _vincularHuellaExistente(EmpleadoModel empleado) async {
    final res =
        await context.read<AppProvider>().vincularHuellaEmpleado(empleado);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            res.success ? AppTheme.greenSuccess : AppTheme.orangeAction,
        content: Text(res.message),
      ),
    );
  }

  Future<void> _enrolarRostroExistente(EmpleadoModel empleado) async {
    final result = await showModalBottomSheet<FaceCaptureResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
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
            backgroundColor: AppTheme.greenSuccess,
            content: Text(
              'Biometría facial actualizada para ${empleado.nombre}.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _guardarNuevoEmpleado() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_perfilFacialCapturado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.orangeAction,
          content: Text(
            'Captura primero la foto/perfil facial del trabajador antes de guardar.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSavingEmpleado = true);
    try {
      final provider = context.read<AppProvider>();
      await provider.crearEmpleado(
        nombre: _nombreCtrl.text,
        puesto: _puestoCtrl.text,
        cuadrilla: _cuadrillaCtrl.text,
        obraId: provider.activeObra.id,
        perfilFacialRegistrado: true,
        fotoBase64: _capturedPhotoBase64,
        faceDescriptor: _capturedFaceDescriptor,
        faceTemplates: _capturedFaceTemplates,
      );

      if (!mounted) return;
      _nombreCtrl.clear();
      _puestoCtrl.clear();
      _cuadrillaCtrl.clear();
      setState(() {
        _perfilFacialCapturado = false;
        _capturedPhotoBase64 = null;
        _capturedFaceDescriptor = null;
        _capturedFaceTemplates = null;
        _isSavingEmpleado = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.greenSuccess,
          content: Text('Empleado registrado en Firestore correctamente.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingEmpleado = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text('Error al registrar empleado: $e'),
        ),
      );
    }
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
        const SnackBar(
          backgroundColor: AppTheme.greenSuccess,
          content: Text('Coordenadas actualizadas con el GPS actual.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.orangeAction,
          content: Text(
            provider.location.error ??
                'No se obtuvo señal GPS. Puedes editar las coordenadas manualmente.',
          ),
        ),
      );
    }
  }

  Future<void> _guardarParametrosObra() async {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text('Ingresa coordenadas válidas de latitud y longitud.'),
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
        const SnackBar(
          backgroundColor: AppTheme.greenSuccess,
          content: Text('Geocerca y horarios actualizados en Firestore.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingObra = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.redDanger,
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
        backgroundColor:
            res.success ? AppTheme.greenSuccess : AppTheme.orangeAction,
        content: Text(res.message),
      ),
    );
  }

  Future<void> _volverAKiosco() async {
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) context.go('/kiosco');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final presentes = provider.trabajadoresPresentesHoyObraActiva;
    final totalPersonal = provider.empleadosObraActiva.length;
    final asistencias = provider.asistenciasObraActiva;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Panel Operativo — Capataz',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            Text(
              obra.nombre,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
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
            Tab(icon: Icon(Icons.person_add_alt_1_rounded), text: 'ALTA'),
            Tab(icon: Icon(Icons.radar_rounded), text: 'GEOCERCA'),
            Tab(icon: Icon(Icons.fact_check_rounded), text: 'ASISTENCIAS'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Top KPIs Strip + Manual Sync Action
          Container(
            color: AppTheme.navyPrimary.withValues(alpha: 0.06),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        icon: Icons.groups_rounded,
                        color: AppTheme.greenSuccess,
                        label: 'Presentes Hoy',
                        value: '$presentes / $totalPersonal',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiTile(
                        icon: provider.isOnline
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_off_rounded,
                        color: provider.pendingSyncCount > 0 || !provider.isOnline
                            ? AppTheme.orangeAction
                            : AppTheme.navyPrimary,
                        label: 'Sincronización',
                        value: provider.pendingSyncCount > 0
                            ? '${provider.pendingSyncCount} pendientes'
                            : (provider.isOnline ? 'Al día' : 'Modo Local'),
                      ),
                    ),
                  ],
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
                // TAB 1: CREATE Empleado
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Alta de Nuevo Trabajador',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.navyPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Se asignará automáticamente a ${obra.nombre} (${obra.id}).',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _nombreCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nombre completo',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                          validator: (v) => (v == null || v.trim().length < 3)
                              ? 'Ingresa el nombre completo'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _puestoCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Puesto (ej. Oficial Albañil, Fierrero)',
                            prefixIcon: Icon(Icons.work_outline_rounded),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Ingresa el puesto'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _cuadrillaCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Cuadrilla (ej. Cuadrilla A - Obra Negra)',
                            prefixIcon: Icon(Icons.engineering_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Ingresa la cuadrilla'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Facial Profile Capture Card
                        Card(
                          color: _perfilFacialCapturado
                              ? AppTheme.greenSoft
                              : Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    if (_capturedPhotoBase64 != null)
                                      CircleAvatar(
                                        radius: 26,
                                        backgroundImage: MemoryImage(
                                          base64Decode(_capturedPhotoBase64!),
                                        ),
                                      )
                                    else
                                      CircleAvatar(
                                        radius: 26,
                                        backgroundColor: _perfilFacialCapturado
                                            ? AppTheme.greenSuccess
                                            : AppTheme.navyPrimary,
                                        child: Icon(
                                          _perfilFacialCapturado
                                              ? Icons.verified_rounded
                                              : Icons.camera_front_rounded,
                                          color: Colors.white,
                                        ),
                                      ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _perfilFacialCapturado
                                                ? 'Perfil facial capturado'
                                                : 'Foto / Perfil Facial (Requerido)',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Captura una fotografía frontal o enrolamiento biométrico.',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _capturarPerfilFacial,
                                  icon: const Icon(Icons.camera_alt_rounded),
                                  label: Text(
                                    _perfilFacialCapturado
                                        ? 'Volver a Capturar Foto Facial'
                                        : 'Capturar Foto / Perfil Facial',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.greenSuccess,
                            minimumSize: const Size(double.infinity, 58),
                          ),
                          onPressed:
                              _isSavingEmpleado ? null : _guardarNuevoEmpleado,
                          icon: _isSavingEmpleado
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: const Text('GUARDAR TRABAJADOR EN OBRA'),
                        ),
                        const Divider(height: 32),
                        const Text(
                          'Personal en Obra — Biometría Facial y Huella',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.navyPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Nota Android: el sensor de huella valida las huellas registradas en Ajustes de este equipo (ideal para perfiles vinculados en dispositivo propio o pruebas).',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...provider.empleadosObraActiva.map((emp) {
                          final enrolled = emp.hasFaceDescriptor;
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: enrolled
                                    ? AppTheme.greenSuccess
                                    : AppTheme.navyPrimary,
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
                                '${enrolled ? 'Rostro (${emp.enrolledTemplateCount > 0 ? '${emp.enrolledTemplateCount}x' : '1x'})' : 'Sin rostro'} • ${emp.huellaVinculada ? 'Huella OK' : 'Sin huella'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: enrolled || emp.huellaVinculada
                                      ? AppTheme.greenSuccess
                                      : AppTheme.orangeAction,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Capturar / Actualizar Rostro',
                                    icon: Icon(
                                      Icons.face_retouching_natural_rounded,
                                      color: enrolled
                                          ? AppTheme.greenSuccess
                                          : AppTheme.navyPrimary,
                                    ),
                                    onPressed: () =>
                                        _enrolarRostroExistente(emp),
                                  ),
                                  IconButton(
                                    tooltip: 'Vincular Huella Dactilar',
                                    icon: Icon(
                                      Icons.fingerprint_rounded,
                                      color: emp.huellaVinculada
                                          ? AppTheme.greenSuccess
                                          : AppTheme.navyPrimary,
                                    ),
                                    onPressed: () =>
                                        _vincularHuellaExistente(emp),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // TAB 2: UPDATE Geocerca y Horarios
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Geocerca y Horarios de Obra',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Configuración activa para ${obra.nombre} (${obra.id}).',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Radio de Geocerca',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.navyPrimary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${_radioMetros.round()} metros',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _radioMetros,
                                min: 30,
                                max: 250,
                                divisions: 22,
                                activeColor: AppTheme.orangeAction,
                                label: '${_radioMetros.round()} m',
                                onChanged: (val) =>
                                    setState(() => _radioMetros = val),
                              ),
                              const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '30 m',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    '250 m',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _latCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Latitud',
                                prefixIcon: Icon(Icons.explore_outlined),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _lngCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Longitud',
                                prefixIcon: Icon(Icons.explore_outlined),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _usarUbicacionActual,
                        icon: const Icon(Icons.my_location_rounded),
                        label: const Text('Usar Coordenadas GPS Actuales'),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _TimeSelectorCard(
                              label: 'Hora Entrada',
                              timeText: _horaEntrada,
                              icon: Icons.wb_sunny_outlined,
                              onTap: () => _pickHora(isEntrada: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _TimeSelectorCard(
                              label: 'Hora Salida',
                              timeText: _horaSalida,
                              icon: Icons.nights_stay_outlined,
                              onTap: () => _pickHora(isEntrada: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.orangeAction,
                          minimumSize: const Size(double.infinity, 58),
                        ),
                        onPressed:
                            _isSavingObra ? null : _guardarParametrosObra,
                        icon: _isSavingObra
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_as_rounded),
                        label: const Text('ACTUALIZAR PARÁMETROS DE OBRA'),
                      ),
                    ],
                  ),
                ),

                // TAB 3: READ ONLY Asistencias (Anti-Fraude Inmutable)
                Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: AppTheme.navyPrimary.withValues(alpha: 0.08),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 18,
                            color: AppTheme.navyPrimary,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'REGISTRO INMUTABLE (SOLO LECTURA) — Política anti-fraude: el capataz no puede editar ni eliminar checadas.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navyPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: asistencias.isEmpty
                          ? const Center(
                              child: Text(
                                'Aún no hay asistencias registradas en esta obra.',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(14),
                              itemCount: asistencias.length,
                              itemBuilder: (context, index) {
                                final item = asistencias[index];
                                final fmt = DateFormat('dd/MM/yyyy HH:mm');
                                final accent = item.esEntrada
                                    ? AppTheme.greenSuccess
                                    : AppTheme.orangeAction;

                                return Card(
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: accent,
                                      child: Icon(
                                        item.esEntrada
                                            ? Icons.login_rounded
                                            : Icons.logout_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    title: Text(
                                      item.empleadoNombre,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${item.tipo} • ${fmt.format(item.timestamp)}\n'
                                      'Dist: ${item.distanciaMetros.toStringAsFixed(1)}m • Facial: ${item.confianzaFacial.toStringAsFixed(1)}% • ${item.estadoSync}',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                    isThreeLine: true,
                                    // Strictly NO edit/delete trailing buttons!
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

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _KpiTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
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
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: AppTheme.navyPrimary),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                timeText,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.navyPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
