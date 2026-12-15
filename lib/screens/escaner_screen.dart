import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../services/face_detection_service.dart';
import '../theme/app_theme.dart';
import '../widgets/geofence_banner.dart';

enum _ScanVerdict {
  scanning,
  verified,
  rejectedSpoof,
  rejectedIdentity,
}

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
  int _consecutiveMismatches = 0;

  // Final locked verdict (stays fixed on screen until user taps "Reintentar")
  _ScanVerdict _verdict = _ScanVerdict.scanning;
  String? _lockedVerdictDetail;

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
          _verdict == _ScanVerdict.verified ||
          _isPreparingProfile) {
        return;
      }
      if (_referenceTemplates.isEmpty) return;

      if (_attemptSeconds < _fallbackUnlockSeconds) {
        setState(() => _attemptSeconds++);
      }
    });
  }

  void _retryVerification() {
    _faceService.resetLivenessChallenge();
    setState(() {
      _verdict = _ScanVerdict.scanning;
      _lockedVerdictDetail = null;
      _consecutiveMatches = 0;
      _consecutiveMismatches = 0;
      _isSimulatedFaceValid = false;
      _isFingerprintVerified = false;
      _analysis = FaceAnalysisResult.empty;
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
    // When a final verdict is locked (verified / spoof / identity mismatch),
    // do NOT overwrite screen state until the user explicitly taps "Reintentar"!
    if (_isProcessingFrame ||
        _verdict != _ScanVerdict.scanning ||
        _isPreparingProfile ||
        _activeCamera == null) {
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastProcessed).inMilliseconds < 150) return;

    _isProcessingFrame = true;
    _lastProcessed = now;

    try {
      final result = await _faceService.processCameraImage(
        image: image,
        camera: _activeCamera!,
        referenceTemplates: _referenceTemplates,
      );
      if (!mounted || _verdict != _ScanVerdict.scanning) return;

      setState(() {
        _analysis = result;

        // 1. Spoof / flat photo detected -> LOCK final rejection on screen
        if (result.phase == LivenessPhase.spoofRejected ||
            result.suspectedStaticSpoof) {
          _verdict = _ScanVerdict.rejectedSpoof;
          _lockedVerdictDetail = result.spoofReason ??
              'No se detectó relieve 3D real al mover el rostro en círculos (posible fotografía o pantalla).';
          return;
        }

        // 2. 3D Circle completed -> evaluate 1:1 facial match
        if (result.phase == LivenessPhase.liveConfirmed) {
          if (result.isFullyVerified) {
            _consecutiveMatches++;
            _consecutiveMismatches = 0;
            final required = _referenceTemplates.isEmpty ? 1 : 2;
            if (_consecutiveMatches >= required) {
              _verdict = _ScanVerdict.verified;
              _lockedVerdictDetail = result.statusMessage;
            }
          } else if (result.hasReferenceProfile &&
              result.verificationProgress >= 0.99 &&
              !result.identityMatched) {
            _consecutiveMismatches++;
            _consecutiveMatches = 0;
            if (_consecutiveMismatches >= 3) {
              _verdict = _ScanVerdict.rejectedIdentity;
              _lockedVerdictDetail =
                  'Las facciones detectadas (${result.matchPercent.toStringAsFixed(1)}%) no corresponden al perfil seleccionado.';
            }
          }
        }
      });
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
        _verdict = _ScanVerdict.verified;
        _lockedVerdictDetail = 'Huella digital verificada en hardware del dispositivo';
        _analysis = const FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 100.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          circleProgress: CircleProgressState(
            topDone: true,
            rightDone: true,
            bottomDone: true,
            leftDone: true,
          ),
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
      _verdict = _ScanVerdict.verified;
      _lockedVerdictDetail = 'Validación facial simulada aprobada (Modo Emulador)';
      _analysis = const FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: 97.4,
        livenessPassed: true,
        passiveAntiSpoofPassed: true,
        circleProgress: CircleProgressState(
          topDone: true,
          rightDone: true,
          bottomDone: true,
          leftDone: true,
        ),
        phase: LivenessPhase.liveConfirmed,
        verificationProgress: 1.0,
        hasReferenceProfile: true,
        identityMatched: true,
        matchPercent: 97.4,
        statusMessage: 'Validación facial simulada aprobada (Modo Emulador)',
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
                  : 'FACIAL_3D_CIRCULAR';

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
            ? 'Verificación facial no concluyente tras 60s de intento. Requiere revisión del Admin.'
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
    final bool isVerified = _verdict == _ScanVerdict.verified;
    final bool isRejected = _verdict == _ScanVerdict.rejectedSpoof ||
        _verdict == _ScanVerdict.rejectedIdentity;
    final bool geofenceValid = provider.isWithinGeofence;
    final bool canRegister = isVerified && geofenceValid && !_isSubmitting;

    // Continuous Ring Light stays ON from 0% until verification finishes (verdict locked)!
    final bool continuousRingLightOn =
        _verdict == _ScanVerdict.scanning && !_isInitializingCamera;

    final int remainingFallback =
        (_fallbackUnlockSeconds - _attemptSeconds).clamp(0, _fallbackUnlockSeconds);
    final bool fallbackUnlocked =
        hasProfile && !isVerified && remainingFallback == 0;

    final Color ovalColor = !geofenceValid || isRejected
        ? AppTheme.redDanger
        : isVerified
            ? AppTheme.greenSuccess
            : AppTheme.navyPrimary;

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
              '${empleado.puesto} • ${hasProfile ? 'Face ID 3D (${_referenceTemplates.length}x)' : 'Validación 3D'}',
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

          // Camera Preview + Continuous Ring-Light Halo + 4-Arc Face ID Ring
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
                            'Cargando cámara y escáner 3D...',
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
                              isVerified
                                  ? Icons.verified_rounded
                                  : Icons.videocam_off_rounded,
                              size: 64,
                              color: isVerified
                                  ? AppTheme.greenSuccess
                                  : Colors.white70,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isVerified
                                  ? (_lockedVerdictDetail ?? 'Verificado')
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

                  // Continuous Ring Light + 4-Quadrant Face-ID Progress Arcs + 3D Mesh Dots
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _FaceIdCircularOverlayPainter(
                        borderColor: ovalColor,
                        circleProgress: _analysis.circleProgress,
                        meshPoints: _verdict == _ScanVerdict.scanning
                            ? _analysis.normalizedMeshPoints
                            : const [],
                        ringLightActive: continuousRingLightOn,
                        isVerified: isVerified,
                        isRejected: isRejected,
                      ),
                    ),
                  ),

                  // Top Floating Face-ID Instruction & Status Chip
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isRejected
                            ? AppTheme.redDanger.withValues(alpha: 0.94)
                            : isVerified
                                ? AppTheme.greenSuccess.withValues(alpha: 0.94)
                                : AppTheme.navyPrimary.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          if (empleado.fotoBase64 != null &&
                              empleado.fotoBase64!.isNotEmpty &&
                              !isRejected)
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
                                isRejected
                                    ? Icons.gpp_bad_rounded
                                    : isVerified
                                        ? Icons.verified_user_rounded
                                        : Icons.threesixty_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRejected
                                      ? (_verdict == _ScanVerdict.rejectedSpoof
                                          ? 'IMAGEN / FOTO DETECTADA'
                                          : 'ROSTRO NO COINCIDE')
                                      : isVerified
                                          ? 'VERIFICACIÓN COMPLETADA'
                                          : 'Mueve el rostro en círculos',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isRejected || isVerified
                                      ? (_lockedVerdictDetail ??
                                          _analysis.statusMessage)
                                      : '${_analysis.circleProgress.completedCount}/4 ángulos completados • Luz de apoyo activa',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11.5,
                                  ),
                                ),
                                if (_verdict == _ScanVerdict.scanning &&
                                    hasProfile &&
                                    remainingFallback > 0) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    'Contingencia Admin disponible en 00:${remainingFallback.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10.5,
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

                  // Bottom Floating Controls inside Camera Area:
                  // - If final verdict is REJECTED or VERIFIED -> show prominent "Reintentar" button
                  // - Plus Fingerprint & Emulator options
                  Positioned(
                    bottom: 12,
                    left: 14,
                    right: 14,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (isRejected || isVerified)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: isRejected
                                  ? AppTheme.orangeAction
                                  : AppTheme.navyPrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                            ),
                            onPressed: _isSubmitting ? null : _retryVerification,
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                            label: const Text(
                              'Reintentar Verificación',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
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
                            icon:
                                const Icon(Icons.fingerprint_rounded, size: 19),
                            label: Text(
                              _isFingerprintVerified
                                  ? 'Huella Verificada'
                                  : 'Huella Digital',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        if (!isVerified)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor:
                                  AppTheme.navyPrimary.withValues(alpha: 0.82),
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
                              'Simular (Emulador)',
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

          // Bottom Action Area (Fixed Verdict Alert + 60s Contingency + Entry/Exit Buttons)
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
                  else if (isRejected)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.redSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.redDanger, width: 1.8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.gpp_bad_rounded,
                            color: AppTheme.redDanger,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _verdict == _ScanVerdict.rejectedSpoof
                                      ? 'VERIFICACIÓN RECHAZADA — POSIBLE FOTOGRAFÍA'
                                      : 'VERIFICACIÓN RECHAZADA — IDENTIDAD NO COINCIDE',
                                  style: const TextStyle(
                                    color: AppTheme.redDanger,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_lockedVerdictDetail ?? ''} Toca "Reintentar Verificación" para probar de nuevo.',
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (geofenceValid && fallbackUnlocked)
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
                            'Se tomará foto evidencia y el registro quedará en PENDIENTE DE AUDITORÍA para el Administrador.',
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
                                    minimumSize: const Size(0, 44),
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
                                    minimumSize: const Size(0, 44),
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

class _FaceIdCircularOverlayPainter extends CustomPainter {
  final Color borderColor;
  final CircleProgressState circleProgress;
  final List<Offset> meshPoints;
  final bool ringLightActive;
  final bool isVerified;
  final bool isRejected;

  _FaceIdCircularOverlayPainter({
    required this.borderColor,
    required this.circleProgress,
    required this.meshPoints,
    required this.ringLightActive,
    required this.isVerified,
    required this.isRejected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = (size.width * 0.68).clamp(200.0, 290.0);
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.47),
      width: diameter,
      height: (diameter * 1.18).clamp(230.0, size.height * 0.64),
    );

    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()..addOval(ovalRect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    // Continuous Soft White Ring-Light Halo stays bright from 0% until verification finishes!
    final backdropPaint = Paint()
      ..color = ringLightActive
          ? const Color(0xF0FFFFFF)
          : Colors.black.withValues(alpha: 0.56)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, backdropPaint);

    // Subtle 468-pt 3D Face Mesh HUD dots inside the oval
    if (meshPoints.isNotEmpty) {
      final dotPaint = Paint()
        ..color = const Color(0xFF06B6D4).withValues(alpha: 0.65)
        ..style = PaintingStyle.fill;
      for (final pt in meshPoints) {
        final pos = Offset(pt.dx * size.width, pt.dy * size.height);
        if (ovalRect.inflate(18).contains(pos)) {
          canvas.drawCircle(pos, 1.8, dotPaint);
        }
      }
    }

    // Base oval guide border
    final baseBorderPaint = Paint()
      ..color = isRejected
          ? AppTheme.redDanger
          : isVerified
              ? AppTheme.greenSuccess
              : const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0;
    canvas.drawOval(ovalRect, baseBorderPaint);

    // Face-ID Style 4-Quadrant Progress Arcs (Top, Right, Bottom, Left)
    if (!isRejected) {
      final arcRect = ovalRect.inflate(9.0);
      final donePaint = Paint()
        ..color = AppTheme.greenSuccess
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round;
      final pendingPaint = Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;

      const double sweep = math.pi / 2 - 0.24;
      // Top arc (-3pi/4 .. -pi/4)
      canvas.drawArc(
        arcRect,
        -3 * math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.topDone) ? donePaint : pendingPaint,
      );
      // Right arc (-pi/4 .. +pi/4)
      canvas.drawArc(
        arcRect,
        -math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.rightDone) ? donePaint : pendingPaint,
      );
      // Bottom arc (+pi/4 .. +3pi/4)
      canvas.drawArc(
        arcRect,
        math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.bottomDone) ? donePaint : pendingPaint,
      );
      // Left arc (+3pi/4 .. +5pi/4)
      canvas.drawArc(
        arcRect,
        3 * math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.leftDone) ? donePaint : pendingPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FaceIdCircularOverlayPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.ringLightActive != ringLightActive ||
        oldDelegate.isVerified != isVerified ||
        oldDelegate.isRejected != isRejected ||
        oldDelegate.circleProgress.completedCount !=
            circleProgress.completedCount ||
        oldDelegate.meshPoints != meshPoints;
  }
}
