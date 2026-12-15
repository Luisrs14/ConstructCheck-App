import 'dart:ui';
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

  test('PassiveLivenessTracker blocks fast photo insert, photo shaking, and static photo; approves real human blink', () {
    final tracker = PassiveLivenessTracker();
    const steadyBox = Rect.fromLTWH(100, 120, 200, 240);

    // 1. Attack A: Fast photo insertion (blurry/angled entry frames then steady photo)
    final fastEntry = [
      (box: const Rect.fromLTWH(40, 120, 140, 180), eye: 0.40, smile: 0.05, yaw: 14.0),
      (box: const Rect.fromLTWH(80, 120, 185, 220), eye: 0.25, smile: 0.35, yaw: 6.0),
      (box: steadyBox, eye: 0.92, smile: 0.12, yaw: 1.0),
    ];
    for (final f in fastEntry) {
      final res = tracker.update(
        trackingId: 101,
        boundingBox: f.box,
        leftEyeOpen: f.eye,
        rightEyeOpen: f.eye,
        smiling: f.smile,
        yawDeg: f.yaw,
        rollDeg: 0.0,
        lipGapRatio: 0.12,
      );
      expect(res.confirmed, isFalse);
    }

    // 2. Attack B: Static printed photo held steady for 40 frames -> NEVER confirms, flags suspectedStatic
    bool lastConfirmed = false;
    bool lastSuspected = false;
    for (int i = 0; i < 40; i++) {
      final res = tracker.update(
        trackingId: 101,
        boundingBox: steadyBox,
        leftEyeOpen: 0.92,
        rightEyeOpen: 0.91,
        smiling: 0.12,
        yawDeg: 1.0,
        rollDeg: 0.5,
        lipGapRatio: 0.12,
      );
      lastConfirmed = res.confirmed;
      lastSuspected = res.suspectedStatic;
    }
    expect(lastConfirmed, isFalse);
    expect(lastSuspected, isTrue);

    // 3. Attack C: Waving/shaking a static photo back and forth -> resets Phase 0, NEVER confirms
    tracker.reset();
    for (int i = 0; i < 20; i++) {
      final shiftedBox = Rect.fromLTWH(i.isEven ? 60 : 150, 120, 200, 240);
      final res = tracker.update(
        trackingId: 102,
        boundingBox: shiftedBox,
        leftEyeOpen: i.isEven ? 0.90 : 0.25,
        rightEyeOpen: i.isEven ? 0.90 : 0.25,
        smiling: 0.15,
        yawDeg: i.isEven ? 12.0 : -12.0,
        rollDeg: 0.0,
        lipGapRatio: 0.12,
      );
      expect(res.confirmed, isFalse);
    }

    // 4. Legitimate Real Human: 6 steady warm-up frames (eyes open) + natural bilateral blink
    tracker.reset();
    for (int i = 0; i < 6; i++) {
      final warm = tracker.update(
        trackingId: 202,
        boundingBox: steadyBox,
        leftEyeOpen: 0.88,
        rightEyeOpen: 0.89,
        smiling: 0.15,
        yawDeg: 1.0,
        rollDeg: 0.0,
        lipGapRatio: 0.12,
      );
      expect(warm.confirmed, isFalse);
    }

    // Natural blink (both eyes close <= 0.34 then reopen >= 0.60 while face stays steady)
    final blinkSequence = [0.24, 0.18, 0.86];
    bool liveConfirmed = false;
    for (final eye in blinkSequence) {
      final res = tracker.update(
        trackingId: 202,
        boundingBox: steadyBox,
        leftEyeOpen: eye,
        rightEyeOpen: eye,
        smiling: 0.15,
        yawDeg: 1.0,
        rollDeg: 0.0,
        lipGapRatio: 0.12,
      );
      liveConfirmed = res.confirmed;
    }
    expect(liveConfirmed, isTrue);

    // 5. Face swap mid-session (different trackingId) must reset immediately
    final afterSwap = tracker.update(
      trackingId: 999,
      boundingBox: steadyBox,
      leftEyeOpen: 0.92,
      rightEyeOpen: 0.92,
      smiling: 0.12,
      yawDeg: 0.0,
      rollDeg: 0.0,
      lipGapRatio: 0.12,
    );
    expect(afterSwap.confirmed, isFalse);
  });
}
