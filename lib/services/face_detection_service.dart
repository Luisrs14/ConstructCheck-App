import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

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
  circularChallenge, // Active Face-ID style "Mueve el rostro en círculos"
  liveConfirmed, // Real 3D circular parallax confirmed -> evaluate 1:1 identity
  spoofRejected, // Final fixed verdict: flat 2D photo / no real 3D parallax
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
  final CircleProgressState circleProgress;
  final List<ui.Offset> normalizedMeshPoints;
  final LivenessPhase phase;
  final double verificationProgress; // 0.0..1.0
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
    this.spoofReason,
    this.circleProgress = const CircleProgressState(),
    this.normalizedMeshPoints = const [],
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
    statusMessage: 'Alinea tu rostro dentro del óvalo y muévelo en círculos',
  );
}

/// Face-ID Style Circular 3D Projective Anti-Spoofing Tracker (v5):
///
/// How it mathematically defeats BOTH static photos AND tilted/waved photos:
/// 1. User smoothly moves head in a circle covering all 4 quadrants:
///    Left (yaw), Right (yaw), Up (pitch), Down (pitch).
/// 2. Projective Invariance Theorem (3D Head vs. Flat 2D Plane):
///    - On a FLAT 2D PHOTO tilted by angle theta, all collinear distances scale by
///      cos(theta), so ratios cancel out:
///        R_h = (noseX - leftEyeX) / (rightEyeX - leftEyeX)  ≈ CONSTANT!
///        R_v = (noseY - eyeMidY) / (mouthY - eyeMidY)       ≈ CONSTANT!
///      And the outer face boundary stays symmetric around the nose.
///    - On a REAL 3D HUMAN HEAD, the nose tip protrudes along +Z in front of the
///      eyes and cheeks. Rotating in yaw/pitch adds +Z*sin(theta) to the nose
///      projection, causing LARGE non-linear parallax shifts in R_h, R_v, AND
///      left-vs-right cheek foreshortening asymmetry!
/// 3. Timeout Spoof Verdict:
///    - If a face remains present for >= 12 seconds without completing real 3D
///      circular rotation, locks to `LivenessPhase.spoofRejected`.
///    - If all 4 quadrants are triggered by tilting a flat photo, the projective
///      3D parallax test fails and locks immediately to `LivenessPhase.spoofRejected`.
class Circular3dLivenessTracker {
  static const int _maxChallengeSeconds = 12;

  int? _activeTrackingId;
  DateTime? _sessionStartedAt;
  DateTime? _lastSeenAt;

  bool _topDone = false;
  bool _rightDone = false;
  bool _bottomDone = false;
  bool _leftDone = false;

  // Projective 3D parallax accumulators across the circular rotation
  double _minHorizNoseRatio = double.infinity;
  double _maxHorizNoseRatio = double.negativeInfinity;
  double _minVertNoseRatio = double.infinity;
  double _maxVertNoseRatio = double.negativeInfinity;
  double _minCheekAsym = double.infinity;
  double _maxCheekAsym = double.negativeInfinity;
  double _minYaw = double.infinity;
  double _maxYaw = double.negativeInfinity;
  double _minPitch = double.infinity;
  double _maxPitch = double.negativeInfinity;
  double _maxMeshDepth = 0.0;

  // Natural eye/blink bonus observation
  double _minEyeOpen = 1.0;
  double _maxEyeOpen = 0.0;

  bool _confirmed3d = false;
  bool _rejectedSpoof = false;
  String? _rejectionReason;

  bool get isConfirmed => _confirmed3d;
  bool get isRejected => _rejectedSpoof;

  CircleProgressState get progressState => CircleProgressState(
        topDone: _topDone,
        rightDone: _rightDone,
        bottomDone: _bottomDone,
        leftDone: _leftDone,
      );

  void reset() {
    _activeTrackingId = null;
    _sessionStartedAt = null;
    _lastSeenAt = null;
    _topDone = false;
    _rightDone = false;
    _bottomDone = false;
    _leftDone = false;
    _minHorizNoseRatio = double.infinity;
    _maxHorizNoseRatio = double.negativeInfinity;
    _minVertNoseRatio = double.infinity;
    _maxVertNoseRatio = double.negativeInfinity;
    _minCheekAsym = double.infinity;
    _maxCheekAsym = double.negativeInfinity;
    _minYaw = double.infinity;
    _maxYaw = double.negativeInfinity;
    _minPitch = double.infinity;
    _maxPitch = double.negativeInfinity;
    _maxMeshDepth = 0.0;
    _minEyeOpen = 1.0;
    _maxEyeOpen = 0.0;
    _confirmed3d = false;
    _rejectedSpoof = false;
    _rejectionReason = null;
  }

  ({
    LivenessPhase phase,
    bool confirmed,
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
    required double? leftEyeOpen,
    required double? rightEyeOpen,
    double meshDepthRatio = 0.0,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();

    // Keep final verdict locked until explicit user "Reintentar" reset()!
    if (_confirmed3d) {
      return (
        phase: LivenessPhase.liveConfirmed,
        confirmed: true,
        rejectedSpoof: false,
        rejectionReason: null,
        circle: progressState,
        progress: 1.0,
      );
    }
    if (_rejectedSpoof) {
      return (
        phase: LivenessPhase.spoofRejected,
        confirmed: false,
        rejectedSpoof: true,
        rejectionReason: _rejectionReason,
        circle: progressState,
        progress: progressState.fraction,
      );
    }

    // Reset if face disappeared > 2.0s or swapped to a different trackingId mid-challenge
    final timedOut = _lastSeenAt != null &&
        now.difference(_lastSeenAt!).inMilliseconds > 2000;
    final idChanged = _activeTrackingId != null &&
        trackingId != null &&
        trackingId != _activeTrackingId;
    if (timedOut || idChanged) {
      reset();
    }

    _activeTrackingId = trackingId ?? _activeTrackingId;
    _sessionStartedAt ??= now;
    _lastSeenAt = now;

    // Update 4-quadrant circular head rotation progress
    // Thresholds tuned for comfortable natural head circle (like Apple Face ID)
    if (pitchDeg >= 7.5) _topDone = true;
    if (pitchDeg <= -7.5) _bottomDone = true;
    if (yawDeg >= 10.5) _leftDone = true;
    if (yawDeg <= -10.5) _rightDone = true;

    // Accumulate projective 3D parallax signals
    if (yawDeg < _minYaw) _minYaw = yawDeg;
    if (yawDeg > _maxYaw) _maxYaw = yawDeg;
    if (pitchDeg < _minPitch) _minPitch = pitchDeg;
    if (pitchDeg > _maxPitch) _maxPitch = pitchDeg;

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

    if (leftEyeOpen != null && rightEyeOpen != null) {
      final avgEye = (leftEyeOpen + rightEyeOpen) / 2.0;
      if (avgEye < _minEyeOpen) _minEyeOpen = avgEye;
      if (avgEye > _maxEyeOpen) _maxEyeOpen = avgEye;
    }

    final circle = progressState;

    // Once all 4 quadrants of the circular motion are completed -> run 3D Projective Verdict!
    if (circle.allCompleted) {
      final horizRange = _maxHorizNoseRatio.isFinite && _minHorizNoseRatio.isFinite
          ? (_maxHorizNoseRatio - _minHorizNoseRatio).abs()
          : 0.0;
      final vertRange = _maxVertNoseRatio.isFinite && _minVertNoseRatio.isFinite
          ? (_maxVertNoseRatio - _minVertNoseRatio).abs()
          : 0.0;
      final cheekRange = _maxCheekAsym.isFinite && _minCheekAsym.isFinite
          ? (_maxCheekAsym - _minCheekAsym).abs()
          : 0.0;
      final yawSpan =
          _maxYaw.isFinite && _minYaw.isFinite ? (_maxYaw - _minYaw).abs() : 0.0;
      final pitchSpan = _maxPitch.isFinite && _minPitch.isFinite
          ? (_maxPitch - _minPitch).abs()
          : 0.0;

      // Real 3D head parallax check:
      // On a tilted 2D photo, horizRange & vertRange stay near zero (affine invariance!).
      // On a real 3D head rotating >=21 deg yaw and >=15 deg pitch, the protruding nose
      // produces unmistakable horizontal parallax (>=0.18), vertical parallax (>=0.09),
      // and cheek foreshortening asymmetry (>=0.14).
      final bool real3dHorizontal = horizRange >= 0.18 && yawSpan >= 21.0;
      final bool real3dVertical = vertRange >= 0.09 && pitchSpan >= 15.0;
      final bool real3dCheekForeshortening = cheekRange >= 0.14;
      final bool validMeshDepth = _maxMeshDepth == 0.0 || _maxMeshDepth >= 0.13;

      if (real3dHorizontal &&
          real3dVertical &&
          real3dCheekForeshortening &&
          validMeshDepth) {
        _confirmed3d = true;
        return (
          phase: LivenessPhase.liveConfirmed,
          confirmed: true,
          rejectedSpoof: false,
          rejectionReason: null,
          circle: circle,
          progress: 1.0,
        );
      } else {
        // All 4 angles were faked by tilting a flat 2D image -> lock REJECTED!
        _rejectedSpoof = true;
        _rejectionReason =
            'Se detectó una superficie plana 2D (fotografía o pantalla) sin relieve 3D real al rotar.';
        return (
          phase: LivenessPhase.spoofRejected,
          confirmed: false,
          rejectedSpoof: true,
          rejectionReason: _rejectionReason,
          circle: circle,
          progress: circle.fraction,
        );
      }
    }

    // If a face sits in front of the camera >= 12 seconds without completing the 3D circle
    // (classic static photo held in front of camera) -> lock REJECTED!
    final elapsedSec = now.difference(_sessionStartedAt!).inSeconds;
    if (elapsedSec >= _maxChallengeSeconds && circle.completedCount < 4) {
      _rejectedSpoof = true;
      _rejectionReason =
          'No se detectó movimiento 3D real en círculos (posible fotografía fija o pantalla).';
      return (
        phase: LivenessPhase.spoofRejected,
        confirmed: false,
        rejectedSpoof: true,
        rejectionReason: _rejectionReason,
        circle: circle,
        progress: circle.fraction,
      );
    }

    return (
      phase: LivenessPhase.circularChallenge,
      confirmed: false,
      rejectedSpoof: false,
      rejectionReason: null,
      circle: circle,
      progress: circle.fraction * 0.9,
    );
  }
}

/// Structural v2 Face Recognition + 468-Point 3D Mesh + Face-ID Circular 3D Parallax Engine
class FaceDetectionService {
  static const int geoLength = 32;
  static const int upperPatchW = 8;
  static const int upperPatchH = 6;
  static const int upperPatchLength = upperPatchW * upperPatchH;
  static const int hogLength = 48;
  static const int descriptorLength = geoLength + upperPatchLength + hogLength;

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

  final Circular3dLivenessTracker _circleTracker = Circular3dLivenessTracker();
  bool _isClosed = false;
  int _meshFrameCounter = 0;
  double _lastMeshDepthRatio = 0.0;
  List<ui.Offset> _lastNormalizedMeshPoints = const [];

  void resetLivenessChallenge() {
    _circleTracker.reset();
    _lastMeshDepthRatio = 0.0;
    _lastNormalizedMeshPoints = const [];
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
  // LIVE SCANNER: Face-ID Circular 3D Parallax + 468-pt 3D Mesh + 1:1 Match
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
        hasReferenceProfile: hasRef,
        statusMessage: 'Ajustando formato de cámara...',
      );
    }

    try {
      final faces = await _liveDetector.processImage(inputImage);
      if (faces.isEmpty) {
        _lastNormalizedMeshPoints = const [];
        return FaceAnalysisResult(
          faceDetected: false,
          circleProgress: _circleTracker.progressState,
          hasReferenceProfile: hasRef,
          statusMessage: 'Alinea tu rostro en el óvalo y muévelo en círculos',
        );
      }

      if (faces.length > 1) {
        resetLivenessChallenge();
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

      final rotated90 =
          camera.sensorOrientation == 90 || camera.sensorOrientation == 270;
      final uprightW = (rotated90 ? image.height : image.width).toDouble();
      final uprightH = (rotated90 ? image.width : image.height).toDouble();

      // Run 468-point 3D Face Mesh every 2nd frame for 3D Z prominence & HUD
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
      final leftEye = face.leftEyeOpenProbability;
      final rightEye = face.rightEyeOpenProbability;
      final smiling = face.smilingProbability;
      final yawRaw = face.headEulerAngleY ?? 0.0;
      final pitchRaw = face.headEulerAngleX ?? 0.0;

      // Compute projective 3D parallax invariants (nose position vs eyes/cheeks/mouth)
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
          // Ratio of nose X relative to left-right eye span:
          // Constant on a tilted flat 2D photo, shifts strongly on a 3D protruding nose!
          horizNoseRatio = (noseLm.position.x - lx) / eyeSpanX;
        }

        if (bottomMouthLm != null) {
          final eyeMidY =
              (leftEyeLm.position.y + rightEyeLm.position.y) / 2.0;
          final eyeToMouthY = (bottomMouthLm.position.y - eyeMidY).abs();
          if (eyeToMouthY > 12.0) {
            // Vertical projective ratio: cancels cos(pitch) on a 2D photo, shifts on 3D nose!
            vertNoseRatio = (noseLm.position.y - eyeMidY) / eyeToMouthY;
          }
        }
      }

      if (leftCheekLm != null && rightCheekLm != null && noseLm != null) {
        final dL = (noseLm.position.x - leftCheekLm.position.x).abs();
        final dR = (rightCheekLm.position.x - noseLm.position.x).abs();
        final total = dL + dR;
        if (total > 12.0) {
          // Cheek foreshortening asymmetry (0 when frontal, shifts left/right in real 3D)
          cheekAsym = (dL - dR) / total;
        }
      } else if (noseLm != null && face.boundingBox.width > 20) {
        final dL = (noseLm.position.x - face.boundingBox.left).abs();
        final dR = (face.boundingBox.right - noseLm.position.x).abs();
        cheekAsym = (dL - dR) / face.boundingBox.width;
      }

      final challenge = _circleTracker.update(
        trackingId: face.trackingId,
        yawDeg: yawRaw,
        pitchDeg: pitchRaw,
        horizNoseRatio: horizNoseRatio,
        vertNoseRatio: vertNoseRatio,
        cheekAsymmetry: cheekAsym,
        leftEyeOpen: leftEye,
        rightEyeOpen: rightEye,
        meshDepthRatio: _lastMeshDepthRatio,
      );

      // SPOOF DETECTED (locked verdict -> UI freezes and shows "Reintentar")
      if (challenge.rejectedSpoof) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          suspectedStaticSpoof: true,
          spoofReason: challenge.rejectionReason,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.spoofRejected,
          verificationProgress: challenge.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage: 'FOTOGRAFÍA O SUPERFICIE PLANA DETECTADA',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // PHASE 1 STILL RUNNING: Guide circular motion ("Mueve el rostro en círculos")
      if (!challenge.confirmed) {
        final done = challenge.circle.completedCount;
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: 0.0,
          livenessPassed: false,
          passiveAntiSpoofPassed: false,
          suspectedStaticSpoof: false,
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.circularChallenge,
          verificationProgress: challenge.progress,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          matchPercent: 0.0,
          statusMessage:
              'Mueve el rostro lentamente en círculos ($done/4 completado)',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // PHASE 2: Real 3D circle confirmed!
      // STRICT SECURITY RULE: Never approve an employee who has NO enrolled facial profile!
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
              'Este perfil no tiene mapeo facial de 4 ángulos registrado. Enrólalo primero en Capataz o Admin.',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // Ask user to look straight briefly for crisp 1:1 facial matching
      if (yawRaw.abs() > 22 || pitchRaw.abs() > 20) {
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
          verificationProgress: 0.94,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: '¡Círculo 3D completo! Ahora mira de frente un instante',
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
          circleProgress: challenge.circle,
          normalizedMeshPoints: _lastNormalizedMeshPoints,
          phase: LivenessPhase.liveConfirmed,
          verificationProgress: 0.95,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: 'Mira de frente al centro para confirmar identidad...',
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

      // CROSS-PROFILE ANTI-CONFUSION GUARD:
      // Even if someone's face is enrolled under ANOTHER employee profile,
      // it MUST NEVER unlock the currently selected profile!
      bool matchedAnotherProfileBetter = false;
      final otherValid = (otherEmployeesTemplates ?? const [])
          .where((t) => t.length == descriptorLength);
      double bestOtherPercent = 0.0;
      for (final otherRef in otherValid) {
        if (normalDesc != null) {
          final r = compareDescriptors(normalDesc, otherRef);
          if (r.combinedPercent > bestOtherPercent) {
            bestOtherPercent = r.combinedPercent;
          }
        }
        if (mirroredDesc != null) {
          final r = compareDescriptors(mirroredDesc, otherRef);
          if (r.combinedPercent > bestOtherPercent) {
            bestOtherPercent = r.combinedPercent;
          }
        }
      }
      if (bestOtherPercent >= 68.0 &&
          bestOtherPercent >= match.combinedPercent - 4.0) {
        matchedAnotherProfileBetter = true;
      }

      final bool strictlyMatched = match.isMatch && !matchedAnotherProfileBetter;
      final statusMsg = strictlyMatched
          ? 'Identidad verificada • ${match.combinedPercent.toStringAsFixed(1)}%'
          : matchedAnotherProfileBetter
              ? 'Este rostro corresponde a otro perfil registrado, no al seleccionado.'
              : 'El rostro no coincide con el perfil seleccionado (${match.combinedPercent.toStringAsFixed(1)}%).';

      return FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: match.combinedPercent,
        livenessPassed: true,
        passiveAntiSpoofPassed: true,
        suspectedStaticSpoof: false,
        circleProgress: challenge.circle,
        normalizedMeshPoints: _lastNormalizedMeshPoints,
        phase: LivenessPhase.liveConfirmed,
        verificationProgress: 1.0,
        hasReferenceProfile: true,
        identityMatched: strictlyMatched,
        matchPercent: match.combinedPercent,
        statusMessage: statusMsg,
        leftEyeOpenProb: leftEye,
        rightEyeOpenProb: rightEye,
        smilingProb: smiling,
      );
    } catch (_) {
      return FaceAnalysisResult(
        faceDetected: false,
        circleProgress: _circleTracker.progressState,
        hasReferenceProfile: hasRef,
        statusMessage: 'Analizando movimiento 3D...',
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
  // STRUCTURAL v2 DESCRIPTOR COMPARISON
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
      final w = i >= 12 ? 1.65 : 1.0;
      weightedDiffSum += w * (live[i] - ref[i]).abs();
      weightTotal += w;
    }
    final meanGeoDiff = weightedDiffSum / weightTotal;
    // Sharper exponential decay (-5.2) separates two distinct human faces reliably
    final geoSim = math.exp(-5.2 * meanGeoDiff).clamp(0.0, 1.0);

    // Raw uninflated cosine similarity on local-contrast-normalized upper face T-zone
    final upperSim = _cosineSimilarity(
      live,
      ref,
      start: geoLength,
      length: upperPatchLength,
    ).clamp(0.0, 1.0);

    // Oriented edge gradient cosine similarity (HOG)
    final hogSim = _cosineSimilarity(
      live,
      ref,
      start: geoLength + upperPatchLength,
      length: hogLength,
    ).clamp(0.0, 1.0);

    final combined =
        (0.45 * geoSim + 0.35 * upperSim + 0.20 * hogSim).clamp(0.0, 1.0);
    final combinedPercent = double.parse((combined * 100.0).toStringAsFixed(1));

    // Strict joint biometric verification gates (blocks impersonation by another person)
    final bool isMatch = geoSim >= 0.72 &&
        upperSim >= 0.50 &&
        hogSim >= 0.68 &&
        combined >= 0.74;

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
    await _meshDetector.close();
    await _enrollmentDetector.close();
  }
}
