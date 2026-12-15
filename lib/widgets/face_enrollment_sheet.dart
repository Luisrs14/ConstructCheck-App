import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../services/face_detection_service.dart';
import '../theme/app_theme.dart';

class FaceCaptureResult {
  final String? photoBase64;
  final List<double>? faceDescriptor;
  final List<List<double>>? faceTemplates;
  final String summary;

  const FaceCaptureResult({
    this.photoBase64,
    this.faceDescriptor,
    this.faceTemplates,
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
  static const List<String> _poseInstructions = [
    'Paso 1/3: Mira de frente a la cámara',
    'Paso 2/3: Gira ligeramente a la izquierda (o cambia luz/lentes)',
    'Paso 3/3: Gira ligeramente a la derecha',
  ];

  final FaceDetectionService _faceService = FaceDetectionService();

  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  CameraController? _controller;
  bool _loading = true;
  bool _capturing = false;
  String? _error;

  final List<List<double>> _capturedTemplates = [];
  String? _primaryThumbBase64;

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

  Future<void> _capturePoseStep() async {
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

      _capturedTemplates.add(extracted.descriptor!);
      _primaryThumbBase64 ??= extracted.thumbnailBase64;

      if (_capturedTemplates.length >= 3) {
        _finishWithTemplates();
      } else {
        setState(() {
          _capturing = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'No se pudo capturar el mapeo facial ($e).';
      });
    }
  }

  void _finishWithTemplates() {
    Navigator.of(context).pop(
      FaceCaptureResult(
        photoBase64: _primaryThumbBase64,
        faceDescriptor: _capturedTemplates.first,
        faceTemplates: List<List<double>>.from(_capturedTemplates),
        summary:
            'Mapeo facial estructural guardado (${_capturedTemplates.length} muestras multi-ángulo).',
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stepIdx = _capturedTemplates.length.clamp(0, 2);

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
                        'Mapeo Estructural de Facciones',
                        style: TextStyle(
                          fontSize: 17,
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
            const SizedBox(height: 8),

            // 3-step mapping progress bar
            Row(
              children: List.generate(3, (i) {
                final done = i < _capturedTemplates.length;
                final current = i == _capturedTemplates.length;
                return Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: done
                          ? AppTheme.greenSuccess
                          : current
                              ? AppTheme.orangeAction
                              : AppTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 8),
            Text(
              _poseInstructions[stepIdx],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyPrimary,
              ),
            ),
            const SizedBox(height: 10),

            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 270,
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
                          width: 170,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(110),
                            border: Border.all(
                              color: _capturedTemplates.isNotEmpty
                                  ? AppTheme.greenSuccess
                                  : Colors.white.withValues(alpha: 0.9),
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
                'Captura 3 muestras para mayor precisión ante cambios de luz, lentes o barba.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            const SizedBox(height: 10),
            if (_controller != null && _controller!.value.isInitialized)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenSuccess,
                ),
                onPressed: _capturing ? null : _capturePoseStep,
                icon: _capturing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.face_retouching_natural_rounded),
                label: Text(
                  _capturing
                      ? 'MAPEANDO FACCIONES...'
                      : 'CAPTURAR MUESTRA ${_capturedTemplates.length + 1} DE 3',
                ),
              ),
            if (_capturedTemplates.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _capturing ? null : _finishWithTemplates,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  'Guardar con ${_capturedTemplates.length} muestra(s)',
                ),
              ),
            ],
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
