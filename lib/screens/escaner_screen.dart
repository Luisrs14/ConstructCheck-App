import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../services/face_detection_service.dart';
import '../services/io_file_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/legal_consent_gate.dart';

enum _ScanVerdict {
  scanning,
  verified,
  rejectedSpoof,
  rejectedIdentity,
  rejectedNoProfile,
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
  List<List<double>> _otherEmployeesTemplates = [];
  bool _isPreparingProfile = true;

  // Fading directional arrow indicator (fades out to preserve camera visibility)
  LookDirection? _activeArrowDirection;
  double _arrowOpacity = 0.0;
  Timer? _arrowFadeTimer;

  // Final locked verdict (stays fixed on screen until user taps "Reintentar")
  _ScanVerdict _verdict = _ScanVerdict.scanning;
  String? _lockedVerdictDetail;

  // 60-second timer before allowing audited fallback check-in
  Timer? _fallbackTimer;
  int _attemptSeconds = 0;

  bool _isProcessingFrame = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  FaceAnalysisResult _analysis = FaceAnalysisResult.empty;
  bool _isSubmitting = false;
  AppProvider? _liveProviderRef;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _liveProviderRef = context.read<AppProvider>();
      _liveProviderRef!.startLiveLocationTracking();
      _startGuardedFlow();
    });
  }

  Future<void> _startGuardedFlow() async {
    if (!mounted) return;
    final consented = await ensureMandatoryLegalConsent(
      context,
      empleadoId: widget.empleadoId,
    );
    if (!mounted) return;
    if (!consented) {
      context.go('/kiosco');
      return;
    }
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

      if (_attemptSeconds < _fallbackUnlockSeconds) {
        setState(() => _attemptSeconds++);
      }
    });
  }

  void _triggerFadingArrow(LookDirection dir) {
    _arrowFadeTimer?.cancel();
    _activeArrowDirection = dir;
    _arrowOpacity = 0.94;
    _arrowFadeTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted &&
          _verdict == _ScanVerdict.scanning &&
          _activeArrowDirection == dir) {
        setState(() => _arrowOpacity = 0.16);
      }
    });
  }

  void _clearFadingArrow() {
    _arrowFadeTimer?.cancel();
    _activeArrowDirection = null;
    _arrowOpacity = 0.0;
  }

  void _retryVerification() {
    _faceService.resetLivenessChallenge();
    _clearFadingArrow();
    setState(() {
      _verdict = _referenceTemplates.isEmpty
          ? _ScanVerdict.rejectedNoProfile
          : _ScanVerdict.scanning;
      _lockedVerdictDetail = _referenceTemplates.isEmpty
          ? 'Este perfil no tiene sus 5 fotos faciales registradas. Enrólalo en Supervisor o Admin.'
          : null;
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

    // Collect templates of OTHER registered employees for cross-profile anti-confusion check
    final others = <List<double>>[];
    for (final other in provider.empleados) {
      if (other.id != empleado.id) {
        others.addAll(other.validV2Templates);
      }
    }
    _otherEmployeesTemplates = others;

    final v2Templates = empleado.validV2Templates;
    if (v2Templates.isNotEmpty) {
      if (mounted) {
        setState(() {
          _referenceTemplates = v2Templates;
          _isPreparingProfile = false;
        });
      }
      return;
    }

    // Upgrade legacy fotoBase64 if available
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
      setState(() {
        _isPreparingProfile = false;
        if (_referenceTemplates.isEmpty) {
          _verdict = _ScanVerdict.rejectedNoProfile;
          _lockedVerdictDetail =
              'Este perfil no tiene sus 5 fotos faciales registradas. Enrólalo primero en Supervisor o Admin.';
        }
      });
    }
  }

  Future<void> _initFrontCamera() async {
    if (kIsWeb) {
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _cameraError =
            'Emulador Web: el escáner facial 3D nativo requiere un dispositivo Android físico.';
      });
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializingCamera = false;
          _cameraError = 'No se detectó cámara frontal en el dispositivo.';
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
        imageFormatGroup: isAndroidPlatform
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
        _cameraError = 'Cámara no disponible (${e.runtimeType}).';
      });
    }
  }

  Future<void> _onCameraImage(CameraImage image) async {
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
        otherEmployeesTemplates: _otherEmployeesTemplates,
      );
      if (!mounted || _verdict != _ScanVerdict.scanning) return;

      setState(() {
        _analysis = result;

        // 1. Spoof / flat photo / timeout detected -> LOCK final rejection on screen
        if (result.phase == LivenessPhase.spoofRejected ||
            result.suspectedStaticSpoof) {
          _clearFadingArrow();
          _verdict = _ScanVerdict.rejectedSpoof;
          _lockedVerdictDetail = result.spoofReason ??
              'Se detectó una imagen o fotografía sin relieve 3D real.';
          return;
        }

        // 2. Random 4-direction challenge -> 2s transition pause + fading arrow on each new direction
        if (result.phase == LivenessPhase.directionalChallenge) {
          if (result.isTransitioningStep || result.targetDirection == null) {
            _clearFadingArrow();
          } else if (result.targetDirection != _activeArrowDirection) {
            _triggerFadingArrow(result.targetDirection!);
          }
          return;
        }

        // 3. Hold-still frontal phase (collecting 5 clean frontal frames)
        if (result.phase == LivenessPhase.holdStillFrontal) {
          _clearFadingArrow();
          return;
        }

        // 4. Final averaged 5-frame 1:1 identity evaluation -> lock verdict immediately
        if (result.phase == LivenessPhase.liveConfirmed) {
          _clearFadingArrow();
          if (!result.hasReferenceProfile) {
            _verdict = _ScanVerdict.rejectedNoProfile;
            _lockedVerdictDetail = result.statusMessage;
          } else if (result.isFullyVerified) {
            unawaited(HapticFeedback.heavyImpact());
            _verdict = _ScanVerdict.verified;
            _lockedVerdictDetail = result.statusMessage;
          } else {
            unawaited(HapticFeedback.mediumImpact());
            _verdict = _ScanVerdict.rejectedIdentity;
            _lockedVerdictDetail = result.statusMessage;
          }
        }
      });
    } finally {
      _isProcessingFrame = false;
    }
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
    bool esTiempoExtra = false,
  }) async {
    if (_isSubmitting) return;
    final provider = context.read<AppProvider>();

    if (!provider.isWithinGeofence) {
      unawaited(HapticFeedback.vibrate());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text(
            'Registro bloqueado: te encuentras fuera del radio permitido de la obra. Activa tu GPS y acércate al perímetro.',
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

      final saved = await provider.registrarAsistencia(
        empleado: empleado,
        tipo: tipo,
        confianzaFacial: conAuditoriaExcepcional
            ? _analysis.matchPercent
            : (_analysis.confidencePercent > 0
                ? _analysis.confidencePercent
                : 90.0),
        requiereAuditoria: conAuditoriaExcepcional,
        motivoExcepcion: conAuditoriaExcepcional
            ? 'Autenticación facial no completada tras 60s. Requiere revisión del Admin.'
            : null,
        fotoEvidenciaBase64: evidenceBase64,
        metodoVerificacion: conAuditoriaExcepcional
            ? 'CONTINGENCIA_60S'
            : 'FACIAL_3D_DIRECCIONAL',
        esTiempoExtra: esTiempoExtra,
      );
      unawaited(HapticFeedback.heavyImpact());
      if (!mounted) return;
      context.go('/kiosco/comprobante', extra: saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.redDanger,
          content: Text(
            e is StateError ? e.message : 'Error al guardar registro: $e',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _liveProviderRef?.stopLiveLocationTracking();
    _fallbackTimer?.cancel();
    _arrowFadeTimer?.cancel();
    _stopCameraSafely();
    _faceService.dispose();
    super.dispose();
  }

  IconData _iconForDirection(LookDirection dir) {
    switch (dir) {
      case LookDirection.up:
        return Icons.arrow_upward_rounded;
      case LookDirection.down:
        return Icons.arrow_downward_rounded;
      case LookDirection.left:
        return Icons.arrow_back_rounded;
      case LookDirection.right:
        return Icons.arrow_forward_rounded;
    }
  }

  Alignment _alignmentForDirection(LookDirection dir) {
    switch (dir) {
      case LookDirection.up:
        return const Alignment(0.0, -0.32);
      case LookDirection.down:
        return const Alignment(0.0, 0.32);
      case LookDirection.left:
        return const Alignment(-0.34, 0.0);
      case LookDirection.right:
        return const Alignment(0.34, 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final empleado = provider.getEmpleadoById(widget.empleadoId);

    if (empleado == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verificación Facial')),
        body: Center(
          child: ElevatedButton(
            onPressed: () => context.go('/kiosco'),
            child: const Text('Volver al Directorio'),
          ),
        ),
      );
    }

    final bool isVerified = _verdict == _ScanVerdict.verified;
    final bool isRejected = _verdict == _ScanVerdict.rejectedSpoof ||
        _verdict == _ScanVerdict.rejectedIdentity ||
        _verdict == _ScanVerdict.rejectedNoProfile;
    final bool isScanning = _verdict == _ScanVerdict.scanning;
    final bool geofenceValid = provider.isWithinGeofence;
    final bool canRegister = isVerified && geofenceValid && !_isSubmitting;

    final bool continuousRingLightOn = isScanning && !_isInitializingCamera;
    final bool fallbackUnlocked =
        !isVerified && _attemptSeconds >= _fallbackUnlockSeconds;

    final bool isHoldStill =
        isScanning && _analysis.phase == LivenessPhase.holdStillFrontal;
    final bool isStepTransition = isScanning &&
        _analysis.phase == LivenessPhase.directionalChallenge &&
        _analysis.isTransitioningStep;
    final double holdFraction =
        ((_analysis.verificationProgress - 0.80) / 0.18).clamp(0.0, 1.0);

    // Single crystal-clear instruction text during scanning
    String primaryInstruction;
    if (isVerified) {
      primaryInstruction = 'Identidad verificada';
    } else if (_verdict == _ScanVerdict.rejectedSpoof) {
      primaryInstruction = 'Fotografía detectada';
    } else if (_verdict == _ScanVerdict.rejectedNoProfile) {
      primaryInstruction = 'Perfil sin rostro registrado';
    } else if (_verdict == _ScanVerdict.rejectedIdentity) {
      primaryInstruction = 'Rostro no coincide';
    } else if (isHoldStill) {
      primaryInstruction = 'Quédate quieto mirando de frente';
    } else if (isStepTransition) {
      primaryInstruction =
          '✓ Bien (${_analysis.currentStepNumber}/4) · Regresa al centro';
    } else if (_analysis.targetDirection != null) {
      primaryInstruction =
          '${_analysis.targetDirection!.instruction} (${_analysis.currentStepNumber}/4)';
    } else {
      primaryInstruction = 'Alinea tu rostro en el óvalo';
    }

    return Scaffold(
      // Clean AppBar showing ONLY the worker's name
      appBar: AppBar(
        title: Text(
          empleado.nombre,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
      ),
      body: Column(
        children: [
          // Show geofence alert ONLY if outside perimeter (keeps UI uncluttered!)
          if (!geofenceValid)
            Container(
              width: double.infinity,
              color: AppTheme.redDanger,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: const Row(
                children: [
                  Icon(Icons.gps_off_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Fuera de geocerca: registro bloqueado',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Focused Camera View with ONLY Instruction + Oval Ring Light
          Expanded(
            child: Container(
              width: double.infinity,
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_isInitializingCamera || _isPreparingProfile)
                    const Center(
                      child: CircularProgressIndicator(color: Colors.white),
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
                        child: Text(
                          _cameraError ?? 'Cámara no disponible',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                  // Continuous Ring Light + Face-ID 4-Quadrant Green Arcs + 3D Mesh Dots
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _FaceIdCircularOverlayPainter(
                        circleProgress: _analysis.circleProgress,
                        meshPoints:
                            isScanning ? _analysis.normalizedMeshPoints : const [],
                        ringLightActive: continuousRingLightOn,
                        isHoldStill: isHoldStill,
                        isVerified: isVerified,
                        isRejected: isRejected,
                      ),
                    ),
                  ),

                  // Fading directional arrow indicator (fades smoothly so camera stays clear)
                  if (isScanning && _activeArrowDirection != null)
                    IgnorePointer(
                      child: Align(
                        alignment:
                            _alignmentForDirection(_activeArrowDirection!),
                        child: AnimatedOpacity(
                          opacity: _arrowOpacity,
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOut,
                          child: Container(
                            width: 82,
                            height: 82,
                            decoration: BoxDecoration(
                              color: AppTheme.navyPrimary.withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.92),
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.30),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                            child: Icon(
                              _iconForDirection(_activeArrowDirection!),
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Soft return-to-center visual cue between directional steps
                  if (isStepTransition)
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppTheme.greenSuccess.withValues(alpha: 0.72),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.92),
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.24),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.center_focus_strong_rounded,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                      ),
                    ),

                  // SINGLE BOLD INSTRUCTION AT TOP (uncluttered, unmistakable!)
                  Positioned(
                    top: 20,
                    left: 18,
                    right: 18,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isRejected
                                ? AppTheme.redDanger
                                : (isVerified || isStepTransition)
                                    ? AppTheme.greenSuccess
                                    : isHoldStill
                                        ? const Color(0xFF0E7490)
                                        : AppTheme.navyPrimary,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                primaryInstruction,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              if (isHoldStill) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: holdFraction,
                                    minHeight: 5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.28),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (isRejected && _lockedVerdictDetail != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.redDanger,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              _lockedVerdictDetail!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // ONLY show "Reintentar" button when a final verdict is locked
                  if (isRejected || isVerified)
                    Positioned(
                      bottom: 18,
                      left: 24,
                      right: 24,
                      child: Center(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: isRejected
                                ? AppTheme.orangeAction
                                : AppTheme.navyPrimary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(210, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                          ),
                          onPressed: _isSubmitting ? null : _retryVerification,
                          icon: const Icon(Icons.refresh_rounded, size: 22),
                          label: const Text(
                            'Reintentar',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Bottom Action Area (Entry/Exit or Overtime buttons + 60s Audit Contingency when unlocked)
          Builder(
            builder: (context) {
              final bool isOvertimeMode =
                  provider.hasCompletedRegularShiftToday(empleado.id);
              final bool hasOpenOvertime =
                  provider.hasOpenOvertimeToday(empleado.id);

              return SafeArea(
                top: false,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg,
                    border: Border(
                      top: BorderSide(color: AppTheme.borderSubtle, width: 1),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isOvertimeMode)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0E7490).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF0E7490).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.more_time_rounded,
                                size: 17,
                                color: Color(0xFF0E7490),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  hasOpenOvertime
                                      ? 'Tiempo Extra en curso · Registra tu salida extra'
                                      : 'Jornada regular cerrada · Modo Tiempo Extra activo',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF0E7490),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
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
                            border: Border.all(
                              color: AppTheme.orangeAction,
                              width: 1.6,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'REGISTRO EXCEPCIONAL (PENDIENTE AUDITORÍA ADMIN)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.orangeAction,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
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
                                                esTiempoExtra: isOvertimeMode,
                                              ),
                                      icon: const Icon(
                                        Icons.login_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isOvertimeMode
                                            ? 'ENTRADA EXTRA\n(AUDITORÍA)'
                                            : 'ENTRADA\n(AUDITORÍA)',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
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
                                                esTiempoExtra: isOvertimeMode,
                                              ),
                                      icon: const Icon(
                                        Icons.logout_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isOvertimeMode
                                            ? 'SALIDA EXTRA\n(AUDITORÍA)'
                                            : 'SALIDA\n(AUDITORÍA)',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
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
                                backgroundColor: isOvertimeMode
                                    ? const Color(0xFF0E7490)
                                    : AppTheme.greenSuccess,
                                disabledBackgroundColor: (isOvertimeMode
                                        ? const Color(0xFF0E7490)
                                        : AppTheme.greenSuccess)
                                    .withValues(alpha: 0.35),
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white70,
                                minimumSize: const Size(double.infinity, 58),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              onPressed: canRegister
                                  ? () => _registrar(
                                        empleado,
                                        'ENTRADA',
                                        esTiempoExtra: isOvertimeMode,
                                      )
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
                                  : Icon(
                                      isOvertimeMode
                                          ? Icons.more_time_rounded
                                          : Icons.login_rounded,
                                      size: 22,
                                    ),
                              label: Text(
                                isOvertimeMode
                                    ? 'ENTRADA\nTIEMPO EXTRA'
                                    : 'REGISTRAR\nENTRADA',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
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
                                disabledBackgroundColor: AppTheme.orangeAction
                                    .withValues(alpha: 0.35),
                                foregroundColor: AppTheme.inkOnDark,
                                disabledForegroundColor: AppTheme.inkOnDark
                                    .withValues(alpha: 0.65),
                                minimumSize: const Size(double.infinity, 58),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              onPressed: canRegister
                                  ? () => _registrar(
                                        empleado,
                                        'SALIDA',
                                        esTiempoExtra: isOvertimeMode,
                                      )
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
                              label: Text(
                                isOvertimeMode
                                    ? 'SALIDA\nTIEMPO EXTRA'
                                    : 'REGISTRAR\nSALIDA',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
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
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FaceIdCircularOverlayPainter extends CustomPainter {
  final CircleProgressState circleProgress;
  final List<Offset> meshPoints;
  final bool ringLightActive;
  final bool isHoldStill;
  final bool isVerified;
  final bool isRejected;

  _FaceIdCircularOverlayPainter({
    required this.circleProgress,
    required this.meshPoints,
    required this.ringLightActive,
    required this.isHoldStill,
    required this.isVerified,
    required this.isRejected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = (size.width * 0.68).clamp(200.0, 290.0);
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.50),
      width: diameter,
      height: (diameter * 1.18).clamp(230.0, size.height * 0.62),
    );

    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()..addOval(ovalRect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    // Continuous Ring Light stays bright from 0% until verification completes
    final backdropPaint = Paint()
      ..color = ringLightActive
          ? const Color(0xF2FFFFFF)
          : Colors.black.withValues(alpha: 0.56)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, backdropPaint);

    if (meshPoints.isNotEmpty) {
      final dotPaint = Paint()
        ..color = const Color(0xFF06B6D4).withValues(alpha: 0.60)
        ..style = PaintingStyle.fill;
      for (final pt in meshPoints) {
        final pos = Offset(pt.dx * size.width, pt.dy * size.height);
        if (ovalRect.inflate(18).contains(pos)) {
          canvas.drawCircle(pos, 1.8, dotPaint);
        }
      }
    }

    final baseBorderPaint = Paint()
      ..color = isRejected
          ? AppTheme.redDanger
          : isVerified
              ? AppTheme.greenSuccess
              : isHoldStill
                  ? const Color(0xFF06B6D4)
                  : const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isHoldStill ? 6.0 : 5.0;
    canvas.drawOval(ovalRect, baseBorderPaint);

    if (!isRejected) {
      final arcRect = ovalRect.inflate(10.0);
      final donePaint = Paint()
        ..color = AppTheme.greenSuccess
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.0
        ..strokeCap = StrokeCap.round;
      final pendingPaint = Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round;

      const double sweep = math.pi / 2 - 0.24;
      canvas.drawArc(
        arcRect,
        -3 * math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.topDone) ? donePaint : pendingPaint,
      );
      canvas.drawArc(
        arcRect,
        -math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.rightDone) ? donePaint : pendingPaint,
      );
      canvas.drawArc(
        arcRect,
        math.pi / 4 + 0.12,
        sweep,
        false,
        (isVerified || circleProgress.bottomDone) ? donePaint : pendingPaint,
      );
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
    return oldDelegate.ringLightActive != ringLightActive ||
        oldDelegate.isHoldStill != isHoldStill ||
        oldDelegate.isVerified != isVerified ||
        oldDelegate.isRejected != isRejected ||
        oldDelegate.circleProgress.completedCount !=
            circleProgress.completedCount ||
        oldDelegate.meshPoints != meshPoints;
  }
}
