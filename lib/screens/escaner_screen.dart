import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../services/face_detection_service.dart';
import '../theme/app_theme.dart';
import '../widgets/geofence_banner.dart';

class EscanerScreen extends StatefulWidget {
  final String empleadoId;

  const EscanerScreen({
    super.key,
    required this.empleadoId,
  });

  @override
  State<EscanerScreen> createState() => _EscanerScreenState();
}

class _EscanerScreenState extends State<EscanerScreen> {
  static const int _fallbackUnlockSeconds = 60;

  final FaceDetectionService _faceService = FaceDetectionService();

  CameraController? _cameraController;
  CameraDescription? _activeCamera;
  bool _isInitializingCamera = true;
  String? _cameraError;

  List<List<double>> _referenceTemplates = [];
  bool _isPreparingProfile = true;
  int _consecutiveMatches = 0;

  // 60-second timer before allowing audited fallback check-in
  Timer? _fallbackTimer;
  int _attemptSeconds = 0;

  bool _isProcessingFrame = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  FaceAnalysisResult _analysis = FaceAnalysisResult.empty;
  bool _isSimulatedFaceValid = false;
  bool _isFingerprintVerified = false;
  bool _fingerprintAvailableOnDevice = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _prepareReferenceProfile();
    _initFrontCamera();
    _startFallbackTimer();
  }

  void _startFallbackTimer() {
    _fallbackTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_isSubmitting ||
          _isSimulatedFaceValid ||
          _isFingerprintVerified ||
          _isPreparingProfile) {
        return;
      }
      final hasProfile = _referenceTemplates.isNotEmpty;
      final alreadyVerified =
          _analysis.isFullyVerified && (!hasProfile || _consecutiveMatches >= 2);
      if (!hasProfile || alreadyVerified) return;

      if (_attemptSeconds < _fallbackUnlockSeconds) {
        setState(() => _attemptSeconds++);
      }
    });
  }

  Future<void> _prepareReferenceProfile() async {
    final provider = context.read<AppProvider>();
    final empleado = provider.getEmpleadoById(widget.empleadoId);
    if (empleado == null) {
      if (mounted) setState(() => _isPreparingProfile = false);
      return;
    }

    final v2Templates = empleado.validV2Templates;
    final fpLinked = await provider.fingerprintService
        .isFingerprintLinkedOnThisDevice(empleado);
    final fpHardware =
        await provider.fingerprintService.isBiometricAvailable();
    if (mounted) {
      _fingerprintAvailableOnDevice = fpLinked && fpHardware;
    }

    if (v2Templates.isNotEmpty) {
      if (mounted) {
        setState(() {
          _referenceTemplates = v2Templates;
          _isPreparingProfile = false;
        });
      }
      return;
    }

    // Automatic upgrade from legacy v1 profile / fotoBase64 -> structural v2 mapping
    if (empleado.fotoBase64 != null && empleado.fotoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(empleado.fotoBase64!);
        final extracted = await _faceService.extractProfileFromBytes(bytes);
        if (extracted.success && extracted.descriptor != null) {
          _referenceTemplates = [extracted.descriptor!];
          await provider.actualizarEmpleado(
            empleado.copyWith(
              faceDescriptor: extracted.descriptor,
              faceTemplates: [extracted.descriptor!],
            ),
          );
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() => _isPreparingProfile = false);
    }
  }

  Future<void> _initFrontCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializingCamera = false;
          _cameraError =
              'No se detectó cámara en el dispositivo. Usa la simulación facial para pruebas.';
        });
        return;
      }

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _activeCamera = frontCamera;

      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;
      setState(() {
        _isInitializingCamera = false;
        _cameraError = null;
      });

      await controller.startImageStream(_onCameraImage);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _cameraError =
            'Cámara no disponible (${e.runtimeType}). Puedes usar el botón de simulación facial.';
      });
    }
  }

  Future<void> _onCameraImage(CameraImage image) async {
    if (_isProcessingFrame ||
        _isSimulatedFaceValid ||
        _isFingerprintVerified ||
        _isPreparingProfile ||
        _activeCamera == null) {
      return;
    }

    final now = DateTime.now();
    // 160ms (~6 fps) captures natural involuntary blinks & micro-expressions reliably
    if (now.difference(_lastProcessed).inMilliseconds < 160) return;

    _isProcessingFrame = true;
    _lastProcessed = now;

    try {
      final result = await _faceService.processCameraImage(
        image: image,
        camera: _activeCamera!,
        referenceTemplates: _referenceTemplates,
      );
      if (mounted && !_isSimulatedFaceValid && !_isFingerprintVerified) {
        setState(() {
          _analysis = result;
          if (result.isFullyVerified) {
            _consecutiveMatches = (_consecutiveMatches + 1).clamp(0, 5);
          } else {
            _consecutiveMatches = 0;
          }
        });
      }
    } finally {
      _isProcessingFrame = false;
    }
  }

  Future<void> _verificarConHuella(EmpleadoModel empleado) async {
    final provider = context.read<AppProvider>();
    final res = await provider.fingerprintService.verifyForEmployee(empleado);
    if (!mounted) return;

    if (res.success) {
      setState(() {
        _isFingerprintVerified = true;
        _consecutiveMatches = 3;
        _analysis = const FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 100.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          phase: LivenessPhase.liveConfirmed,
          verificationProgress: 1.0,
          hasReferenceProfile: true,
          identityMatched: true,
          matchPercent: 100.0,
          statusMessage: 'Huella digital verificada en hardware del dispositivo',
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.greenSuccess,
          content: Text(res.message),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.orangeAction,
          content: Text(res.message),
        ),
      );
    }
  }

  void _activateSimulatedValidation() {
    setState(() {
      _isSimulatedFaceValid = true;
      _consecutiveMatches = 3;
      _analysis = const FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: 97.4,
        livenessPassed: true,
        passiveAntiSpoofPassed: true,
        phase: LivenessPhase.liveConfirmed,
        verificationProgress: 1.0,
        hasReferenceProfile: true,
        identityMatched: true,
        matchPercent: 97.4,
        statusMessage: 'Validación facial simulada aprobada (Modo Emulador)',
        leftEyeOpenProb: 0.96,
        rightEyeOpenProb: 0.95,
        smilingProb: 0.62,
      );
    });
  }

  Future<String?> _captureEvidenceSnapshot() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return null;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final file = await controller.takePicture();
      return await _faceService.createCompactEvidenceFromFile(file.path);
    } catch (_) {
      return null;
    }
  }

  Future<void> _stopCameraSafely() async {
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  Future<void> _registrar(
    EmpleadoModel empleado,
    String tipo, {
    bool conAuditoriaExcepcional = false,
  }) async {
    if (_isSubmitting) return;
    final provider = context.read<AppProvider>();

    if (!provider.isWithinGeofence) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text(
            'Registro bloqueado: te encuentras fuera del radio permitido de la obra.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      String? evidenceBase64;
      if (conAuditoriaExcepcional) {
        evidenceBase64 = await _captureEvidenceSnapshot();
      }
      await _stopCameraSafely();

      final metodo = conAuditoriaExcepcional
          ? 'CONTINGENCIA_60S'
          : _isFingerprintVerified
              ? 'HUELLA_DIGITAL'
              : _isSimulatedFaceValid
                  ? 'SIMULACION'
                  : 'FACIAL_1A1';

      final saved = await provider.registrarAsistencia(
        empleado: empleado,
        tipo: tipo,
        confianzaFacial: conAuditoriaExcepcional
            ? _analysis.matchPercent
            : _isFingerprintVerified
                ? 100.0
                : (_analysis.confidencePercent > 0
                    ? _analysis.confidencePercent
                    : 96.5),
        requiereAuditoria: conAuditoriaExcepcional,
        motivoExcepcion: conAuditoriaExcepcional
            ? 'Validación facial no concluyente tras 60s de intento (cambio de luz/lentes/barba). Requiere revisión del Admin.'
            : null,
        fotoEvidenciaBase64: evidenceBase64,
        metodoVerificacion: metodo,
      );
      if (!mounted) return;
      context.go('/kiosco/comprobante', extra: saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text('Error al guardar registro: $e'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _stopCameraSafely();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final empleado = provider.getEmpleadoById(widget.empleadoId);

    if (empleado == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Escáner Biométrico')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_off_rounded,
                  size: 56,
                  color: AppTheme.redDanger,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Trabajador no encontrado.',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.go('/kiosco'),
                  child: const Text('Volver al Directorio'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bool hasProfile = _referenceTemplates.isNotEmpty;
    final bool spoofSuspected = !_isSimulatedFaceValid &&
        !_isFingerprintVerified &&
        _analysis.suspectedStaticSpoof;
    // Only flag identity mismatch AFTER Phase 1 life confirmation (strict sequential gate)
    final bool identityRejected = hasProfile &&
        !_isSimulatedFaceValid &&
        !_isFingerprintVerified &&
        _analysis.phase == LivenessPhase.liveConfirmed &&
        _analysis.faceDetected &&
        !_analysis.identityMatched;

    final bool faceValid = _isSimulatedFaceValid ||
        _isFingerprintVerified ||
        (_analysis.isFullyVerified &&
            (!hasProfile || _consecutiveMatches >= 2));

    final bool geofenceValid = provider.isWithinGeofence;
    final bool canRegister = faceValid && geofenceValid && !_isSubmitting;

    final int remainingFallback =
        (_fallbackUnlockSeconds - _attemptSeconds).clamp(0, _fallbackUnlockSeconds);
    final bool fallbackUnlocked =
        hasProfile && !faceValid && remainingFallback == 0;

    final Color ovalColor = !geofenceValid || identityRejected || spoofSuspected
        ? AppTheme.redDanger
        : faceValid
            ? AppTheme.greenSuccess
            : _analysis.faceDetected
                ? AppTheme.orangeAction
                : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              empleado.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            Text(
              '${empleado.puesto} • ${hasProfile ? 'Mapeo Estructural (${_referenceTemplates.length}x)' : 'Solo prueba de vida'}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          GeofenceBanner(
            obra: provider.activeObra,
            distanceMeters: provider.distanceToActiveObraMeters,
            isWithinGeofence: geofenceValid,
            isSimulated: provider.simulateGpsInObra,
            isRefreshing: provider.isRefreshingLocation,
            locationError: provider.location.error,
            onRefresh: provider.refreshLocation,
          ),

          // Camera Preview + Oval Face Guide Overlay
          Expanded(
            child: Container(
              width: double.infinity,
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_isInitializingCamera || _isPreparingProfile)
                    const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 12),
                          Text(
                            'Cargando cámara y mapeo de facciones...',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_cameraController != null &&
                      _cameraController!.value.isInitialized)
                    ClipRect(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _cameraController!.value.previewSize?.height ??
                              480,
                          height:
                              _cameraController!.value.previewSize?.width ??
                                  640,
                          child: CameraPreview(_cameraController!),
                        ),
                      ),
                    )
                  else
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isSimulatedFaceValid
                                  ? Icons.verified_rounded
                                  : Icons.videocam_off_rounded,
                              size: 64,
                              color: _isSimulatedFaceValid
                                  ? AppTheme.greenSuccess
                                  : Colors.white70,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _isSimulatedFaceValid
                                  ? 'Biometría Simulada Activa (97.4%)'
                                  : (_cameraError ?? 'Cámara no disponible'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Oval Frame Guide + 3D Mesh Dots + Photometric Screen-Flash Halo
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _FaceOvalOverlayPainter(
                        borderColor: ovalColor,
                        meshPoints: _analysis.normalizedMeshPoints,
                        flashActive: _analysis.requestScreenFlash &&
                            !_isSimulatedFaceValid &&
                            !_isFingerprintVerified,
                      ),
                    ),
                  ),

                  // Top Floating Biometric Status Chip
                  Positioned(
                    top: 12,
                    left: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ovalColor, width: 1.8),
                      ),
                      child: Row(
                        children: [
                          if (empleado.fotoBase64 != null &&
                              empleado.fotoBase64!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: CircleAvatar(
                                radius: 19,
                                backgroundImage: MemoryImage(
                                  base64Decode(empleado.fotoBase64!),
                                ),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Icon(
                                identityRejected
                                    ? Icons.gpp_bad_rounded
                                    : faceValid
                                        ? Icons.verified_user_rounded
                                        : _analysis.faceDetected
                                            ? Icons.face_rounded
                                            : Icons.center_focus_weak_rounded,
                                color: ovalColor,
                                size: 24,
                              ),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _analysis.statusMessage,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isFingerprintVerified
                                      ? 'Huella digital verificada (100%)'
                                      : _analysis.phase !=
                                                  LivenessPhase.liveConfirmed &&
                                              !_isSimulatedFaceValid
                                          ? 'Verificación en curso... (${(_analysis.verificationProgress * 100).round()}%)'
                                          : hasProfile
                                              ? 'Mapeo estructural: ${_analysis.matchPercent.toStringAsFixed(1)}%'
                                              : 'Presencia en vivo verificada',
                                  style: TextStyle(
                                    color: ovalColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                                if (!faceValid &&
                                    _analysis.faceDetected &&
                                    !spoofSuspected) ...[
                                  const SizedBox(height: 5),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: _analysis.verificationProgress,
                                      minHeight: 4,
                                      backgroundColor: Colors.white24,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        ovalColor,
                                      ),
                                    ),
                                  ),
                                ],
                                if (hasProfile &&
                                    !faceValid &&
                                    remainingFallback > 0) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    'Contingencia con auditoría Admin disponible en 00:${remainingFallback.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Dual Biometric Actions (Fingerprint + Emulator Fallback)
                  Positioned(
                    bottom: 12,
                    left: 14,
                    right: 14,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_fingerprintAvailableOnDevice ||
                            empleado.huellaVinculada)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _isFingerprintVerified
                                  ? AppTheme.greenSuccess
                                  : AppTheme.navyPrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                            ),
                            onPressed: _isSubmitting || _isFingerprintVerified
                                ? null
                                : () => _verificarConHuella(empleado),
                            icon: const Icon(Icons.fingerprint_rounded, size: 19),
                            label: Text(
                              _isFingerprintVerified
                                  ? 'Huella Verificada'
                                  : 'Verificar con Huella Digital',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.72),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                          ),
                          onPressed: _activateSimulatedValidation,
                          icon: const Icon(Icons.bolt_rounded, size: 17),
                          label: const Text(
                            'Simular Facial (Emulador)',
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

          // Bottom Action Area (Security Alerts + Entry/Exit OR 60s Audited Fallback)
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!geofenceValid)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.redSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.redDanger, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.security_rounded,
                            color: AppTheme.redDanger,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'ALERTA DE SEGURIDAD: Estás fuera del perímetro de ${provider.activeObra.nombre}. El registro está bloqueado.',
                              style: const TextStyle(
                                color: AppTheme.redDanger,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (fallbackUnlocked)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.orangeSoft,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: AppTheme.orangeAction, width: 1.6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.pending_actions_rounded,
                                color: AppTheme.orangeAction,
                                size: 22,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'REGISTRO EXCEPCIONAL DESBLOQUEADO (60s)',
                                  style: TextStyle(
                                    color: AppTheme.orangeAction,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Se tomará foto evidencia y el registro quedará en PENDIENTE DE AUDITORÍA para aprobación del Administrador.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.navyPrimary,
                                    minimumSize: const Size(0, 46),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _registrar(
                                            empleado,
                                            'ENTRADA',
                                            conAuditoriaExcepcional: true,
                                          ),
                                  icon: const Icon(Icons.login_rounded, size: 17),
                                  label: const Text(
                                    'ENTRADA\n(AUDITORÍA)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.orangeAction,
                                    minimumSize: const Size(0, 46),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _registrar(
                                            empleado,
                                            'SALIDA',
                                            conAuditoriaExcepcional: true,
                                          ),
                                  icon:
                                      const Icon(Icons.logout_rounded, size: 17),
                                  label: const Text(
                                    'SALIDA\n(AUDITORÍA)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else if (spoofSuspected)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.redSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.redDanger, width: 1.5),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.gpp_bad_rounded,
                            color: AppTheme.redDanger,
                            size: 24,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'PRESENCIA EN VIVO NO DETECTADA: No se permiten fotografías ni pantallas. Coloca tu rostro real frente a la cámara.',
                              style: TextStyle(
                                color: AppTheme.redDanger,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (identityRejected)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.redSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.redDanger, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.no_accounts_rounded,
                            color: AppTheme.redDanger,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'FACCIONES NO COINCIDEN con ${empleado.nombre}. Si es un problema de luz, espera 00:${remainingFallback.toString().padLeft(2, '0')} para registro con auditoría Admin.',
                              style: const TextStyle(
                                color: AppTheme.redDanger,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.greenSuccess,
                            disabledBackgroundColor:
                                AppTheme.greenSuccess.withValues(alpha: 0.35),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white70,
                            minimumSize: const Size(double.infinity, 58),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: canRegister
                              ? () => _registrar(empleado, 'ENTRADA')
                              : null,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 22),
                          label: const Text(
                            'REGISTRAR\nENTRADA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.orangeAction,
                            disabledBackgroundColor:
                                AppTheme.orangeAction.withValues(alpha: 0.35),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white70,
                            minimumSize: const Size(double.infinity, 58),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: canRegister
                              ? () => _registrar(empleado, 'SALIDA')
                              : null,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.logout_rounded, size: 22),
                          label: const Text(
                            'REGISTRAR\nSALIDA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaceOvalOverlayPainter extends CustomPainter {
  final Color borderColor;
  final List<Offset> meshPoints;
  final bool flashActive;

  _FaceOvalOverlayPainter({
    required this.borderColor,
    required this.meshPoints,
    required this.flashActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ovalWidth = size.width * 0.64;
    final ovalHeight = size.height * 0.54;
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.46),
      width: ovalWidth.clamp(180.0, 290.0),
      height: ovalHeight.clamp(220.0, 360.0),
    );

    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()..addOval(ovalRect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    // During photometric pulse, emit bright high-luminance white-cyan halo around oval
    // to measure physical 3D facial relief (nose/cheeks vs recessed sockets & distant bg)
    final dimPaint = Paint()
      ..color = flashActive
          ? const Color(0xF5ECFEFF)
          : Colors.black.withValues(alpha: 0.48)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, dimPaint);

    // Subtle 468-pt 3D biometric mesh HUD dots mapped onto detected face
    if (meshPoints.isNotEmpty) {
      final dotPaint = Paint()
        ..color = (flashActive ? const Color(0xFF06B6D4) : borderColor)
            .withValues(alpha: 0.65)
        ..style = PaintingStyle.fill;
      for (final pt in meshPoints) {
        final pos = Offset(pt.dx * size.width, pt.dy * size.height);
        if (ovalRect.inflate(24).contains(pos)) {
          canvas.drawCircle(pos, 1.8, dotPaint);
        }
      }
    }

    final borderPaint = Paint()
      ..color = flashActive ? const Color(0xFF06B6D4) : borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = flashActive ? 5.0 : 4.0;
    canvas.drawOval(ovalRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _FaceOvalOverlayPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.flashActive != flashActive ||
        oldDelegate.meshPoints != meshPoints;
  }
}
