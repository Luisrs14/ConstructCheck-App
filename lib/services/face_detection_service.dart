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
  final double appearanceScore;
  final double gradientScore;
  final bool isMatch;

  const FaceMatchResult({
    required this.combinedPercent,
    required this.geoScore,
    required this.appearanceScore,
    required this.gradientScore,
    required this.isMatch,
  });
}

class FaceAnalysisResult {
  final bool faceDetected;
  final int faceCount;
  final double confidencePercent;
  final bool livenessPassed;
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
    this.hasReferenceProfile = false,
    this.identityMatched = false,
    this.matchPercent = 0.0,
    required this.statusMessage,
    this.leftEyeOpenProb,
    this.rightEyeOpenProb,
    this.smilingProb,
  });

  bool get isFullyVerified =>
      livenessPassed && (!hasReferenceProfile || identityMatched);

  static const FaceAnalysisResult empty = FaceAnalysisResult(
    faceDetected: false,
    statusMessage: 'Alinea tu rostro dentro del marco ovalado',
  );
}

class FaceDetectionService {
  static const int geoLength = 22;
  static const int patchGridSize = 10; // 10x10 = 100
  static const int patchLength = patchGridSize * patchGridSize;
  static const int hogLength = 48; // 6 zones x 8 orientation bins
  static const int descriptorLength = geoLength + patchLength + hogLength;

  final FaceDetector _liveDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      enableContours: true,
      enableTracking: true,
      minFaceSize: 0.18,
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

  bool _isClosed = false;

  // =========================================================================
  // ENROLLMENT: Extract facial descriptor + compact face thumbnail from file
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
              'No se detectó ningún rostro claro en la fotografía. Intenta de frente con buena luz.',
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
              'No se detectaron ojos y rasgos faciales con claridad. Mira de frente a la cámara.',
        );
      }

      return FaceEnrollmentData(
        success: true,
        descriptor: descriptor,
        thumbnailBase64: thumbBase64,
        message: 'Perfil biométrico facial enrolado correctamente.',
      );
    } catch (e) {
      return FaceEnrollmentData(
        success: false,
        message: 'Error al analizar la foto facial ($e).',
      );
    }
  }

  /// Extracts a biometric descriptor from already-saved `fotoBase64` bytes
  /// (useful to upgrade legacy profiles that only had a saved photo).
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
  // LIVE SCANNER: Liveness + 1:1 Identity Verification against reference profile
  // =========================================================================

  Future<FaceAnalysisResult> processCameraImage({
    required CameraImage image,
    required CameraDescription camera,
    List<double>? referenceDescriptor,
  }) async {
    if (_isClosed) return FaceAnalysisResult.empty;

    final hasRef = referenceDescriptor != null &&
        referenceDescriptor.length == descriptorLength;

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
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: faces.length,
          confidencePercent: 25.0,
          livenessPassed: false,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Se detectaron varios rostros. Solo 1 persona a la vez.',
        );
      }

      final face = faces.first;
      final leftEye = face.leftEyeOpenProbability;
      final rightEye = face.rightEyeOpenProbability;
      final smiling = face.smilingProbability;
      final yaw = (face.headEulerAngleY ?? 0).abs();
      final roll = (face.headEulerAngleZ ?? 0).abs();

      // 1. Passive Liveness & Alignment Check
      double livenessScore = 58.0;
      final eyesAvailable = leftEye != null && rightEye != null;
      final avgEyeOpen = eyesAvailable ? ((leftEye + rightEye) / 2.0) : 0.75;
      livenessScore += avgEyeOpen * 22.0;

      if (yaw < 14 && roll < 14) {
        livenessScore += 12.0;
      } else if (yaw < 22 && roll < 22) {
        livenessScore += 6.0;
      }

      if (smiling != null) {
        livenessScore += (smiling > 0.25 ? 7.5 : 4.5);
      } else {
        livenessScore += 4.0;
      }

      final clampedLiveness = livenessScore.clamp(0.0, 99.4);
      final eyesOpenEnough = !eyesAvailable || avgEyeOpen >= 0.45;
      final frontalEnough = yaw <= 20 && roll <= 20;
      final livenessPassed =
          eyesOpenEnough && frontalEnough && clampedLiveness >= 75.0;

      if (!frontalEnough) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: double.parse(clampedLiveness.toStringAsFixed(1)),
          livenessPassed: false,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Mira de frente a la cámara',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      if (!eyesOpenEnough) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: double.parse(clampedLiveness.toStringAsFixed(1)),
          livenessPassed: false,
          hasReferenceProfile: hasRef,
          identityMatched: false,
          statusMessage: 'Mantén los ojos abiertos para prueba de vida',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // 2. If employee has NO reference biometric profile yet
      if (!hasRef) {
        return FaceAnalysisResult(
          faceDetected: true,
          faceCount: 1,
          confidencePercent: double.parse(clampedLiveness.toStringAsFixed(1)),
          livenessPassed: livenessPassed,
          hasReferenceProfile: false,
          identityMatched: true,
          matchPercent: double.parse(clampedLiveness.toStringAsFixed(1)),
          statusMessage: livenessPassed
              ? 'Prueba de vida OK (sin foto biométrica enrolada)'
              : 'Acércate al marco ovalado',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      // 3. 1:1 Identity Matching against stored reference descriptor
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
          livenessPassed: livenessPassed,
          hasReferenceProfile: true,
          identityMatched: false,
          statusMessage: 'Centra tu rostro para verificar identidad...',
          leftEyeOpenProb: leftEye,
          rightEyeOpenProb: rightEye,
          smilingProb: smiling,
        );
      }

      FaceMatchResult? bestMatch;
      if (normalDesc != null) {
        bestMatch = compareDescriptors(normalDesc, referenceDescriptor);
      }
      if (mirroredDesc != null) {
        final m = compareDescriptors(mirroredDesc, referenceDescriptor);
        if (bestMatch == null || m.combinedPercent > bestMatch.combinedPercent) {
          bestMatch = m;
        }
      }

      final match = bestMatch!;
      final verified = livenessPassed && match.isMatch;
      final statusMsg = verified
          ? 'Identidad verificada • Coincidencia ${match.combinedPercent.toStringAsFixed(1)}%'
          : 'ROSTRO NO COINCIDE con el perfil (${match.combinedPercent.toStringAsFixed(1)}%)';

      return FaceAnalysisResult(
        faceDetected: true,
        faceCount: 1,
        confidencePercent: match.combinedPercent,
        livenessPassed: livenessPassed,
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
        statusMessage: 'Analizando imagen facial...',
      );
    }
  }

  // =========================================================================
  // BIOMETRIC DESCRIPTOR EXTRACTION & COMPARISON
  // =========================================================================

  static FaceMatchResult compareDescriptors(
    List<double> live,
    List<double> ref,
  ) {
    if (live.length != descriptorLength || ref.length != descriptorLength) {
      return const FaceMatchResult(
        combinedPercent: 0.0,
        geoScore: 0.0,
        appearanceScore: 0.0,
        gradientScore: 0.0,
        isMatch: false,
      );
    }

    // 1. Canonical Anthropometric Geometry Similarity (weighted L1 RBF)
    double weightedDiffSum = 0.0;
    double weightTotal = 0.0;
    for (int i = 0; i < geoLength; i++) {
      // Give slightly higher weight to inter-feature ratios (indices 12..21)
      final w = i >= 12 ? 1.45 : 1.0;
      weightedDiffSum += w * (live[i] - ref[i]).abs();
      weightTotal += w;
    }
    final meanGeoDiff = weightedDiffSum / weightTotal;
    final geoSim = math.exp(-3.4 * meanGeoDiff).clamp(0.0, 1.0);

    // 2. Illumination-Invariant Eye-Aligned Patch Cosine Similarity
    final patchCos = _cosineSimilarity(
      live,
      ref,
      start: geoLength,
      length: patchLength,
    ).clamp(0.0, 1.0);

    // 3. Structural HOG Gradient Cosine Similarity
    final hogCos = _cosineSimilarity(
      live,
      ref,
      start: geoLength + patchLength,
      length: hogLength,
    ).clamp(0.0, 1.0);

    final combined =
        (0.42 * geoSim + 0.38 * patchCos + 0.20 * hogCos).clamp(0.0, 1.0);
    final combinedPercent = double.parse((combined * 100.0).toStringAsFixed(1));

    // Strict multi-gate verification: must pass geometry, appearance AND gradient floors
    final isMatch =
        geoSim >= 0.70 && patchCos >= 0.56 && hogCos >= 0.66 && combined >= 0.72;

    return FaceMatchResult(
      combinedPercent: combinedPercent,
      geoScore: geoSim,
      appearanceScore: patchCos,
      gradientScore: hogCos,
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

    // Ensure eyeA is anatomically on the smaller-X side in upright image coords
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

    // Swap left/right landmarks cleanly if mirrored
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

    // Face contour proportions (jaw width, face aspect ratio, eyebrow heights)
    double faceWidthRatio = face.boundingBox.width / eyeDist;
    double faceHeightRatio = face.boundingBox.height / eyeDist;
    double jawToMidRatio = 0.80;

    final faceContour = face.contours[FaceContourType.face];
    if (faceContour != null && faceContour.points.length >= 16) {
      final pts = faceContour.points
          .map((pt) => toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())))
          .toList();
      double minX = double.infinity;
      double maxX = double.negativeInfinity;
      double minY = double.infinity;
      double maxY = double.negativeInfinity;
      double midMinX = double.infinity;
      double midMaxX = double.negativeInfinity;
      double jawMinX = double.infinity;
      double jawMaxX = double.negativeInfinity;

      for (final p in pts) {
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
        if (p.dy >= 0.25 && p.dy <= 0.70) {
          if (p.dx < midMinX) midMinX = p.dx;
          if (p.dx > midMaxX) midMaxX = p.dx;
        }
        if (p.dy >= 0.85 && p.dy <= 1.35) {
          if (p.dx < jawMinX) jawMinX = p.dx;
          if (p.dx > jawMaxX) jawMaxX = p.dx;
        }
      }
      faceWidthRatio = (maxX - minX).clamp(1.2, 3.5);
      faceHeightRatio = (maxY - minY).clamp(1.4, 4.2);
      if (midMaxX > midMinX && jawMaxX > jawMinX) {
        jawToMidRatio = ((jawMaxX - jawMinX) / (midMaxX - midMinX)).clamp(0.4, 1.2);
      }
    }

    double browHeight(FaceContourType type) {
      final contour = face.contours[type];
      if (contour == null || contour.points.isEmpty) return 0.34;
      double sumY = 0;
      for (final pt in contour.points) {
        sumY += toCanonical(ui.Offset(pt.x.toDouble(), pt.y.toDouble())).dy;
      }
      return (-sumY / contour.points.length).clamp(0.08, 0.75);
    }

    final leftBrowH = browHeight(
      mirrored
          ? FaceContourType.rightEyebrowTop
          : FaceContourType.leftEyebrowTop,
    );
    final rightBrowH = browHeight(
      mirrored
          ? FaceContourType.leftEyebrowTop
          : FaceContourType.rightEyebrowTop,
    );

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
      faceWidthRatio,
      faceHeightRatio,
      jawToMidRatio,
      leftBrowH,
      rightBrowH,
    ];

    // Sample eye-aligned 16x16 face patch (strictly anchored to eye midpoint & eyeDist)
    const int gridN = 16;
    final grid = List<double>.filled(gridN * gridN, 0.0);
    for (int gy = 0; gy < gridN; gy++) {
      final cy = -0.70 + (2.25 * (gy + 0.5) / gridN);
      for (int gx = 0; gx < gridN; gx++) {
        final rawCx = -1.10 + (2.20 * (gx + 0.5) / gridN);
        final cx = mirrored ? -rawCx : rawCx;
        final sx = eyeMid.dx + (cx * cosInv - cy * sinInv) * eyeDist;
        final sy = eyeMid.dy + (cx * sinInv + cy * cosInv) * eyeDist;
        grid[gy * gridN + gx] = sampleLuma(sx, sy);
      }
    }

    // 1. 10x10 Z-score normalized appearance patch (100 features)
    final patch = List<double>.filled(patchLength, 0.0);
    double sum = 0.0;
    for (int py = 0; py < patchGridSize; py++) {
      final y0 = (py * gridN) ~/ patchGridSize;
      final y1 = math.max(y0 + 1, ((py + 1) * gridN) ~/ patchGridSize);
      for (int px = 0; px < patchGridSize; px++) {
        final x0 = (px * gridN) ~/ patchGridSize;
        final x1 = math.max(x0 + 1, ((px + 1) * gridN) ~/ patchGridSize);
        double acc = 0.0;
        int cnt = 0;
        for (int yy = y0; yy < y1; yy++) {
          for (int xx = x0; xx < x1; xx++) {
            acc += grid[yy * gridN + xx];
            cnt++;
          }
        }
        final avg = acc / cnt;
        patch[py * patchGridSize + px] = avg;
        sum += avg;
      }
    }
    final mean = sum / patchLength;
    double variance = 0.0;
    for (final v in patch) {
      final d = v - mean;
      variance += d * d;
    }
    final stdDev = math.sqrt(variance / patchLength);
    if (stdDev < 1e-4) return null;
    for (int i = 0; i < patchLength; i++) {
      patch[i] = (patch[i] - mean) / stdDev;
    }

    // 2. 3x2 zones x 8-bin HOG gradient histogram (48 features)
    final hog = List<double>.filled(hogLength, 0.0);
    for (int gy = 1; gy < gridN - 1; gy++) {
      final zoneRow = (gy * 3) ~/ gridN; // 0..2
      for (int gx = 1; gx < gridN - 1; gx++) {
        final zoneCol = (gx * 2) ~/ gridN; // 0..1
        final dx = grid[gy * gridN + (gx + 1)] - grid[gy * gridN + (gx - 1)];
        final dy = grid[(gy + 1) * gridN + gx] - grid[(gy - 1) * gridN + gx];
        final mag = math.sqrt(dx * dx + dy * dy);
        double theta = math.atan2(dy, dx);
        if (theta < 0) theta += 2.0 * math.pi;
        final bin = ((theta / (2.0 * math.pi)) * 8.0).floor().clamp(0, 7);
        final zoneIdx = zoneRow * 2 + zoneCol;
        hog[zoneIdx * 8 + bin] += mag;
      }
    }
    // L2 normalize each 8-bin zone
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

    // Round to 4 decimals for compact Firestore JSON storage
    final full = <double>[...geo, ...patch, ...hog];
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
