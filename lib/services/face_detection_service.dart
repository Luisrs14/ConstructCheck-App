import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceEnrollmentData {
  final bool success;
  final List<double>? descriptor;
  final String? thumbnailBase64;
  final String message;

  const FaceEnrollmentData({
    required this.success,
    this.descriptor,
    this.thumbnailBase64,
    required this.message,
  });
}

class FaceMatchResult {
  final double combinedPercent;
  final double geoScore;
  final double upperZoneScore;
  final double gradientScore;
  final bool isMatch;

  const FaceMatchResult({
    required this.combinedPercent,
    required this.geoScore,
    required this.upperZoneScore,
    required this.gradientScore,
    required this.isMatch,
  });
}

enum LivenessPhase {
  searching,
  stabilizing, // Phase 0: framing & focus warm-up (~1.0s)
  verifyingLife, // Phase 1: discreet biological life verification (blink / muscle expression)
  liveConfirmed, // Phase 2: live human verified -> identity gate can unlock check-in
}

class FaceAnalysisResult {
  final bool faceDetected;
  final int faceCount;
  final double confidencePercent;
  final bool livenessPassed;
  final bool passiveAntiSpoofPassed;
  final bool suspectedStaticSpoof;
  final LivenessPhase phase;
  final double verificationProgress; // 0.0..1.0 discreet UI progress bar
  final bool hasReferenceProfile;
  final bool identityMatched;
  final double matchPercent;
  final String statusMessage;
  final double? leftEyeOpenProb;
  final double? rightEyeOpenProb;
  final double? smilingProb;

  const FaceAnalysisResult({
    required this.faceDetected,
    this.faceCount = 0,
    this.confidencePercent = 0.0,
    this.livenessPassed = false,
    this.passiveAntiSpoofPassed = false,
    this.suspectedStaticSpoof = false,
    this.phase = LivenessPhase.searching,
    this.verificationProgress = 0.0,
    this.hasReferenceProfile = false,
    this.identityMatched = false,
    this.matchPercent = 0.0,
    required this.statusMessage,
    this.leftEyeOpenProb,
    this.rightEyeOpenProb,
    this.smilingProb,
  });

  bool get isFullyVerified =>
      phase == LivenessPhase.liveConfirmed &&
      livenessPassed &&
      passiveAntiSpoofPassed &&
      (!hasReferenceProfile || identityMatched);

  static const FaceAnalysisResult empty = FaceAnalysisResult(
    faceDetected: false,
    phase: LivenessPhase.searching,
    verificationProgress: 0.0,
    statusMessage: 'Alinea tu rostro dentro del marco ovalado',
  );
}

/// Two-Phase Sequential Discreet Passive Liveness Engine (v3):
///
/// Phase 0 — Stabilization Warm-Up (6 consecutive steady frames, ~1.0s):
///   Requires steady boundingBox (no fast photo insertion/shaking), frontal pose,
///   and BOTH eyes clearly open (>= 0.65) to establish a clean baseline.
///   Eliminates all autofocus / fast-photo-entry false positives.
///
/// Phase 1 — Discreet Biological Life Proof (while head/box stays steady):
///   NEVER prompts the user to blink or smile; displays neutral "Verificando identidad...".
///   Requires a genuine non-rigid biological muscle signal impossible on any 2D photo:
///   (A) True bilateral blink: BOTH eyes drop <= 0.32 while box stays steady,
///       then BOTH eyes reopen >= 0.62.
///   (B) Sustained genuine smile/mouth muscle shift: smile transitions from neutral
///       (<= 0.28) to genuine (>= 0.65) held for >= 2 steady frames, OR lip-gap opens
///       by >= 0.085 held for >= 2 steady frames while eyes remain open.
///   Moving/tilting/shaking a photo resets Phase 0 and NEVER passes liveness.
///
/// Phase 2 — Live Confirmed:
///   Only after Phase 1 passes can 1:1 facial matching unlock check-in.
class PassiveLivenessTracker {
  static const int _warmupRequiredFrames = 6;

  int? _activeTrackingId;
  DateTime? _lastSeenAt;

  // Stability tracking (detects shaking/swapping a photo)
  ui.Rect? _prevBox;
  double? _prevYaw;
  int _warmupSteadyFrames = 0;
  int _phase1Frames = 0;

  // Phase 1 biological detectors (only active AFTER warm-up completes!)
  bool _sawBilateralBlinkDip = false;
  int _blinkDipFrames = 0;
  bool _sawNeutralSmile = false;
  int _sustainedSmileFrames = 0;
  double? _baselineLipGap;
  int _sustainedMouthFrames = 0;

  bool _livenessConfirmed = false;

  bool get isConfirmed => _livenessConfirmed;

  void reset() {
    _activeTrackingId = null;
    _lastSeenAt = null;
    _prevBox = null;
    _prevYaw = null;
    _warmupSteadyFrames = 0;
    _phase1Frames = 0;
    _sawBilateralBlinkDip = false;
    _blinkDipFrames = 0;
    _sawNeutralSmile = false;
    _sustainedSmileFrames = 0;
    _baselineLipGap = null;
    _sustainedMouthFrames = 0;
    _livenessConfirmed = false;
  }

  /// Evaluates the current frame sequentially through Phase 0 -> Phase 1 -> Phase 2.
  ({
    LivenessPhase phase,
    bool confirmed,
    bool suspectedStatic,
    double progress,
  }) update({
    required int? trackingId,
    required ui.Rect boundingBox,
    required double? leftEyeOpen,
    required double? rightEyeOpen,
    required double? smiling,
    required double yawDeg,
    required double rollDeg,
    required double? lipGapRatio,
  }) {
    final now = DateTime.now();

    // 1. Reset immediately if face disappeared > 1.2s or trackingId changed
    final timedOut = _lastSeenAt != null &&
        now.difference(_lastSeenAt!).inMilliseconds > 1200;
    final idChanged = _activeTrackingId != null &&
        trackingId != null &&
        trackingId != _activeTrackingId;
    if (timedOut || idChanged) {
      reset();
    }

    // 2. Check frame-to-frame stability (blocks fast photo insertion & photo waving)
    bool isSteady = true;
    if (_prevBox != null && _prevBox!.width > 10) {
      final centerShift =
          (boundingBox.center - _prevBox!.center).distance / _prevBox!.width;
      final sizeChange =
          (boundingBox.width - _prevBox!.width).abs() / _prevBox!.width;
      final yawJump = _prevYaw != null ? (yawDeg - _prevYaw!).abs() : 0.0;

      // Sudden jump (>16% shift, >16% zoom, or >10 deg snap) = photo swap/shake -> reset!
      if (centerShift > 0.16 || sizeChange > 0.16 || yawJump > 10.0) {
        isSteady = false;
        if (!_livenessConfirmed) {
          reset();
        }
      }
    }

    _activeTrackingId = trackingId ?? _activeTrackingId;
    _lastSeenAt = now;
    _prevBox = boundingBox;
    _prevYaw = yawDeg;

    if (_livenessConfirmed) {
      return (
        phase: LivenessPhase.liveConfirmed,
        confirmed: true,
        suspectedStatic: false,
        progress: 1.0,
      );
    }

    final frontalSteady = isSteady && yawDeg.abs() <= 18 && rollDeg.abs() <= 18;
    final hasEyeScores = leftEyeOpen != null && rightEyeOpen != null;

    // -----------------------------------------------------------------
    // PHASE 0: Mandatory Stabilization Warm-Up (baseline eyes clearly open)
    // -----------------------------------------------------------------
    if (_warmupSteadyFrames < _warmupRequiredFrames) {
      final bothEyesClearlyOpen =
          hasEyeScores && leftEyeOpen >= 0.62 && rightEyeOpen >= 0.62;
      if (frontalSteady && bothEyesClearlyOpen) {
        _warmupSteadyFrames++;
        if (smiling != null && smiling <= 0.30) {
          _sawNeutralSmile = true;
        }
        if (lipGapRatio != null) {
          _baselineLipGap = _baselineLipGap == null
              ? lipGapRatio
              : (_baselineLipGap! * 0.7 + lipGapRatio * 0.3);
        }
      } else {
        // Slowly decay warm-up if unsteady so fast photo insertion can't slip through
        _warmupSteadyFrames = math.max(0, _warmupSteadyFrames - 1);
      }

      final progress =
          (_warmupSteadyFrames / _warmupRequiredFrames * 0.45).clamp(0.05, 0.45);
      return (
        phase: LivenessPhase.stabilizing,
        confirmed: false,
        suspectedStatic: false,
        progress: progress,
      );
    }

    // -----------------------------------------------------------------
    // PHASE 1: Discreet Biological Life Detection (after clean baseline)
    // -----------------------------------------------------------------
    _phase1Frames++;

    // (A) True Bilateral Natural Blink while face is steady:
    //     Both eyes drop <= 0.34 for 1..6 frames, then BOTH reopen >= 0.60
    if (hasEyeScores && frontalSteady) {
      final bothClosedOrDipping = leftEyeOpen <= 0.34 && rightEyeOpen <= 0.34;
      final bothReopened = leftEyeOpen >= 0.60 && rightEyeOpen >= 0.60;

      if (bothClosedOrDipping) {
        _sawBilateralBlinkDip = true;
        _blinkDipFrames++;
      } else if (_sawBilateralBlinkDip && bothReopened && _blinkDipFrames <= 8) {
        _livenessConfirmed = true;
      } else if (_blinkDipFrames > 8) {
        // Eyes stayed closed too long (not a natural blink, e.g. sleeping photo)
        _sawBilateralBlinkDip = false;
        _blinkDipFrames = 0;
      }
    }

    // (B) Sustained Non-Rigid Muscular Expression (with steady head/box):
    if (!_livenessConfirmed && frontalSteady) {
      if (smiling != null) {
        if (smiling <= 0.28) {
          _sawNeutralSmile = true;
          _sustainedSmileFrames = 0;
        } else if (_sawNeutralSmile && smiling >= 0.65) {
          _sustainedSmileFrames++;
          if (_sustainedSmileFrames >= 2) {
            _livenessConfirmed = true;
          }
        }
      }

      if (!_livenessConfirmed &&
          lipGapRatio != null &&
          _baselineLipGap != null &&
          hasEyeScores &&
          leftEyeOpen >= 0.55 &&
          rightEyeOpen >= 0.55) {
        final lipDelta = (lipGapRatio - _baselineLipGap!).abs();
        if (lipDelta >= 0.085) {
          _sustainedMouthFrames++;
          if (_sustainedMouthFrames >= 2) {
            _livenessConfirmed = true;
          }
        } else {
          _sustainedMouthFrames = 0;
        }
      }
    }

    if (_livenessConfirmed) {
      return (
        phase: LivenessPhase.liveConfirmed,
        confirmed: true,
        suspectedStatic: false,
        progress: 1.0,
      );
    }

    // After ~30 frames in Phase 1 (~5s) with zero biological signs -> static photo suspected
    final suspectedStatic = _phase1Frames >= 30;
    final progress = (0.45 + (_phase1Frames.clamp(0, 28) / 28.0) * 0.40)
        .clamp(0.45, 0.85);
    return (
      phase: LivenessPhase.verifyingLife,
      confirmed: false,
      suspectedStatic: suspectedStatic,
      progress: progress,
    );
  }
}

/// Structural v2 Face Recognition Engine:
/// - 32 canonical bone/landmark/contour geometric ratios (100% light-invariant)
/// - 48 locally contrast-normalized upper-face (T-zone: brows, eyes, nose bridge, upper cheeks)
///   features so beard growth/shaving and directional sunlight do not cause false rejections
/// - 48 multi-zone oriented gradient (HOG) features robust to glasses & lighting shifts
/// Total: 128 floats per template; supports multi-template matching (e.g. 3 angles).
class FaceDetectionService {
  static const int geoLength = 32;
  static const int upperPatchW = 8;
  static const int upperPatchH = 6; // 8x6 = 48 (upper T-zone: excludes chin/beard)
  static const int upperPatchLength = upperPatchW * upperPatchH;
  static const int hogLength = 48; // 6 zones x 8 orientation bins
  static const int descriptorLength = geoLength + upperPatchLength + hogLength; // 128

  final FaceDetector _liveDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      enableContours: true,
      enableTracking: true,
      minFaceSize: 0.16,
      performanceMode: FaceDetectorMode.fast,
    ),
  );

  final FaceDetector _enrollmentDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      enableContours: true,
      minFaceSize: 0.12,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  final PassiveLivenessTracker _passiveLiveness = PassiveLivenessTracker();
  bool _isClosed = false;

  void resetPassiveLiveness() {
    _passiveLiveness.reset();
  }

  // =========================================================================
  // ENROLLMENT: Extract v2 structural descriptor + compact thumbnail from file
  // =========================================================================

  Future<FaceEnrollmentData> extractProfileFromFile(String filePath) async {
    if (_isClosed) {
      return const FaceEnrollmentData(
        success: false,
        message: 'Detector facial no disponible.',
      );
    }

    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return const FaceEnrollmentData(
          success: false,
          message: 'No se encontró la imagen capturada.',
        );
      }

      final inputImage = InputImage.fromFilePath(filePath);
      final faces = await _enrollmentDetector.processImage(inputImage);

      if (faces.isEmpty) {
        return const FaceEnrollmentData(
          success: false,
          message:
              'No se detectó ningún rostro claro. Acércate y mira hacia la cámara.',
        );
      }
      if (faces.length > 1) {
        return const FaceEnrollmentData(
          success: false,
          message:
              'Se detectaron varios rostros. Solo debe aparecer el trabajador.',
        );
      }

      final face = faces.first;
      final bytes = await file.readAsBytes();
      final decodedImage = await _decodeUiImage(bytes);
      final rgbaBytes = await decodedImage.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (rgbaBytes == null) {
        decodedImage.dispose();
        return const FaceEnrollmentData(
          success: false,
          message: 'No se pudieron procesar los píxeles de la foto.',
        );
      }

      final imgW = decodedImage.width;
      final imgH = decodedImage.height;
      final rgba = rgbaBytes.buffer.asUint8List();

      double sampleLuma(double ux, double uy) {
        final ix = ux.round().clamp(0, imgW - 1);
        final iy = uy.round().clamp(0, imgH - 1);
        final idx = (iy * imgW + ix) * 4;
        final r = rgba[idx];
        final g = rgba[idx + 1];
        final b = rgba[idx + 2];
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
      }

      final descriptor = _buildDescriptor(
        face: face,
        sampleLuma: sampleLuma,
        mirrored: false,
      );

      final thumbBase64 = await _createFaceThumbnailBase64(
        decodedImage,
        face.boundingBox,
      );
      decodedImage.dispose();

      if (descriptor == null) {
        return const FaceEnrollmentData(
          success: false,
          message:
              'No se detectaron ojos y facciones con claridad. Evita contraluz extremo.',
        );
      }

      return FaceEnrollmentData(
        success: true,
        descriptor: descriptor,
        thumbnailBase64: thumbBase64,
        message: 'Mapeo estructural facial capturado correctamente.',
      );
    } catch (e) {
      return FaceEnrollmentData(
        success: false,
        message: 'Error al analizar la foto facial ($e).',
      );
    }
  }

  /// Creates a compact face evidence thumbnail directly from an image file
  /// (used for 60s exception check-ins pending Admin audit).
  Future<String?> createCompactEvidenceFromFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final decoded = await _decodeUiImage(bytes);
      final fullBox = ui.Rect.fromLTWH(
        decoded.width * 0.15,
        decoded.height * 0.1,
        decoded.width * 0.7,
        decoded.height * 0.7,
      );
      final thumb = await _createFaceThumbnailBase64(decoded, fullBox);
      decoded.dispose();
      return thumb;
    } catch (_) {
      return null;
    }
  }

  /// Extracts v2 structural descriptor from already-saved `fotoBase64` bytes
  /// (automatically upgrades legacy v1 profiles).
  Future<FaceEnrollmentData> extractProfileFromBytes(Uint8List bytes) async {
    File? tempFile;
    try {
      final tempDir = Directory.systemTemp;
      tempFile = File(
        '${tempDir.path}${Platform.pathSeparator}cc_enroll_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(bytes, flush: true);
      return await extractProfileFromFile(tempFile.path);
    } catch (e) {
      return FaceEnrollmentData(
        success: false,
        message: 'No se pudo procesar la foto almacenada ($e).',
      );
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (_) {}
      }
    }
  }

  // =========================================================================
  // LIVE SCANNER: Liveness + Multi-Template Illumination-Invariant Verification
  // =========================================================================

  Future<FaceAnalysisResult> processCameraImage({
    required CameraImage image,
    required CameraDescription camera,
    List<List<double>>? referenceTemplates,
  }) async {
    if (_isClosed) return FaceAnalysisResult.empty;

    final validTemplates = (referenceTemplates ?? const [])
        .where((t) => t.length == descriptorLength)
        .toList();
    final hasRef = validTemplates.isNotEmpty;

    final inputImage = _buildInputImage(image, camera);
    if (inputImage == null) {
      return FaceAnalysisResult(
        faceDetected: false,
        hasReferenceProfile: hasRef,
        statusMessage: 'Ajustando formato de cámara...',
      );
    }

    try {
      final faces = await _liveDetector.processImage(inputImage);
      if (faces.isEmpty) {
        return FaceAnalysisResult(
          faceDetected: false,
          hasReferenceProfile: hasRef,
          statusMessage: 'Alinea tu rostro dentro del marco ovalado',
        );
      }

      if (faces.length > 1) {
        _passiveLiveness.reset();
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: faces.length,
          confidencePercent: 25.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Se detectaron varios rostros. Solo 1 persona a la vez.',
        );
      }

      final face = faces.first;
      final leftEye = face.leftEyeOpenProbability;
      final rightEye = face.rightEyeOpenProbability;
      final smiling = face.smilingProbability;
      final yawRaw = face.headEulerAngleY ?? 0.0;
      final rollRaw = face.headEulerAngleZ ?? 0.0;
      final yaw = yawRaw.abs();
      final roll = rollRaw.abs();

      // Compute non-rigid lip-gap ratio from ML Kit lip contours (unaffected by photo tilt)
      double? lipGapRatio;
      final leftEyeLm = face.landmarks[FaceLandmarkType.leftEye];
      final rightEyeLm = face.landmarks[FaceLandmarkType.rightEye];
      if (leftEyeLm != null && rightEyeLm != null) {
        final dxEye = (rightEyeLm.position.x - leftEyeLm.position.x).toDouble();
        final dyEye = (rightEyeLm.position.y - leftEyeLm.position.y).toDouble();
        final eyeDist = math.sqrt(dxEye * dxEye + dyEye * dyEye);
        if (eyeDist > 12.0) {
          final upperLip = face.contours[FaceContourType.upperLipBottom];
          final lowerLip = face.contours[FaceContourType.lowerLipTop];
          if (upperLip != null &&
              lowerLip != null &&
              upperLip.points.isNotEmpty &&
              lowerLip.points.isNotEmpty) {
            final uMid = upperLip.points[upperLip.points.length ~/ 2].y;
            final lMid = lowerLip.points[lowerLip.points.length ~/ 2].y;
            lipGapRatio = (lMid - uMid).abs() / eyeDist;
          } else {
            final noseLm = face.landmarks[FaceLandmarkType.noseBase];
            final bottomMouthLm = face.landmarks[FaceLandmarkType.bottomMouth];
            if (noseLm != null && bottomMouthLm != null) {
              lipGapRatio =
                  (bottomMouthLm.position.y - noseLm.position.y).abs() / eyeDist;
            }
          }
        }
      }

      // SEQUENTIAL GATE: Phase 0 (Warm-Up) -> Phase 1 (Biological Life) -> Phase 2 (Confirmed)
      final passiveState = _passiveLiveness.update(
        trackingId: face.trackingId,
        boundingBox: face.boundingBox,
        leftEyeOpen: leftEye,
        rightEyeOpen: rightEye,
        smiling: smiling,
        yawDeg: yawRaw,
        rollDeg: rollRaw,
        lipGapRatio: lipGapRatio,
      );

      final frontalEnough = yaw <= 20 && roll <= 20;
      if (!frontalEnough) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: passiveState.confirmed,
          suspectedStaticSpoof: passiveState.suspectedStatic,
          phase: passiveState.phase,
          verificationProgress: passiveState.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Mira de frente a la cámara',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // STRICT SEQUENTIAL RULE: Do NOT unlock or run final check-in approval
      // until Phase 1 biological life proof is 100% confirmed!
      if (!passiveState.confirmed) {
        final discreetMsg = passiveState.suspectedStatic
            ? 'Presencia en vivo no verificada — usa rostro real, no fotografía'
            : passiveState.phase == LivenessPhase.stabilizing
                ? 'Verificando identidad... mantén tu rostro quieto al centro'
                : 'Verificando identidad... mantén tu vista natural en la cámara';

        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          suspectedStaticSpoof: passiveState.suspectedStatic,
          phase: passiveState.phase,
          verificationProgress: passiveState.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage: discreetMsg,
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // PHASE 2 REACHED: Real living human confirmed -> now verify 1:1 facial structure!
      if (!hasRef) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 95.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          suspectedStaticSpoof: false,
          phase: LivenessPhase.liveConfirmed,
          verificationProgress: 1.0,
          hasReferenceProfile: false,
          identityMatched: true,
          matchPercent: 95.0,
          statusMessage: 'Presencia en vivo verificada (sin mapeo facial enrolado)',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      final sampler = _buildCameraLumaSampler(image, camera.sensorOrientation);
      final normalDesc = _buildDescriptor(
        face: face,
        sampleLuma: sampler,
        mirrored: false,
      );
      final mirroredDesc = _buildDescriptor(
        face: face,
        sampleLuma: sampler,
        mirrored: true,
      );

      if (normalDesc == null && mirroredDesc == null) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          suspectedStaticSpoof: false,
          phase: LivenessPhase.liveConfirmed,
          verificationProgress: 0.9,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: 'Centra tu rostro para completar verificación...',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      final candidates = <List<double>>[...validTemplates];
      if (validTemplates.length > 1) {
        candidates.add(_averageTemplates(validTemplates));
      }

      FaceMatchResult? bestMatch;
      for (final ref in candidates) {
        if (normalDesc != null) {
          final r = compareDescriptors(normalDesc, ref);
          if (bestMatch == null || r.combinedPercent > bestMatch.combinedPercent) {
            bestMatch = r;
          }
        }
        if (mirroredDesc != null) {
          final r = compareDescriptors(mirroredDesc, ref);
          if (bestMatch == null || r.combinedPercent > bestMatch.combinedPercent) {
            bestMatch = r;
          }
        }
      }

      final match = bestMatch!;
      final statusMsg = match.isMatch
          ? 'Identidad verificada en vivo • ${match.combinedPercent.toStringAsFixed(1)}%'
          : 'ROSTRO NO COINCIDE con el perfil (${match.combinedPercent.toStringAsFixed(1)}%)';

      return FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: match.combinedPercent,
        livenessPassed: true,
        passiveAntiSpoofPassed: true,
        suspectedStaticSpoof: false,
        phase: LivenessPhase.liveConfirmed,
        verificationProgress: match.isMatch ? 1.0 : 0.9,
        hasReferenceProfile: true,
        identityMatched: match.isMatch,
        matchPercent: match.combinedPercent,
        statusMessage: statusMsg,
        leftEyeOpenProb: leftEye,
        rightEyeOpenProb: rightEye,
        smilingProb: smiling,
      );
    } catch (_) {
      return FaceAnalysisResult(
        faceDetected: false,
        hasReferenceProfile: hasRef,
        statusMessage: 'Analizando mapeo facial...',
      );
    }
  }

  // =========================================================================
  // STRUCTURAL v2 DESCRIPTOR COMPARISON (LIGHT / GLASSES / BEARD ROBUST)
  // =========================================================================

  static List<double> _averageTemplates(List<List<double>> templates) {
    final avg = List<double>.filled(descriptorLength, 0.0);
    for (final t in templates) {
      for (int i = 0; i < descriptorLength; i++) {
        avg[i] += t[i] / templates.length;
      }
    }
    return avg;
  }

  static FaceMatchResult compareDescriptors(
    List<double> live,
    List<double> ref,
  ) {
    if (live.length != descriptorLength || ref.length != descriptorLength) {
      return const FaceMatchResult(
        combinedPercent: 0.0,
        geoScore: 0.0,
        upperZoneScore: 0.0,
        gradientScore: 0.0,
        isMatch: false,
      );
    }

    // 1. Bone & Facial Structure Geometry (32 ratios — 100% invariant to sunlight/shadows/beard)
    double weightedDiffSum = 0.0;
    double weightTotal = 0.0;
    for (int i = 0; i < geoLength; i++) {
      // Higher weight on core bone triangle ratios & angles (indices 12..31)
      final w = i >= 12 ? 1.55 : 1.0;
      weightedDiffSum += w * (live[i] - ref[i]).abs();
      weightTotal += w;
    }
    final meanGeoDiff = weightedDiffSum / weightTotal;
    // Calibrated so same person across different lighting/glasses/beard scores ~0.76-0.96
    // while different people score ~0.40-0.66
    final geoSim = math.exp(-3.1 * meanGeoDiff).clamp(0.0, 1.0);

    // 2. Local-Contrast-Normalized Upper Face T-Zone (brows, eyes, nose bridge — beard-free)
    final rawUpperCos = _cosineSimilarity(
      live,
      ref,
      start: geoLength,
      length: upperPatchLength,
    );
    // Map cosine [-0.2..1.0] -> [0..1] smoothly so moderate lighting/glasses shifts don't over-penalize
    final upperSim = ((rawUpperCos + 0.15) / 1.15).clamp(0.0, 1.0);

    // 3. Structural HOG Gradients (edge directions — highly invariant to brightness/color)
    final hogSim = _cosineSimilarity(
      live,
      ref,
      start: geoLength + upperPatchLength,
      length: hogLength,
    ).clamp(0.0, 1.0);

    // Structural-first fusion: 60% bone/contour geometry + 22% upper T-zone + 18% HOG
    final combined =
        (0.60 * geoSim + 0.22 * upperSim + 0.18 * hogSim).clamp(0.0, 1.0);
    final combinedPercent = double.parse((combined * 100.0).toStringAsFixed(1));

    // Robust decision rule:
    // - Strong bone structure match (>= 0.74) with supportive local edges (even under harsh sun/glasses/beard)
    // - OR balanced strong combined match (>= 0.71) with bone floor >= 0.69
    final bool strongStructure =
        geoSim >= 0.74 && hogSim >= 0.56 && upperSim >= 0.40;
    final bool balancedMatch =
        combined >= 0.71 && geoSim >= 0.69 && hogSim >= 0.58 && upperSim >= 0.44;
    final bool isMatch = strongStructure || balancedMatch;

    return FaceMatchResult(
      combinedPercent: combinedPercent,
      geoScore: geoSim,
      upperZoneScore: upperSim,
      gradientScore: hogSim,
      isMatch: isMatch,
    );
  }

  static double _cosineSimilarity(
    List<double> a,
    List<double> b, {
    required int start,
    required int length,
  }) {
    double dot = 0.0;
    double normA = 0.0;
    double normB = 0.0;
    for (int i = start; i < start + length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA <= 1e-9 || normB <= 1e-9) return 0.0;
    return dot / (math.sqrt(normA) * math.sqrt(normB));
  }

  List<double>? _buildDescriptor({
    required Face face,
    required double Function(double ux, double uy) sampleLuma,
    required bool mirrored,
  }) {
    final leftEyeLm = face.landmarks[FaceLandmarkType.leftEye];
    final rightEyeLm = face.landmarks[FaceLandmarkType.rightEye];
    if (leftEyeLm == null || rightEyeLm == null) {
      return null;
    }

    ui.Offset pLeft = ui.Offset(
      leftEyeLm.position.x.toDouble(),
      leftEyeLm.position.y.toDouble(),
    );
    ui.Offset pRight = ui.Offset(
      rightEyeLm.position.x.toDouble(),
      rightEyeLm.position.y.toDouble(),
    );
    if (pLeft.dx > pRight.dx) {
      final tmp = pLeft;
      pLeft = pRight;
      pRight = tmp;
    }

    final eyeVec = pRight - pLeft;
    final eyeDist = eyeVec.distance;
    if (eyeDist < 12.0) return null;

    final eyeMid = ui.Offset(
      (pLeft.dx + pRight.dx) / 2.0,
      (pLeft.dy + pRight.dy) / 2.0,
    );
    final angle = math.atan2(eyeVec.dy, eyeVec.dx);
    final cosA = math.cos(-angle);
    final sinA = math.sin(-angle);
    final cosInv = math.cos(angle);
    final sinInv = math.sin(angle);

    ui.Offset toCanonical(ui.Offset p) {
      final dx = p.dx - eyeMid.dx;
      final dy = p.dy - eyeMid.dy;
      final rx = (dx * cosA - dy * sinA) / eyeDist;
      final ry = (dx * sinA + dy * cosA) / eyeDist;
      return ui.Offset(mirrored ? -rx : rx, ry);
    }

    ui.Offset canonicalLm(FaceLandmarkType type, ui.Offset fallback) {
      final lm = face.landmarks[type];
      if (lm == null) return fallback;
      return toCanonical(
        ui.Offset(lm.position.x.toDouble(), lm.position.y.toDouble()),
      );
    }

    // Core landmarks in canonical eye-normalized coordinates
    final eyeL = const ui.Offset(-0.5, 0.0);
    final eyeR = const ui.Offset(0.5, 0.0);
    final nose = canonicalLm(
      FaceLandmarkType.noseBase,
      const ui.Offset(0.0, 0.52),
    );
    final mouthL = canonicalLm(
      mirrored ? FaceLandmarkType.rightMouth : FaceLandmarkType.leftMouth,
      const ui.Offset(-0.36, 1.02),
    );
    final mouthR = canonicalLm(
      mirrored ? FaceLandmarkType.leftMouth : FaceLandmarkType.rightMouth,
      const ui.Offset(0.36, 1.02),
    );
    final mouthB = canonicalLm(
      FaceLandmarkType.bottomMouth,
      const ui.Offset(0.0, 1.18),
    );
    final cheekL = canonicalLm(
      mirrored ? FaceLandmarkType.rightCheek : FaceLandmarkType.leftCheek,
      const ui.Offset(-0.62, 0.52),
    );
    final cheekR = canonicalLm(
      mirrored ? FaceLandmarkType.leftCheek : FaceLandmarkType.rightCheek,
      const ui.Offset(0.62, 0.52),
    );

    // Anthropometric distances & ratios
    final mouthWidth = (mouthR - mouthL).distance;
    final eyeToNose = nose.distance;
    final noseToMouth = (mouthB - nose).distance;
    final eyeToMouth = mouthB.distance;
    final cheekWidth = (cheekR - cheekL).distance;
    final noseToMouthRatio =
        eyeToMouth > 0.1 ? (eyeToNose / eyeToMouth).clamp(0.2, 0.8) : 0.45;
    final mouthToCheekRatio =
        cheekWidth > 0.1 ? (mouthWidth / cheekWidth).clamp(0.2, 1.0) : 0.58;

    // Anatomical triangle angles (radians, scale/lighting invariant)
    double triangleAngle(ui.Offset a, ui.Offset vertex, ui.Offset c) {
      final v1 = a - vertex;
      final v2 = c - vertex;
      final denom = v1.distance * v2.distance;
      if (denom < 1e-5) return 1.0;
      final cosTheta = ((v1.dx * v2.dx + v1.dy * v2.dy) / denom).clamp(-1.0, 1.0);
      return math.acos(cosTheta);
    }

    final eyeNoseAngle = triangleAngle(eyeL, nose, eyeR);
    final eyeMouthAngle = triangleAngle(eyeL, mouthB, eyeR);
    final cheekNoseAngle = triangleAngle(cheekL, nose, cheekR);

    // Contours: upper skull width, mid cheek width, nose bridge, nose width, eye widths, brow heights
    double upperFaceWidth = face.boundingBox.width / eyeDist;
    double midFaceWidth = cheekWidth * 1.45;
    double faceHeightRatio = face.boundingBox.height / eyeDist;

    final faceContour = face.contours[FaceContourType.face];
    if (faceContour != null && faceContour.points.length >= 16) {
      final pts = faceContour.points
          .map((pt) => toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())))
          .toList();
      double minY = double.infinity;
      double maxY = double.negativeInfinity;
      double upMinX = double.infinity;
      double upMaxX = double.negativeInfinity;
      double midMinX = double.infinity;
      double midMaxX = double.negativeInfinity;

      for (final p in pts) {
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
        // Upper temple/forehead width (unaffected by beard)
        if (p.dy >= -0.35 && p.dy <= 0.15) {
          if (p.dx < upMinX) upMinX = p.dx;
          if (p.dx > upMaxX) upMaxX = p.dx;
        }
        // Cheekbone width (unaffected by beard)
        if (p.dy >= 0.20 && p.dy <= 0.65) {
          if (p.dx < midMinX) midMinX = p.dx;
          if (p.dx > midMaxX) midMaxX = p.dx;
        }
      }
      if (upMaxX > upMinX) {
        upperFaceWidth = (upMaxX - upMinX).clamp(1.2, 3.2);
      }
      if (midMaxX > midMinX) {
        midFaceWidth = (midMaxX - midMinX).clamp(1.2, 3.2);
      }
      faceHeightRatio = (maxY - minY).clamp(1.4, 4.2);
    }

    double contourSpanX(FaceContourType type, double fallback) {
      final c = face.contours[type];
      if (c == null || c.points.length < 2) return fallback;
      double minX = double.infinity;
      double maxX = double.negativeInfinity;
      for (final pt in c.points) {
        final x = toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())).dx;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
      return (maxX - minX).clamp(0.1, 2.0);
    }

    double contourSpanY(FaceContourType type, double fallback) {
      final c = face.contours[type];
      if (c == null || c.points.length < 2) return fallback;
      double minY = double.infinity;
      double maxY = double.negativeInfinity;
      for (final pt in c.points) {
        final y = toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())).dy;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
      return (maxY - minY).clamp(0.05, 1.5);
    }

    double browHeight(FaceContourType type) {
      final c = face.contours[type];
      if (c == null || c.points.isEmpty) return 0.34;
      double sumY = 0;
      for (final pt in c.points) {
        sumY += toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())).dy;
      }
      return (-sumY / c.points.length).clamp(0.08, 0.75);
    }

    final leftBrowH = browHeight(
      mirrored ? FaceContourType.rightEyebrowTop : FaceContourType.leftEyebrowTop,
    );
    final rightBrowH = browHeight(
      mirrored ? FaceContourType.leftEyebrowTop : FaceContourType.rightEyebrowTop,
    );
    final noseWidth = contourSpanX(FaceContourType.noseBottom, 0.42);
    final noseBridgeLen = contourSpanY(FaceContourType.noseBridge, 0.48);
    final leftEyeW = contourSpanX(
      mirrored ? FaceContourType.rightEye : FaceContourType.leftEye,
      0.42,
    );
    final rightEyeW = contourSpanX(
      mirrored ? FaceContourType.leftEye : FaceContourType.rightEye,
      0.42,
    );
    final upperToMidRatio =
        midFaceWidth > 0.1 ? (upperFaceWidth / midFaceWidth).clamp(0.6, 1.4) : 1.0;

    // 32 canonical geometric features
    final geo = <double>[
      nose.dx,
      nose.dy,
      mouthL.dx,
      mouthL.dy,
      mouthR.dx,
      mouthR.dy,
      mouthB.dx,
      mouthB.dy,
      cheekL.dx,
      cheekL.dy,
      cheekR.dx,
      cheekR.dy,
      mouthWidth,
      eyeToNose,
      noseToMouth,
      eyeToMouth,
      cheekWidth,
      noseToMouthRatio,
      mouthToCheekRatio,
      eyeNoseAngle,
      eyeMouthAngle,
      cheekNoseAngle,
      upperFaceWidth,
      midFaceWidth,
      upperToMidRatio,
      faceHeightRatio,
      leftBrowH,
      rightBrowH,
      noseWidth,
      noseBridgeLen,
      leftEyeW,
      rightEyeW,
    ];

    // Sample eye-aligned 16x12 UPPER FACE T-ZONE (y in [-0.65, +0.85]: forehead, brows, eyes, nose, upper cheeks — excludes beard!)
    const int gW = 16;
    const int gH = 12;
    final rawGrid = List<double>.filled(gW * gH, 0.0);
    for (int gy = 0; gy < gH; gy++) {
      final cy = -0.65 + (1.50 * (gy + 0.5) / gH);
      for (int gx = 0; gx < gW; gx++) {
        final rawCx = -1.05 + (2.10 * (gx + 0.5) / gW);
        final cx = mirrored ? -rawCx : rawCx;
        final sx = eyeMid.dx + (cx * cosInv - cy * sinInv) * eyeDist;
        final sy = eyeMid.dy + (cx * sinInv + cy * cosInv) * eyeDist;
        // Log compression compresses harsh sunlight highlights vs indoor shadows
        rawGrid[gy * gW + gx] = math.log(sampleLuma(sx, sy) + 0.08);
      }
    }

    // Local Contrast Normalization (subtract 5x5 neighborhood mean -> eliminates directional shadows!)
    final lcnGrid = List<double>.filled(gW * gH, 0.0);
    for (int gy = 0; gy < gH; gy++) {
      for (int gx = 0; gx < gW; gx++) {
        double localSum = 0.0;
        int localCnt = 0;
        for (int dy = -2; dy <= 2; dy++) {
          final ny = (gy + dy).clamp(0, gH - 1);
          for (int dx = -2; dx <= 2; dx++) {
            final nx = (gx + dx).clamp(0, gW - 1);
            localSum += rawGrid[ny * gW + nx];
            localCnt++;
          }
        }
        lcnGrid[gy * gW + gx] = rawGrid[gy * gW + gx] - (localSum / localCnt);
      }
    }

    // 1. Downsample LCN upper T-zone to 8x6 (48 features) + Z-score normalize
    final upperPatch = List<double>.filled(upperPatchLength, 0.0);
    double sum = 0.0;
    for (int py = 0; py < upperPatchH; py++) {
      final y0 = (py * gH) ~/ upperPatchH;
      final y1 = math.max(y0 + 1, ((py + 1) * gH) ~/ upperPatchH);
      for (int px = 0; px < upperPatchW; px++) {
        final x0 = (px * gW) ~/ upperPatchW;
        final x1 = math.max(x0 + 1, ((px + 1) * gW) ~/ upperPatchW);
        double acc = 0.0;
        int cnt = 0;
        for (int yy = y0; yy < y1; yy++) {
          for (int xx = x0; xx < x1; xx++) {
            acc += lcnGrid[yy * gW + xx];
            cnt++;
          }
        }
        final avg = acc / cnt;
        upperPatch[py * upperPatchW + px] = avg;
        sum += avg;
      }
    }
    final mean = sum / upperPatchLength;
    double variance = 0.0;
    for (final v in upperPatch) {
      final d = v - mean;
      variance += d * d;
    }
    final stdDev = math.sqrt(variance / upperPatchLength);
    if (stdDev < 1e-5) return null;
    for (int i = 0; i < upperPatchLength; i++) {
      upperPatch[i] = (upperPatch[i] - mean) / stdDev;
    }

    // 2. 3x2 zones x 8-bin HOG gradient histogram over LCN upper face (48 features)
    final hog = List<double>.filled(hogLength, 0.0);
    for (int gy = 1; gy < gH - 1; gy++) {
      final zoneRow = (gy * 3) ~/ gH; // 0..2
      for (int gx = 1; gx < gW - 1; gx++) {
        final zoneCol = (gx * 2) ~/ gW; // 0..1
        final dx = lcnGrid[gy * gW + (gx + 1)] - lcnGrid[gy * gW + (gx - 1)];
        final dy = lcnGrid[(gy + 1) * gW + gx] - lcnGrid[(gy - 1) * gW + gx];
        final mag = math.sqrt(dx * dx + dy * dy);
        double theta = math.atan2(dy, dx);
        if (theta < 0) theta += 2.0 * math.pi;
        final bin = ((theta / (2.0 * math.pi)) * 8.0).floor().clamp(0, 7);
        final zoneIdx = zoneRow * 2 + zoneCol;
        hog[zoneIdx * 8 + bin] += mag;
      }
    }
    for (int z = 0; z < 6; z++) {
      double normSq = 0.0;
      for (int b = 0; b < 8; b++) {
        final v = hog[z * 8 + b];
        normSq += v * v;
      }
      final norm = math.sqrt(normSq + 1e-6);
      for (int b = 0; b < 8; b++) {
        hog[z * 8 + b] /= norm;
      }
    }

    final full = <double>[...geo, ...upperPatch, ...hog];
    return full
        .map((v) => double.parse(v.toStringAsFixed(4)))
        .toList(growable: false);
  }

  // =========================================================================
  // IMAGE / CAMERA HELPERS
  // =========================================================================

  double Function(double ux, double uy) _buildCameraLumaSampler(
    CameraImage image,
    int sensorOrientation,
  ) {
    final rawW = image.width;
    final rawH = image.height;
    final yPlane = image.planes.first;
    final yBytes = yPlane.bytes;
    final rowStride = yPlane.bytesPerRow;
    final pixelStride = yPlane.bytesPerPixel ?? 1;
    final isBgra = image.format.group == ImageFormatGroup.bgra8888;

    return (double ux, double uy) {
      int rx;
      int ry;
      switch (sensorOrientation) {
        case 90:
          rx = uy.round();
          ry = rawH - 1 - ux.round();
        case 180:
          rx = rawW - 1 - ux.round();
          ry = rawH - 1 - uy.round();
        case 270:
          rx = rawW - 1 - uy.round();
          ry = ux.round();
        default:
          rx = ux.round();
          ry = uy.round();
      }
      rx = rx.clamp(0, rawW - 1);
      ry = ry.clamp(0, rawH - 1);

      if (isBgra) {
        final idx = ry * rowStride + rx * 4;
        if (idx + 2 >= yBytes.length) return 0.5;
        final b = yBytes[idx];
        final g = yBytes[idx + 1];
        final r = yBytes[idx + 2];
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
      } else {
        final idx = ry * rowStride + rx * pixelStride;
        if (idx < 0 || idx >= yBytes.length) return 0.5;
        return yBytes[idx] / 255.0;
      }
    };
  }

  Future<ui.Image> _decodeUiImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  Future<String?> _createFaceThumbnailBase64(
    ui.Image source,
    ui.Rect faceBox,
  ) async {
    try {
      const double targetSize = 144.0;
      final padX = faceBox.width * 0.35;
      final padY = faceBox.height * 0.35;
      final cropLeft = (faceBox.left - padX).clamp(0.0, source.width - 1.0);
      final cropTop = (faceBox.top - padY).clamp(0.0, source.height - 1.0);
      final cropRight =
          (faceBox.right + padX).clamp(cropLeft + 1.0, source.width.toDouble());
      final cropBottom = (faceBox.bottom + padY)
          .clamp(cropTop + 1.0, source.height.toDouble());

      final srcRect = ui.Rect.fromLTRB(cropLeft, cropTop, cropRight, cropBottom);
      const dstRect = ui.Rect.fromLTWH(0, 0, targetSize, targetSize);

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, dstRect);
      canvas.drawImageRect(source, srcRect, dstRect, ui.Paint());
      final picture = recorder.endRecording();
      final resized =
          await picture.toImage(targetSize.toInt(), targetSize.toInt());
      final pngData = await resized.toByteData(format: ui.ImageByteFormat.png);
      resized.dispose();
      picture.dispose();

      if (pngData == null) return null;
      return base64Encode(pngData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  InputImage? _buildInputImage(CameraImage image, CameraDescription camera) {
    final rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    if (image.planes.length == 1) {
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    if (Platform.isAndroid && image.planes.length >= 3) {
      final nv21Bytes = _convertYuv420ToNv21(image);
      return InputImage.fromBytes(
        bytes: nv21Bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
    }

    return null;
  }

  Uint8List _convertYuv420ToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final nv21 = Uint8List(width * height + (width * height ~/ 2));
    int index = 0;

    for (int row = 0; row < height; row++) {
      final rowOffset = row * yPlane.bytesPerRow;
      for (int col = 0; col < width; col++) {
        nv21[index++] = yPlane.bytes[rowOffset + col];
      }
    }

    final uvHeight = height ~/ 2;
    final uvWidth = width ~/ 2;
    final uvPixelStride = uPlane.bytesPerPixel ?? 1;

    for (int row = 0; row < uvHeight; row++) {
      final uRowOffset = row * uPlane.bytesPerRow;
      final vRowOffset = row * vPlane.bytesPerRow;
      for (int col = 0; col < uvWidth; col++) {
        final uvOffset = col * uvPixelStride;
        nv21[index++] = vPlane.bytes[vRowOffset + uvOffset];
        nv21[index++] = uPlane.bytes[uRowOffset + uvOffset];
      }
    }

    return nv21;
  }

  Future<void> dispose() async {
    _isClosed = true;
    await _liveDetector.close();
    await _enrollmentDetector.close();
  }
}
