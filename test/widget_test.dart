import 'package:flutter_test/flutter_test.dart';
import 'package:constructcheck/models/empleado_model.dart';
import 'package:constructcheck/models/obra_model.dart';
import 'package:constructcheck/services/face_detection_service.dart';
import 'package:constructcheck/services/local_cache_service.dart';

void main() {
  test('ObraModel default values match Residencial El Marqués', () {
    const obra = ObraModel.defaultObra;
    expect(obra.id, 'obra_01');
    expect(obra.nombre, 'Residencial El Marqués');
    expect(obra.radioMetros, 100.0);
  });

  test('EmpleadoModel computes initials correctly', () {
    const emp = EmpleadoModel(
      id: 'emp_01',
      nombre: 'Carlos Mendoza Ruiz',
      puesto: 'Oficial Albañil',
      cuadrilla: 'Cuadrilla A',
      obraId: 'obra_01',
    );
    expect(emp.iniciales, 'CM');
  });

  test('LocalCacheService SHA-256 PIN hashing is deterministic', () {
    final hash1 = LocalCacheService.hashPin('123456');
    final hash2 = LocalCacheService.hashPin('123456');
    expect(hash1, hash2);
    expect(hash1.length, 64);
    expect(
      hash1,
      '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92',
    );
  });

  test('FaceDetectionService matches same descriptor and rejects different face', () {
    final personA = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => (i % 7 - 3) * 0.25 + 0.1,
    );
    final personASlightlyNoisy = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => personA[i] + ((i % 2 == 0) ? 0.02 : -0.02),
    );
    final personB = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => ((i * 5) % 9 - 4) * 0.35 - 0.15,
    );

    final sameResult = FaceDetectionService.compareDescriptors(
      personASlightlyNoisy,
      personA,
    );
    final diffResult = FaceDetectionService.compareDescriptors(
      personB,
      personA,
    );

    expect(sameResult.isMatch, isTrue);
    expect(sameResult.combinedPercent, greaterThan(85.0));
    expect(diffResult.isMatch, isFalse);
    expect(diffResult.combinedPercent, lessThan(70.0));
  });

  test('Circular3dLivenessTracker approves real 3D circular head motion and rejects tilted flat 2D photo & static photo', () {
    final t0 = DateTime(2026, 12, 15, 16, 0, 0);

    // 1. REAL 3D HUMAN moving head in circles: strong projective nose parallax & cheek asymmetry
    final realTracker = Circular3dLivenessTracker();
    final realCircleSteps = [
      (yaw: 0.0, pitch: 11.0, hNose: 0.50, vNose: 0.38, asym: 0.00), // Top
      (yaw: -14.0, pitch: 2.0, hNose: 0.66, vNose: 0.46, asym: 0.22), // Right
      (yaw: 0.0, pitch: -11.0, hNose: 0.50, vNose: 0.56, asym: 0.00), // Bottom
      (yaw: 14.0, pitch: 0.0, hNose: 0.34, vNose: 0.46, asym: -0.22), // Left
    ];
    bool realConfirmed = false;
    for (int i = 0; i < realCircleSteps.length; i++) {
      final s = realCircleSteps[i];
      final res = realTracker.update(
        trackingId: 10,
        yawDeg: s.yaw,
        pitchDeg: s.pitch,
        horizNoseRatio: s.hNose,
        vertNoseRatio: s.vNose,
        cheekAsymmetry: s.asym,
        leftEyeOpen: 0.88,
        rightEyeOpen: 0.89,
        meshDepthRatio: 0.24,
        nowOverride: t0.add(Duration(seconds: i + 1)),
      );
      realConfirmed = res.confirmed;
    }
    expect(realConfirmed, isTrue);

    // 2. ATTACK A: Flat 2D photo tilted in circles (affine invariance: nose ratios stay ~constant!)
    final tiltedPhotoTracker = Circular3dLivenessTracker();
    final flatCircleSteps = [
      (yaw: 0.0, pitch: 11.0, hNose: 0.50, vNose: 0.46, asym: 0.01),
      (yaw: -14.0, pitch: 0.0, hNose: 0.52, vNose: 0.46, asym: 0.03),
      (yaw: 0.0, pitch: -11.0, hNose: 0.50, vNose: 0.47, asym: 0.01),
      (yaw: 14.0, pitch: 0.0, hNose: 0.48, vNose: 0.46, asym: -0.02),
    ];
    bool flatRejected = false;
    for (int i = 0; i < flatCircleSteps.length; i++) {
      final s = flatCircleSteps[i];
      final res = tiltedPhotoTracker.update(
        trackingId: 20,
        yawDeg: s.yaw,
        pitchDeg: s.pitch,
        horizNoseRatio: s.hNose,
        vertNoseRatio: s.vNose,
        cheekAsymmetry: s.asym,
        leftEyeOpen: 0.90,
        rightEyeOpen: 0.90,
        meshDepthRatio: 0.16,
        nowOverride: t0.add(Duration(seconds: i + 1)),
      );
      expect(res.confirmed, isFalse);
      flatRejected = res.rejectedSpoof;
    }
    expect(flatRejected, isTrue);

    // 3. ATTACK B: Static photo held still for 13 seconds -> locks as rejected spoof!
    final staticTracker = Circular3dLivenessTracker();
    bool staticRejected = false;
    for (int sec = 0; sec <= 13; sec++) {
      final res = staticTracker.update(
        trackingId: 30,
        yawDeg: 1.0,
        pitchDeg: 0.5,
        horizNoseRatio: 0.50,
        vertNoseRatio: 0.46,
        cheekAsymmetry: 0.01,
        leftEyeOpen: 0.92,
        rightEyeOpen: 0.91,
        meshDepthRatio: 0.18,
        nowOverride: t0.add(Duration(seconds: sec)),
      );
      expect(res.confirmed, isFalse);
      staticRejected = res.rejectedSpoof;
    }
    expect(staticRejected, isTrue);
  });
}
