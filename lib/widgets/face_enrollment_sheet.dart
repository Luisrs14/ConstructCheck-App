import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../services/face_detection_service.dart';
import '../theme/app_theme.dart';

class FaceCaptureResult {
  final String? photoBase64;
  final List<double>? faceDescriptor;
  final String summary;

  const FaceCaptureResult({
    this.photoBase64,
    this.faceDescriptor,
    required this.summary,
  });
}

class FaceEnrollmentSheet extends StatefulWidget {
  final String? workerName;

  const FaceEnrollmentSheet({super.key, this.workerName});

  @override
  State<FaceEnrollmentSheet> createState() => _FaceEnrollmentSheetState();
}

class _FaceEnrollmentSheetState extends State<FaceEnrollmentSheet> {
  final FaceDetectionService _faceService = FaceDetectionService();

  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  CameraController? _controller;
  bool _loading = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initCameras();
  }

  Future<void> _initCameras() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'No se detectó cámara disponible.';
          });
        }
        return;
      }

      // Default to front camera
      final frontIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _cameraIndex = frontIdx >= 0 ? frontIdx : 0;
      await _startCamera(_cameras[_cameraIndex]);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo iniciar la cámara en este dispositivo.';
        });
      }
    }
  }

  Future<void> _startCamera(CameraDescription cam) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final prev = _controller;
    _controller = null;
    await prev?.dispose();

    try {
      final ctrl = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo activar la cámara seleccionada.';
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _capturing) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _startCamera(_cameras[_cameraIndex]);
  }

  Future<void> _takeAndExtractFace() async {
    if (_controller == null || !_controller!.value.isInitialized || _capturing) {
      return;
    }
    setState(() {
      _capturing = true;
      _error = null;
    });

    try {
      final file = await _controller!.takePicture();
      final extracted = await _faceService.extractProfileFromFile(file.path);

      if (!mounted) return;
      if (!extracted.success || extracted.descriptor == null) {
        setState(() {
          _capturing = false;
          _error = extracted.message;
        });
        return;
      }

      Navigator.of(context).pop(
        FaceCaptureResult(
          photoBase64: extracted.thumbnailBase64,
          faceDescriptor: extracted.descriptor,
          summary:
              'Perfil biométrico facial capturado y verificado (170 rasgos).',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'No se pudo capturar el perfil facial ($e).';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                      const Text(
                        'Enrolamiento Biométrico Facial',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                      if (widget.workerName != null)
                        Text(
                          widget.workerName!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_cameras.length > 1)
                  IconButton(
                    tooltip: 'Cambiar cámara frontal/trasera',
                    icon: const Icon(
                      Icons.cameraswitch_rounded,
                      color: AppTheme.navyPrimary,
                    ),
                    onPressed: _switchCamera,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 290,
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_loading)
                      const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    else if (_controller != null &&
                        _controller!.value.isInitialized)
                      ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _controller!.value.previewSize?.height ?? 480,
                            height: _controller!.value.previewSize?.width ?? 640,
                            child: CameraPreview(_controller!),
                          ),
                        ),
                      )
                    else
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _error ?? 'Cámara no disponible',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 175,
                          height: 225,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(110),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.9),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.redSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.redDanger),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppTheme.redDanger,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              )
            else
              const Text(
                'Coloca el rostro de frente, con buena iluminación y ojos visibles dentro del óvalo.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            const SizedBox(height: 12),
            if (_controller != null && _controller!.value.isInitialized)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenSuccess,
                ),
                onPressed: _capturing ? null : _takeAndExtractFace,
                icon: _capturing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.camera_rounded),
                label: Text(
                  _capturing
                      ? 'EXTRAYENDO RASGOS BIOMÉTRICOS...'
                      : 'CAPTURAR Y ENROLAR ROSTRO',
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _capturing
                  ? null
                  : () {
                      Navigator.of(context).pop(
                        const FaceCaptureResult(
                          summary:
                              'Perfil facial simulado registrado (Modo Emulador).',
                        ),
                      );
                    },
              icon: const Icon(Icons.bolt_rounded),
              label: const Text('Simular Captura Facial (Emulador)'),
            ),
          ],
        ),
      ),
    );
  }
}
