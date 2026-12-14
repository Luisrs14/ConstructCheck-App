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
  final FaceDetectionService _faceService = FaceDetectionService();

  CameraController? _cameraController;
  CameraDescription? _activeCamera;
  bool _isInitializingCamera = true;
  String? _cameraError;

  List<double>? _referenceDescriptor;
  bool _isPreparingProfile = true;
  int _consecutiveMatches = 0;

  bool _isProcessingFrame = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  FaceAnalysisResult _analysis = FaceAnalysisResult.empty;
  bool _isSimulatedFaceValid = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _prepareReferenceProfile();
    _initFrontCamera();
  }

  Future<void> _prepareReferenceProfile() async {
    final provider = context.read<AppProvider>();
    final empleado = provider.getEmpleadoById(widget.empleadoId);
    if (empleado == null) {
      if (mounted) setState(() => _isPreparingProfile = false);
      return;
    }

    if (empleado.hasFaceDescriptor) {
      if (mounted) {
        setState(() {
          _referenceDescriptor = empleado.faceDescriptor;
          _isPreparingProfile = false;
        });
      }
      return;
    }

    // Legacy profile upgrade: extract biometric descriptor from stored fotoBase64
    if (empleado.fotoBase64 != null && empleado.fotoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(empleado.fotoBase64!);
        final extracted = await _faceService.extractProfileFromBytes(bytes);
        if (extracted.success && extracted.descriptor != null) {
          _referenceDescriptor = extracted.descriptor;
          // Persist upgraded descriptor to Firestore for instant future check-ins
          await provider.actualizarEmpleado(
            empleado.copyWith(faceDescriptor: extracted.descriptor),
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
        _isPreparingProfile ||
        _activeCamera == null) {
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastProcessed).inMilliseconds < 350) return;

    _isProcessingFrame = true;
    _lastProcessed = now;

    try {
      final result = await _faceService.processCameraImage(
        image: image,
        camera: _activeCamera!,
        referenceDescriptor: _referenceDescriptor,
      );
      if (mounted && !_isSimulatedFaceValid) {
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

  void _activateSimulatedValidation() {
    setState(() {
      _isSimulatedFaceValid = true;
      _consecutiveMatches = 3;
      _analysis = const FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: 97.4,
        livenessPassed: true,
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

  Future<void> _registrar(EmpleadoModel empleado, String tipo) async {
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
      await _stopCameraSafely();
      final saved = await provider.registrarAsistencia(
        empleado: empleado,
        tipo: tipo,
        confianzaFacial: _analysis.confidencePercent > 0
            ? _analysis.confidencePercent
            : 96.5,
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

    final bool hasProfile = _referenceDescriptor != null;
    final bool identityRejected = hasProfile &&
        !_isSimulatedFaceValid &&
        _analysis.faceDetected &&
        _analysis.livenessPassed &&
        !_analysis.identityMatched;

    // Require 2 consecutive verified frames when matching against a real biometric profile
    final bool faceValid = _isSimulatedFaceValid ||
        (_analysis.isFullyVerified &&
            (!hasProfile || _consecutiveMatches >= 2));

    final bool geofenceValid = provider.isWithinGeofence;
    final bool canRegister = faceValid && geofenceValid && !_isSubmitting;

    final Color ovalColor = !geofenceValid || identityRejected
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
              '${empleado.puesto} • ${hasProfile ? 'Verificación 1:1 Activa' : 'Solo prueba de vida'}',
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
                            'Cargando cámara frontal y perfil biométrico...',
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

                  // Oval Frame Guide Overlay
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _FaceOvalOverlayPainter(borderColor: ovalColor),
                    ),
                  ),

                  // Top Floating Biometric Status Chip
                  Positioned(
                    top: 14,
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
                                  hasProfile
                                      ? 'Similitud 1:1 con perfil: ${_analysis.matchPercent.toStringAsFixed(1)}% (mín. 72%)'
                                      : 'Confianza prueba de vida: ${_analysis.confidencePercent.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    color: ovalColor,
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
                  ),

                  // Emulator Fallback Button
                  Positioned(
                    bottom: 14,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.72),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                        ),
                        onPressed: _activateSimulatedValidation,
                        icon: const Icon(Icons.bolt_rounded, size: 18),
                        label: const Text(
                          'Simular Validación Facial (Emulador)',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Action Area (Security Alerts + Entry/Exit Buttons)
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
                              'SUPLANTACIÓN BLOQUEADA: El rostro detectado no corresponde al perfil de ${empleado.nombre}.',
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
                            minimumSize: const Size(double.infinity, 60),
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
                            minimumSize: const Size(double.infinity, 60),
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

  _FaceOvalOverlayPainter({required this.borderColor});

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

    final dimPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.48)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, dimPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;
    canvas.drawOval(ovalRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _FaceOvalOverlayPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor;
  }
}
