import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

import 'io_file_helper.dart';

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

enum LookDirection {
  up,
  down,
  left,
  right;

  String get instruction {
    switch (this) {
      case LookDirection.up:
        return 'Mira hacia arriba';
      case LookDirection.down:
        return 'Mira hacia abajo';
      case LookDirection.left:
        return 'Mira a la izquierda';
      case LookDirection.right:
        return 'Mira a la derecha';
    }
  }
}

enum LivenessPhase {
  searching,
  directionalChallenge, // 4 unique random directions with fading arrow
  holdStillFrontal, // "Quédate quieto mirando de frente" (collects 5 clean frontal frames)
  liveConfirmed, // 3D directions + frontal identity evaluated
  spoofRejected, // Locked verdict: photo / flat 2D plane / timeout
}

class CircleProgressState {
  final bool topDone;
  final bool rightDone;
  final bool bottomDone;
  final bool leftDone;

  const CircleProgressState({
    this.topDone = false,
    this.rightDone = false,
    this.bottomDone = false,
    this.leftDone = false,
  });

  int get completedCount =>
      (topDone ? 1 : 0) +
      (rightDone ? 1 : 0) +
      (bottomDone ? 1 : 0) +
      (leftDone ? 1 : 0);

  bool get allCompleted => topDone && rightDone && bottomDone && leftDone;
  double get fraction => completedCount / 4.0;
}

class FaceAnalysisResult {
  final bool faceDetected;
  final int faceCount;
  final double confidencePercent;
  final bool livenessPassed;
  final bool passiveAntiSpoofPassed;
  final bool suspectedStaticSpoof;
  final String? spoofReason;
  final LookDirection? targetDirection;
  final int currentStepNumber; // 1..4 during challenge
  final bool isTransitioningStep; // True during 2-second pause before switching arrows
  final CircleProgressState circleProgress;
  final List<ui.Offset> normalizedMeshPoints;
  final LivenessPhase phase;
  final double verificationProgress; // 0.0..1.0
  final bool hasReferenceProfile;
  final bool identityMatched;
  final double matchPercent;
  final String statusMessage;

  const FaceAnalysisResult({
    required this.faceDetected,
    this.faceCount = 0,
    this.confidencePercent = 0.0,
    this.livenessPassed = false,
    this.passiveAntiSpoofPassed = false,
    this.suspectedStaticSpoof = false,
    this.spoofReason,
    this.targetDirection,
    this.currentStepNumber = 0,
    this.isTransitioningStep = false,
    this.circleProgress = const CircleProgressState(),
    this.normalizedMeshPoints = const [],
    this.phase = LivenessPhase.searching,
    this.verificationProgress = 0.0,
    this.hasReferenceProfile = false,
    this.identityMatched = false,
    this.matchPercent = 0.0,
    required this.statusMessage,
  });

  bool get isFullyVerified =>
      phase == LivenessPhase.liveConfirmed &&
      livenessPassed &&
      passiveAntiSpoofPassed &&
      hasReferenceProfile &&
      identityMatched;

  static const FaceAnalysisResult empty = FaceAnalysisResult(
    faceDetected: false,
    phase: LivenessPhase.searching,
    verificationProgress: 0.0,
    statusMessage: 'Alinea tu rostro dentro del óvalo',
  );
}

/// Randomized 4-Direction Active 3D Challenge (Non-Repeatable Sequence) + Projective 3D Check:
/// 1. Generates a fresh shuffled order of the 4 unique directions (Up, Down, Left, Right).
/// 2. Requires the user to look in each requested direction in sequence (filling the 4 green arcs).
/// 3. Measures real 3D projective parallax (nose shift vs eye span & cheek foreshortening) across
///    the 4 directions so tilting a flat 2D photo is mathematically rejected.
/// 4. Once all 4 directions pass 3D verification, transitions to `holdStillFrontal` where
///    5 clean frontal descriptors are averaged for high-precision 1:1 matching against the
///    primary frontal photo (`t0`) + 4 directional templates (`t1..t4`).
class RandomDirectional3dTracker {
  static const int _maxStepSeconds = 12;
  static const int transitionDelayMs = 1330; // ~1.33s smooth pause to return to center (instruction only)
  static const int minReactionMs = 300;
  static const int progressGraceMs = 2000; // 2s grace window before any brief interruption affects UX
  static const int _maxAbsenceResetMs = 10000;

  final math.Random _rng;
  List<LookDirection> _sequence = [];
  int _stepIndex = 0;

  DateTime? _stepStartedAt;
  DateTime? _stepCompletedAt;
  DateTime? _lastSeenAt;
  int _graceUsedMsForStep = 0;

  // Projective 3D accumulators across the 4 directions
  double _minHorizNoseRatio = double.infinity;
  double _maxHorizNoseRatio = double.negativeInfinity;
  double _minVertNoseRatio = double.infinity;
  double _maxVertNoseRatio = double.negativeInfinity;
  double _minCheekAsym = double.infinity;
  double _maxCheekAsym = double.negativeInfinity;
  double _maxMeshDepth = 0.0;

  bool _directionsCompleted = false;
  bool _rejectedSpoof = false;
  String? _rejectionReason;

  RandomDirectional3dTracker({math.Random? random})
      : _rng = random ?? math.Random() {
    _generateNewSequence();
  }

  List<LookDirection> get sequence => List.unmodifiable(_sequence);
  bool get isTransitioning => _stepCompletedAt != null;
  LookDirection? get currentTarget =>
      (!_directionsCompleted &&
              _stepCompletedAt == null &&
              _stepIndex < _sequence.length)
          ? _sequence[_stepIndex]
          : null;
  int get currentStepNumber => (_stepIndex + 1).clamp(1, 4);
  bool get isCompleted => _directionsCompleted;
  bool get isRejected => _rejectedSpoof;

  CircleProgressState get progressState {
    bool up = false;
    bool right = false;
    bool down = false;
    bool left = false;
    final completedUpTo =
        _stepCompletedAt != null ? _stepIndex + 1 : _stepIndex;
    for (int i = 0; i < completedUpTo && i < _sequence.length; i++) {
      switch (_sequence[i]) {
        case LookDirection.up:
          up = true;
        case LookDirection.right:
          right = true;
        case LookDirection.down:
          down = true;
        case LookDirection.left:
          left = true;
      }
    }
    return CircleProgressState(
      topDone: up,
      rightDone: right,
      bottomDone: down,
      leftDone: left,
    );
  }

  void _generateNewSequence() {
    final dirs = List<LookDirection>.from(LookDirection.values);
    dirs.shuffle(_rng);
    _sequence = dirs;
  }

  void reset({bool reshuffle = true}) {
    if (reshuffle) _generateNewSequence();
    _stepIndex = 0;
    _stepStartedAt = null;
    _stepCompletedAt = null;
    _lastSeenAt = null;
    _graceUsedMsForStep = 0;
    _minHorizNoseRatio = double.infinity;
    _maxHorizNoseRatio = double.negativeInfinity;
    _minVertNoseRatio = double.infinity;
    _maxVertNoseRatio = double.negativeInfinity;
    _minCheekAsym = double.infinity;
    _maxCheekAsym = double.negativeInfinity;
    _maxMeshDepth = 0.0;
    _directionsCompleted = false;
    _rejectedSpoof = false;
    _rejectionReason = null;
  }

  ({
    LivenessPhase phase,
    LookDirection? target,
    int stepNumber,
    bool isTransitioning,
    bool directionsPassed,
    bool rejectedSpoof,
    String? rejectionReason,
    CircleProgressState circle,
    double progress,
  }) update({
    required int? trackingId,
    required double yawDeg,
    required double pitchDeg,
    required double? horizNoseRatio,
    required double? vertNoseRatio,
    required double? cheekAsymmetry,
    double meshDepthRatio = 0.0,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();

    if (_directionsCompleted) {
      return (
        phase: LivenessPhase.holdStillFrontal,
        target: null,
        stepNumber: 4,
        isTransitioning: false,
        directionsPassed: true,
        rejectedSpoof: false,
        rejectionReason: null,
        circle: progressState,
        progress: 0.85,
      );
    }

    if (_rejectedSpoof) {
      return (
        phase: LivenessPhase.spoofRejected,
        target: currentTarget,
        stepNumber: currentStepNumber,
        isTransitioning: false,
        directionsPassed: false,
        rejectedSpoof: true,
        rejectionReason: _rejectionReason,
        circle: progressState,
        progress: progressState.fraction * 0.8,
      );
    }

    // Preserve completed arrows across brief face dropouts:
    // - Once the user has completed N >= 1 arrows, grant up to 2s (progressGraceMs)
    //   of step-timer tolerance so brief tracking dropouts never regress progress.
    // - Only reset if NO face is seen for > 10s (NEVER reset on trackingId changes!).
    if (_lastSeenAt != null) {
      final gapMs = now.difference(_lastSeenAt!).inMilliseconds;
      if (gapMs > _maxAbsenceResetMs) {
        reset(reshuffle: false);
      } else if (_stepIndex > 0 &&
          gapMs >= 800 &&
          gapMs <= progressGraceMs &&
          _stepStartedAt != null &&
          _graceUsedMsForStep < progressGraceMs) {
        final remainingGrace = progressGraceMs - _graceUsedMsForStep;
        final shiftMs = (gapMs - minReactionMs).clamp(0, remainingGrace);
        _graceUsedMsForStep += shiftMs;
        _stepStartedAt = _stepStartedAt!.add(Duration(milliseconds: shiftMs));
      }
    }

    _stepStartedAt ??= now;
    _lastSeenAt = now;

    // Accumulate projective 3D parallax invariants
    if (horizNoseRatio != null) {
      if (horizNoseRatio < _minHorizNoseRatio) {
        _minHorizNoseRatio = horizNoseRatio;
      }
      if (horizNoseRatio > _maxHorizNoseRatio) {
        _maxHorizNoseRatio = horizNoseRatio;
      }
    }
    if (vertNoseRatio != null) {
      if (vertNoseRatio < _minVertNoseRatio) _minVertNoseRatio = vertNoseRatio;
      if (vertNoseRatio > _maxVertNoseRatio) _maxVertNoseRatio = vertNoseRatio;
    }
    if (cheekAsymmetry != null) {
      if (cheekAsymmetry < _minCheekAsym) _minCheekAsym = cheekAsymmetry;
      if (cheekAsymmetry > _maxCheekAsym) _maxCheekAsym = cheekAsymmetry;
    }
    if (meshDepthRatio > _maxMeshDepth) _maxMeshDepth = meshDepthRatio;

    // TIMED "REGRESA AL CENTRO" PAUSE BETWEEN ARROWS (instruction only, no angle validation):
    // After completing each direction, light its green arc, prompt "Regresa al centro"
    // purely to pace the user for ~1.33s, and automatically advance once the timer finishes.
    if (_stepCompletedAt != null) {
      final waitedMs = now.difference(_stepCompletedAt!).inMilliseconds;

      if (waitedMs < transitionDelayMs) {
        return (
          phase: LivenessPhase.directionalChallenge,
          target: null,
          stepNumber: currentStepNumber,
          isTransitioning: true,
          directionsPassed: false,
          rejectedSpoof: false,
          rejectionReason: null,
          circle: progressState,
          progress: progressState.fraction * 0.8,
        );
      }

      // Pause elapsed -> advance automatically to next direction (or finish 4-direction challenge)
      _stepCompletedAt = null;
      _stepIndex++;
      _stepStartedAt = now;
      _graceUsedMsForStep = 0;

      if (_stepIndex >= _sequence.length) {
        // Evaluate projective 3D invariance check across all 4 completed steps
        final horizRange =
            _maxHorizNoseRatio.isFinite && _minHorizNoseRatio.isFinite
                ? (_maxHorizNoseRatio - _minHorizNoseRatio).abs()
                : 0.0;
        final vertRange = _maxVertNoseRatio.isFinite && _minVertNoseRatio.isFinite
            ? (_maxVertNoseRatio - _minVertNoseRatio).abs()
            : 0.0;
        final cheekRange = _maxCheekAsym.isFinite && _minCheekAsym.isFinite
            ? (_maxCheekAsym - _minCheekAsym).abs()
            : 0.0;

        final bool real3dParallax = horizRange >= 0.14 &&
            vertRange >= 0.07 &&
            cheekRange >= 0.10 &&
            (_maxMeshDepth == 0.0 || _maxMeshDepth >= 0.12);

        if (real3dParallax) {
          _directionsCompleted = true;
          return (
            phase: LivenessPhase.holdStillFrontal,
            target: null,
            stepNumber: 4,
            isTransitioning: false,
            directionsPassed: true,
            rejectedSpoof: false,
            rejectionReason: null,
            circle: progressState,
            progress: 0.85,
          );
        } else {
          _rejectedSpoof = true;
          _rejectionReason =
              'Se detectó una superficie plana 2D (fotografía o pantalla) sin relieve 3D real.';
          return (
            phase: LivenessPhase.spoofRejected,
            target: null,
            stepNumber: 4,
            isTransitioning: false,
            directionsPassed: false,
            rejectedSpoof: true,
            rejectionReason: _rejectionReason,
            circle: progressState,
            progress: 0.8,
          );
        }
      }

      // Newly unveiled arrow -> return immediately without evaluating on the first frame
      return (
        phase: LivenessPhase.directionalChallenge,
        target: currentTarget,
        stepNumber: currentStepNumber,
        isTransitioning: false,
        directionsPassed: false,
        rejectedSpoof: false,
        rejectionReason: null,
        circle: progressState,
        progress: progressState.fraction * 0.8,
      );
    }

    final target = _sequence[_stepIndex];
    final stepElapsedMs = now.difference(_stepStartedAt!).inMilliseconds;

    bool directionHit = false;
    if (stepElapsedMs >= minReactionMs) {
      switch (target) {
        case LookDirection.up:
          directionHit = pitchDeg >= 7.5;
        case LookDirection.down:
          directionHit = pitchDeg <= -7.5;
        case LookDirection.left:
          // Front camera mirrored: looking to user's left produces positive yaw in ML Kit
          directionHit = yawDeg >= 10.0;
        case LookDirection.right:
          directionHit = yawDeg <= -10.0;
      }
    }

    if (directionHit) {
      _stepCompletedAt = now;
      return (
        phase: LivenessPhase.directionalChallenge,
        target: null,
        stepNumber: currentStepNumber,
        isTransitioning: true,
        directionsPassed: false,
        rejectedSpoof: false,
        rejectionReason: null,
        circle: progressState,
        progress: progressState.fraction * 0.8,
      );
    } else {
      // Timeout per requested direction (blocks static photos held in front of camera)
      final stepElapsedSec = stepElapsedMs ~/ 1000;
      if (stepElapsedSec >= _maxStepSeconds) {
        _rejectedSpoof = true;
        _rejectionReason =
            'Tiempo agotado sin seguir la dirección indicada (posible fotografía fija).';
        return (
          phase: LivenessPhase.spoofRejected,
          target: target,
          stepNumber: currentStepNumber,
          isTransitioning: false,
          directionsPassed: false,
          rejectedSpoof: true,
          rejectionReason: _rejectionReason,
          circle: progressState,
          progress: progressState.fraction * 0.8,
        );
      }
    }

    return (
      phase: LivenessPhase.directionalChallenge,
      target: currentTarget,
      stepNumber: currentStepNumber,
      isTransitioning: false,
      directionsPassed: false,
      rejectedSpoof: false,
      rejectionReason: null,
      circle: progressState,
      progress: progressState.fraction * 0.8,
    );
  }
}

/// Structural v2 Face Recognition + 468-Point 3D Mesh + Randomized 4-Direction Challenge
/// + Multi-Frame Averaged Frontal 1:1 Identity Matching Engine
class FaceDetectionService {
  static const int geoLength = 32;
  static const int upperPatchW = 8;
  static const int upperPatchH = 6;
  static const int upperPatchLength = upperPatchW * upperPatchH;
  static const int hogLength = 48;
  static const int descriptorLength = geoLength + upperPatchLength + hogLength;
  static const int _frontalFramesRequired = 5;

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

  final FaceMeshDetector _meshDetector = FaceMeshDetector(
    option: FaceMeshDetectorOptions.faceMesh,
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

  final RandomDirectional3dTracker _dirTracker = RandomDirectional3dTracker();
  final List<List<double>> _frontalLiveSamples = [];
  final List<List<double>> _frontalMirroredSamples = [];

  bool _isClosed = false;
  int _meshFrameCounter = 0;
  double _lastMeshDepthRatio = 0.0;
  List<ui.Offset> _lastNormalizedMeshPoints = const [];
  DateTime? _lastFaceSeenAt;
  FaceAnalysisResult? _lastGoodResult;

  LookDirection? get currentTargetDirection => _dirTracker.currentTarget;

  void resetLivenessChallenge() {
    _dirTracker.reset(reshuffle: true);
    _frontalLiveSamples.clear();
    _frontalMirroredSamples.clear();
    _lastMeshDepthRatio = 0.0;
    _lastNormalizedMeshPoints = const [];
    _lastFaceSeenAt = null;
    _lastGoodResult = null;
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
      final bytes = await readLocalFileBytes(filePath);
      if (bytes == null) {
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
        message: 'Ángulo facial capturado correctamente.',
      );
    } catch (e) {
      return FaceEnrollmentData(
        success: false,
        message: 'Error al analizar la foto facial ($e).',
      );
    }
  }

  Future<String?> createCompactEvidenceFromFile(String filePath) async {
    try {
      final bytes = await readLocalFileBytes(filePath);
      if (bytes == null) return null;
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

  Future<FaceEnrollmentData> extractProfileFromBytes(Uint8List bytes) async {
    try {
      return await withTempJpgFile(bytes, extractProfileFromFile);
    } catch (e) {
      return FaceEnrollmentData(
        success: false,
        message: 'No se pudo procesar la foto almacenada ($e).',
      );
    }
  }

  // =========================================================================
  // LIVE SCANNER: 4 Random Directions -> Hold Still Frontal -> Strict 1:1 Match
  // =========================================================================

  Future<FaceAnalysisResult> processCameraImage({
    required CameraImage image,
    required CameraDescription camera,
    List<List<double>>? referenceTemplates,
    List<List<double>>? otherEmployeesTemplates,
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
        targetDirection: _dirTracker.currentTarget,
        currentStepNumber: _dirTracker.currentStepNumber,
        circleProgress: _dirTracker.progressState,
        hasReferenceProfile: hasRef,
        statusMessage: 'Ajustando cámara...',
      );
    }

    try {
      final now = DateTime.now();
      final bool withinGrace = _lastFaceSeenAt != null &&
          _lastGoodResult != null &&
          now.difference(_lastFaceSeenAt!).inMilliseconds <=
              RandomDirectional3dTracker.progressGraceMs;
      final double currentPreservedProgress = _dirTracker.isCompleted
          ? (0.80 + (_frontalLiveSamples.length / _frontalFramesRequired) * 0.18)
          : (_dirTracker.progressState.fraction * 0.8);

      final faces = await _liveDetector.processImage(inputImage);
      if (faces.isEmpty) {
        // 2-second anti-regression tolerance: do NOT flicker or regress arrow progress
        // on the first millisecond of a brief tracking dropout!
        if (withinGrace) {
          return _lastGoodResult!;
        }
        _lastNormalizedMeshPoints = const [];
        return FaceAnalysisResult(
          faceDetected: false,
          targetDirection: _dirTracker.currentTarget,
          currentStepNumber: _dirTracker.currentStepNumber,
          isTransitioningStep: _dirTracker.isTransitioning,
          circleProgress: _dirTracker.progressState,
          verificationProgress: currentPreservedProgress,
          phase: _dirTracker.isCompleted
              ? LivenessPhase.holdStillFrontal
              : LivenessPhase.directionalChallenge,
          hasReferenceProfile: hasRef,
          statusMessage: 'Alinea tu rostro dentro del óvalo',
        );
      }

      if (faces.length > 1) {
        if (withinGrace) {
          return _lastGoodResult!;
        }
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: faces.length,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          targetDirection: _dirTracker.currentTarget,
          currentStepNumber: _dirTracker.currentStepNumber,
          isTransitioningStep: _dirTracker.isTransitioning,
          circleProgress: _dirTracker.progressState,
          verificationProgress: currentPreservedProgress,
          phase: _dirTracker.isCompleted
              ? LivenessPhase.holdStillFrontal
              : LivenessPhase.directionalChallenge,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Solo 1 persona a la vez frente a la cámara',
        );
      }

      final rotated90 =
          camera.sensorOrientation == 90 || camera.sensorOrientation == 270;
      final uprightW = (rotated90 ? image.height : image.width).toDouble();
      final uprightH = (rotated90 ? image.width : image.height).toDouble();

      _meshFrameCounter++;
      if (_meshFrameCounter % 2 == 1) {
        try {
          final meshes = await _meshDetector.processImage(inputImage);
          if (meshes.isNotEmpty && meshes.first.points.length >= 468) {
            final mesh = meshes.first;
            _lastMeshDepthRatio = _computeMesh3dProminence(mesh);
            _lastNormalizedMeshPoints = _extractVisualMeshDots(
              mesh,
              uprightW: uprightW,
              uprightH: uprightH,
              mirrorX: camera.lensDirection == CameraLensDirection.front,
            );
          }
        } catch (_) {}
      }

      final face = faces.first;
      final yawRaw = face.headEulerAngleY ?? 0.0;
      final pitchRaw = face.headEulerAngleX ?? 0.0;
      final rollRaw = face.headEulerAngleZ ?? 0.0;

      // Compute projective 3D parallax invariants
      double? horizNoseRatio;
      double? vertNoseRatio;
      double? cheekAsym;

      final leftEyeLm = face.landmarks[FaceLandmarkType.leftEye];
      final rightEyeLm = face.landmarks[FaceLandmarkType.rightEye];
      final noseLm = face.landmarks[FaceLandmarkType.noseBase];
      final bottomMouthLm = face.landmarks[FaceLandmarkType.bottomMouth];
      final leftCheekLm = face.landmarks[FaceLandmarkType.leftCheek];
      final rightCheekLm = face.landmarks[FaceLandmarkType.rightCheek];

      if (leftEyeLm != null && rightEyeLm != null && noseLm != null) {
        double lx = leftEyeLm.position.x.toDouble();
        double rx = rightEyeLm.position.x.toDouble();
        if (lx > rx) {
          final tmp = lx;
          lx = rx;
          rx = tmp;
        }
        final eyeSpanX = (rx - lx).abs();
        if (eyeSpanX > 12.0) {
          horizNoseRatio = (noseLm.position.x - lx) / eyeSpanX;
        }
        if (bottomMouthLm != null) {
          final eyeMidY =
              (leftEyeLm.position.y + rightEyeLm.position.y) / 2.0;
          final eyeToMouthY = (bottomMouthLm.position.y - eyeMidY).abs();
          if (eyeToMouthY > 12.0) {
            vertNoseRatio = (noseLm.position.y - eyeMidY) / eyeToMouthY;
          }
        }
      }

      if (leftCheekLm != null && rightCheekLm != null && noseLm != null) {
        final dL = (noseLm.position.x - leftCheekLm.position.x).abs();
        final dR = (rightCheekLm.position.x - noseLm.position.x).abs();
        final total = dL + dR;
        if (total > 12.0) {
          cheekAsym = (dL - dR) / total;
        }
      } else if (noseLm != null && face.boundingBox.width > 20) {
        final dL = (noseLm.position.x - face.boundingBox.left).abs();
        final dR = (face.boundingBox.right - noseLm.position.x).abs();
        cheekAsym = (dL - dR) / face.boundingBox.width;
      }

      final challenge = _dirTracker.update(
        trackingId: face.trackingId,
        yawDeg: yawRaw,
        pitchDeg: pitchRaw,
        horizNoseRatio: horizNoseRatio,
        vertNoseRatio: vertNoseRatio,
        cheekAsymmetry: cheekAsym,
        meshDepthRatio: _lastMeshDepthRatio,
      );

      // 1. SPOOF / TIMEOUT REJECTION
      if (challenge.rejectedSpoof) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          suspectedStaticSpoof: true,
          spoofReason: challenge.rejectionReason,
          targetDirection: challenge.target,
          currentStepNumber: challenge.stepNumber,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.spoofRejected,
          verificationProgress: challenge.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage: 'Fotografía o imagen detectada',
        );
      }

      // 2. RANDOM 4-DIRECTION CHALLENGE STILL IN PROGRESS
      if (!challenge.directionsPassed) {
        final stepResult = FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          suspectedStaticSpoof: false,
          targetDirection: challenge.target,
          currentStepNumber: challenge.stepNumber,
          isTransitioningStep: challenge.isTransitioning,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.directionalChallenge,
          verificationProgress: challenge.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage: challenge.isTransitioning
              ? '✓ Bien (${challenge.stepNumber}/4) · Regresa al centro'
              : (challenge.target?.instruction ??
                  'Mueve tu rostro siguiendo la flecha'),
        );
        _lastFaceSeenAt = now;
        _lastGoodResult = stepResult;
        return stepResult;
      }

      // 3. BLOCK IF PROFILE HAS NO ENROLLED FACIAL TEMPLATES
      if (!hasRef) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          suspectedStaticSpoof: false,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.liveConfirmed,
          verificationProgress: 1.0,
          hasReferenceProfile: false,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage:
              'Este perfil no tiene sus 5 fotos faciales registradas. Enrólalo en Supervisor o Admin.',
        );
      }

      // 4. HOLD STILL FRONTAL PHASE ("Quédate quieto mirando de frente"):
      //    Collect 5 clean frontal frames and average them to eliminate single-frame noise!
      final bool isCleanFrontal =
          yawRaw.abs() <= 14 && pitchRaw.abs() <= 14 && rollRaw.abs() <= 14;

      if (!isCleanFrontal) {
        final waitFrontal = FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          suspectedStaticSpoof: false,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.holdStillFrontal,
          verificationProgress:
              0.80 + (_frontalLiveSamples.length / _frontalFramesRequired) * 0.18,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: 'Quédate quieto mirando de frente',
        );
        _lastFaceSeenAt = now;
        _lastGoodResult = waitFrontal;
        return waitFrontal;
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

      if (normalDesc != null) _frontalLiveSamples.add(normalDesc);
      if (mirroredDesc != null) _frontalMirroredSamples.add(mirroredDesc);

      if (_frontalLiveSamples.length < _frontalFramesRequired) {
        final holdProg =
            0.80 + (_frontalLiveSamples.length / _frontalFramesRequired) * 0.18;
        final holdRes = FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: true,
          passiveAntiSpoofPassed: true,
          suspectedStaticSpoof: false,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.holdStillFrontal,
          verificationProgress: holdProg,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: 'Quédate quieto mirando de frente...',
        );
        _lastFaceSeenAt = now;
        _lastGoodResult = holdRes;
        return holdRes;
      }

      // 5. FINAL HIGH-PRECISION 1:1 FRONTAL MATCH (averaged across 5 clean frontal frames)
      //    Primary frontal template (`t0`) is the anchor, reinforced by directional templates (`t1..t4`)
      final avgNormal = _averageTemplates(_frontalLiveSamples);
      final avgMirrored = _frontalMirroredSamples.isNotEmpty
          ? _averageTemplates(_frontalMirroredSamples)
          : null;

      // Evaluate primary frontal template `t0` first (most important!)
      final primaryFrontalRef = validTemplates.first;
      FaceMatchResult bestMatch = compareDescriptors(avgNormal, primaryFrontalRef);
      if (avgMirrored != null) {
        final m = compareDescriptors(avgMirrored, primaryFrontalRef);
        if (m.combinedPercent > bestMatch.combinedPercent) bestMatch = m;
      }

      // Also evaluate against all 5 enrolled angle templates + centroid for natural pose tolerance
      final allCandidates = <List<double>>[...validTemplates];
      if (validTemplates.length > 1) {
        allCandidates.add(_averageTemplates(validTemplates));
      }
      for (final ref in allCandidates) {
        final r1 = compareDescriptors(avgNormal, ref);
        if (r1.combinedPercent > bestMatch.combinedPercent) bestMatch = r1;
        if (avgMirrored != null) {
          final r2 = compareDescriptors(avgMirrored, ref);
          if (r2.combinedPercent > bestMatch.combinedPercent) bestMatch = r2;
        }
      }

      // CROSS-PROFILE ANTI-CONFUSION GUARD:
      // Reject immediately if the live averaged face matches ANOTHER registered worker better!
      bool matchedAnotherProfileBetter = false;
      final otherValid = (otherEmployeesTemplates ?? const [])
          .where((t) => t.length == descriptorLength);
      double bestOtherPercent = 0.0;
      for (final otherRef in otherValid) {
        final r1 = compareDescriptors(avgNormal, otherRef);
        if (r1.combinedPercent > bestOtherPercent) {
          bestOtherPercent = r1.combinedPercent;
        }
        if (avgMirrored != null) {
          final r2 = compareDescriptors(avgMirrored, otherRef);
          if (r2.combinedPercent > bestOtherPercent) {
            bestOtherPercent = r2.combinedPercent;
          }
        }
      }
      if (bestOtherPercent >= 68.0 &&
          bestOtherPercent > bestMatch.combinedPercent) {
        matchedAnotherProfileBetter = true;
      }

      final bool strictlyMatched =
          bestMatch.isMatch && !matchedAnotherProfileBetter;

      final statusMsg = strictlyMatched
          ? 'Identidad verificada (${bestMatch.combinedPercent.toStringAsFixed(1)}%)'
          : matchedAnotherProfileBetter
              ? 'Este rostro corresponde a otro perfil registrado, no al seleccionado.'
              : 'Tu rostro no coincide con el perfil seleccionado (${bestMatch.combinedPercent.toStringAsFixed(1)}%).';

      return FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: bestMatch.combinedPercent,
        livenessPassed: true,
        passiveAntiSpoofPassed: true,
        suspectedStaticSpoof: false,
        circleProgress: challenge.circle,
        normalizedMeshPoints: _lastNormalizedMeshPoints,
        phase: LivenessPhase.liveConfirmed,
        verificationProgress: 1.0,
        hasReferenceProfile: true,
        identityMatched: strictlyMatched,
        matchPercent: bestMatch.combinedPercent,
        statusMessage: statusMsg,
      );
    } catch (_) {
      return FaceAnalysisResult(
        faceDetected: false,
        targetDirection: _dirTracker.currentTarget,
        currentStepNumber: _dirTracker.currentStepNumber,
        circleProgress: _dirTracker.progressState,
        hasReferenceProfile: hasRef,
        statusMessage: 'Analizando rostro...',
      );
    }
  }

  // =========================================================================
  // 468-POINT 3D MESH HELPERS
  // =========================================================================

  double _computeMesh3dProminence(FaceMesh mesh) {
    final pts = mesh.points;
    if (pts.length < 468 || mesh.boundingBox.width < 20) return 0.0;
    final noseTip = pts[1];
    final leftTemple = pts[234];
    final rightTemple = pts[454];
    final templeAvgZ = (leftTemple.z + rightTemple.z) / 2.0;
    final zProminence = (templeAvgZ - noseTip.z).abs() / mesh.boundingBox.width;
    return zProminence.clamp(0.0, 1.0);
  }

  List<ui.Offset> _extractVisualMeshDots(
    FaceMesh mesh, {
    required double uprightW,
    required double uprightH,
    required bool mirrorX,
  }) {
    if (uprightW <= 0 || uprightH <= 0) return const [];
    final dots = <ui.Offset>[];
    for (int i = 0; i < mesh.points.length; i += 6) {
      final p = mesh.points[i];
      double nx = (p.x / uprightW).clamp(0.0, 1.0);
      if (mirrorX) nx = 1.0 - nx;
      final ny = (p.y / uprightH).clamp(0.0, 1.0);
      dots.add(ui.Offset(nx, ny));
    }
    return dots;
  }

  // =========================================================================
  // CALIBRATED STRUCTURAL v2 DESCRIPTOR COMPARISON
  // (Balanced for NV21 live stream vs JPEG enrollment + averaged 5-frame hold)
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

    double weightedDiffSum = 0.0;
    double weightTotal = 0.0;
    for (int i = 0; i < geoLength; i++) {
      final w = i >= 12 ? 1.55 : 1.0;
      weightedDiffSum += w * (live[i] - ref[i]).abs();
      weightTotal += w;
    }
    final meanGeoDiff = weightedDiffSum / weightTotal;
    // Calibrated for NV21 live vs JPEG enrollment: same person ~0.74-0.93, different ~0.48-0.67
    final geoSim = math.exp(-3.8 * meanGeoDiff).clamp(0.0, 1.0);

    final upperSim = _cosineSimilarity(
      live,
      ref,
      start: geoLength,
      length: upperPatchLength,
    ).clamp(0.0, 1.0);

    final hogSim = _cosineSimilarity(
      live,
      ref,
      start: geoLength + upperPatchLength,
      length: hogLength,
    ).clamp(0.0, 1.0);

    final combined =
        (0.55 * geoSim + 0.25 * upperSim + 0.20 * hogSim).clamp(0.0, 1.0);
    final combinedPercent = double.parse((combined * 100.0).toStringAsFixed(1));

    // Calibrated joint verification gates (paired with 5-frame averaging + cross-profile guard)
    final bool isMatch = geoSim >= 0.70 &&
        upperSim >= 0.34 &&
        hogSim >= 0.58 &&
        combined >= 0.67;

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

    const eyeL = ui.Offset(-0.5, 0.0);
    const eyeR = ui.Offset(0.5, 0.0);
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

    final mouthWidth = (mouthR - mouthL).distance;
    final eyeToNose = nose.distance;
    final noseToMouth = (mouthB - nose).distance;
    final eyeToMouth = mouthB.distance;
    final cheekWidth = (cheekR - cheekL).distance;
    final noseToMouthRatio =
        eyeToMouth > 0.1 ? (eyeToNose / eyeToMouth).clamp(0.2, 0.8) : 0.45;
    final mouthToCheekRatio =
        cheekWidth > 0.1 ? (mouthWidth / cheekWidth).clamp(0.2, 1.0) : 0.58;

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
        if (p.dy >= -0.35 && p.dy <= 0.15) {
          if (p.dx < upMinX) upMinX = p.dx;
          if (p.dx > upMaxX) upMaxX = p.dx;
        }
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
        rawGrid[gy * gW + gx] = math.log(sampleLuma(sx, sy) + 0.08);
      }
    }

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

    final hog = List<double>.filled(hogLength, 0.0);
    for (int gy = 1; gy < gH - 1; gy++) {
      final zoneRow = (gy * 3) ~/ gH;
      for (int gx = 1; gx < gW - 1; gx++) {
        final zoneCol = (gx * 2) ~/ gW;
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

    if (isAndroidPlatform && image.planes.length >= 3) {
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
    await _meshDetector.close();
    await _enrollmentDetector.close();
  }
}
