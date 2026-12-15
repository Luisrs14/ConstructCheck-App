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

  test('PassiveLivenessTracker rejects static photo and approves natural blink', () {
    final tracker = PassiveLivenessTracker();

    // Simulate 25 frames of a static printed photo (constant eye-open & smile)
    bool lastConfirmed = false;
    bool lastSuspected = false;
    for (int i = 0; i < 25; i++) {
      final res = tracker.update(
        trackingId: 101,
        leftEyeOpen: 0.92,
        rightEyeOpen: 0.91,
        smiling: 0.12,
        yawDeg: 1.5,
        pitchDeg: 0.5,
        canonicalNoseX: 0.01,
        canonicalMouthRatio: 0.65,
      );
      lastConfirmed = res.confirmed;
      lastSuspected = res.suspectedStatic;
    }
    expect(lastConfirmed, isFalse);
    expect(lastSuspected, isTrue);

    // Now simulate a real living person performing an involuntary natural blink
    tracker.reset();
    final eyeSequence = [0.91, 0.88, 0.22, 0.18, 0.85, 0.90];
    bool liveConfirmed = false;
    for (final eye in eyeSequence) {
      final res = tracker.update(
        trackingId: 202,
        leftEyeOpen: eye,
        rightEyeOpen: eye,
        smiling: 0.15,
        yawDeg: 0.5,
        pitchDeg: 0.0,
        canonicalNoseX: 0.0,
        canonicalMouthRatio: 0.64,
      );
      liveConfirmed = res.confirmed;
    }
    expect(liveConfirmed, isTrue);

    // Face swap mid-session (different trackingId) must reset liveness immediately
    final afterSwap = tracker.update(
      trackingId: 999,
      leftEyeOpen: 0.92,
      rightEyeOpen: 0.92,
      smiling: 0.12,
      yawDeg: 0.0,
      pitchDeg: 0.0,
      canonicalNoseX: 0.0,
      canonicalMouthRatio: 0.65,
    );
    expect(afterSwap.confirmed, isFalse);
  });
}
