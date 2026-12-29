import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/face_detection_service.dart';
import '../services/io_file_helper.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';

/// Reusable lightweight camera capture modal that returns a compact base64 image
/// (used for RH photos, purchase tickets, and daily/weekly/monthly progress captures).
class QuickPhotoSheet extends StatefulWidget {
  final String title;
  final bool preferBackCamera;

  const QuickPhotoSheet({
    super.key,
    required this.title,
    this.preferBackCamera = true,
  });

  @override
  State<QuickPhotoSheet> createState() => _QuickPhotoSheetState();
}

class _QuickPhotoSheetState extends State<QuickPhotoSheet> {
  final FaceDetectionService _imageHelper = FaceDetectionService();
  CameraController? _controller;
  bool _loading = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'No se encontró cámara disponible.';
          });
        }
        return;
      }
      final preferred = widget.preferBackCamera
          ? CameraLensDirection.back
          : CameraLensDirection.front;
      final cam = cameras.firstWhere(
        (c) => c.lensDirection == preferred,
        orElse: () => cameras.first,
      );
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
          _error = 'No se pudo iniciar la cámara.';
        });
      }
    }
  }

  Future<void> _takePhoto() async {
    if (_controller == null || !_controller!.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      await HapticFeedback.lightImpact();
      final file = await _controller!.takePicture();
      final rawBytes = await readLocalFileBytes(file.path);
      if (rawBytes != null) {
        final validationError = SecuritySanitizer.validateImageBytes(rawBytes);
        if (validationError != null) {
          if (mounted) {
            setState(() {
              _capturing = false;
              _error = validationError;
            });
          }
          return;
        }
      }
      final base64 = await _imageHelper.createCompactEvidenceFromFile(file.path);
      if (!mounted) return;
      await HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop(base64);
    } catch (_) {
      if (mounted) {
        setState(() {
          _capturing = false;
          _error = 'No se pudo capturar la imagen.';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _imageHelper.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 280,
                color: Colors.black,
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : (_controller != null && _controller!.value.isInitialized)
                        ? CameraPreview(_controller!)
                        : Center(
                            child: Text(
                              _error ?? 'Cámara no disponible',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: (_controller != null &&
                      _controller!.value.isInitialized &&
                      !_capturing)
                  ? _takePhoto
                  : null,
              icon: _capturing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.inkOnDark,
                      ),
                    )
                  : const Icon(Icons.camera_alt_outlined, size: 19),
              label: Text(_capturing ? 'Guardando…' : 'Capturar foto'),
            ),
          ],
        ),
      ),
    );
  }
}
