import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:constructcheck/data/demo_catalog_seed.dart';
import 'package:constructcheck/data/test_scenario_seed.dart';
import 'package:constructcheck/models/activo_model.dart';
import 'package:constructcheck/models/asistencia_model.dart';
import 'package:constructcheck/models/avance_obra_model.dart';
import 'package:constructcheck/models/aviso_cambio_model.dart';
import 'package:constructcheck/models/catalogos_operacion_model.dart';
import 'package:constructcheck/models/company_license_model.dart';
import 'package:constructcheck/models/config_notificaciones_model.dart';
import 'package:constructcheck/models/empleado_model.dart';
import 'package:constructcheck/models/eventualidad_nota_model.dart';
import 'package:constructcheck/models/mensaje_obra_model.dart';
import 'package:constructcheck/models/obra_model.dart';
import 'package:constructcheck/models/solicitud_tiempo_extra_model.dart';
import 'package:constructcheck/models/user_role.dart';
import 'package:constructcheck/providers/app_provider.dart';
import 'package:constructcheck/screens/comprobante_screen.dart';
import 'package:constructcheck/services/auth_service.dart';
import 'package:constructcheck/services/face_detection_service.dart';
import 'package:constructcheck/services/local_cache_service.dart';
import 'package:constructcheck/theme/app_theme.dart';
import 'package:constructcheck/utils/security_sanitizer.dart';
import 'package:constructcheck/widgets/attendance_status_board.dart';
import 'package:constructcheck/widgets/aviso_cambio_dialog.dart';
import 'package:constructcheck/widgets/geofence_banner.dart';
import 'package:constructcheck/widgets/geofence_diff_preview.dart';
import 'package:constructcheck/widgets/keyboard_safe_action_bar.dart';
import 'package:constructcheck/widgets/obra_validation_widgets.dart';
import 'package:constructcheck/widgets/worker_live_geofence_map.dart';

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

  test(
    'RandomDirectional3dTracker uses 4 unique non-repeatable directions, passes real 3D motion, and rejects flat 2D & static photos',
    () {
      final t0 = DateTime(2026, 12, 15, 16, 0, 0);

      // 1. REAL 3D HUMAN following the 4 unique random directions in order
      final realTracker = RandomDirectional3dTracker(random: math.Random(42));
      expect(realTracker.sequence.length, 4);
      expect(realTracker.sequence.toSet().length, 4); // Non-repeatable!

      final realPoseByDir = <LookDirection,
          ({double yaw, double pitch, double hNose, double vNose, double asym})>{
        LookDirection.up: (yaw: 0.0, pitch: 10.5, hNose: 0.50, vNose: 0.38, asym: 0.00),
        LookDirection.down: (yaw: 0.0, pitch: -10.5, hNose: 0.50, vNose: 0.56, asym: 0.00),
        LookDirection.left: (yaw: 13.5, pitch: 0.0, hNose: 0.34, vNose: 0.46, asym: -0.22),
        LookDirection.right: (yaw: -13.5, pitch: 0.0, hNose: 0.66, vNose: 0.46, asym: 0.22),
      };

      bool realPassed = false;
      LivenessPhase lastPhase = LivenessPhase.directionalChallenge;
      DateTime cursor = t0;
      for (int i = 0; i < 4; i++) {
        final target = realTracker.currentTarget!;
        final pose = realPoseByDir[target]!;
        // First frame starts step timer (also simulate trackingId changing on every step!)
        realTracker.update(
          trackingId: 10 + i,
          yawDeg: 0.0,
          pitchDeg: 0.0,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.0,
          meshDepthRatio: 0.24,
          nowOverride: cursor,
        );
        // Hit target direction after reaction delay (>= 300ms) with a DIFFERENT trackingId
        // to verify progress NEVER resets when ML Kit reassigns trackingId during head turns!
        cursor = cursor.add(const Duration(milliseconds: 450));
        final hitRes = realTracker.update(
          trackingId: 100 + i,
          yawDeg: pose.yaw,
          pitchDeg: pose.pitch,
          horizNoseRatio: pose.hNose,
          vertNoseRatio: pose.vNose,
          cheekAsymmetry: pose.asym,
          meshDepthRatio: 0.24,
          nowOverride: cursor,
        );
        expect(hitRes.isTransitioning, isTrue);

        // At +900ms (< 1330ms cooldown), must STILL be transitioning
        cursor = cursor.add(const Duration(milliseconds: 900));
        final midRes = realTracker.update(
          trackingId: 200 + i,
          yawDeg: 0.0,
          pitchDeg: 0.0,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.0,
          meshDepthRatio: 0.24,
          nowOverride: cursor,
        );
        expect(midRes.isTransitioning, isTrue);

        // At +1400ms (>= 1330ms cooldown), switches cleanly to next arrow / holdStillFrontal
        cursor = cursor.add(const Duration(milliseconds: 500));
        final nextRes = realTracker.update(
          trackingId: 300 + i,
          yawDeg: 0.0,
          pitchDeg: 0.0,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.0,
          meshDepthRatio: 0.24,
          nowOverride: cursor,
        );
        expect(nextRes.isTransitioning, isFalse);
        realPassed = nextRes.directionsPassed;
        lastPhase = nextRes.phase;
      }
      expect(realPassed, isTrue);
      expect(lastPhase, LivenessPhase.holdStillFrontal);
      expect(realTracker.progressState.allCompleted, isTrue);

      // 2. ATTACK A: Flat 2D photo tilted in all 4 requested directions (affine invariance -> no parallax)
      final flatTracker = RandomDirectional3dTracker(random: math.Random(7));
      final flatPoseByDir = <LookDirection,
          ({double yaw, double pitch, double hNose, double vNose, double asym})>{
        LookDirection.up: (yaw: 0.0, pitch: 10.5, hNose: 0.50, vNose: 0.46, asym: 0.01),
        LookDirection.down: (yaw: 0.0, pitch: -10.5, hNose: 0.50, vNose: 0.47, asym: 0.01),
        LookDirection.left: (yaw: 13.5, pitch: 0.0, hNose: 0.48, vNose: 0.46, asym: -0.02),
        LookDirection.right: (yaw: -13.5, pitch: 0.0, hNose: 0.52, vNose: 0.46, asym: 0.02),
      };

      bool flatRejected = false;
      DateTime flatCursor = t0;
      for (int i = 0; i < 4; i++) {
        final target = flatTracker.currentTarget!;
        final pose = flatPoseByDir[target]!;
        flatTracker.update(
          trackingId: 20,
          yawDeg: 0.0,
          pitchDeg: 0.0,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.0,
          meshDepthRatio: 0.16,
          nowOverride: flatCursor,
        );
        flatCursor = flatCursor.add(const Duration(milliseconds: 600));
        flatTracker.update(
          trackingId: 20,
          yawDeg: pose.yaw,
          pitchDeg: pose.pitch,
          horizNoseRatio: pose.hNose,
          vertNoseRatio: pose.vNose,
          cheekAsymmetry: pose.asym,
          meshDepthRatio: 0.16,
          nowOverride: flatCursor,
        );
        flatCursor = flatCursor.add(const Duration(milliseconds: 2100));
        final res = flatTracker.update(
          trackingId: 20,
          yawDeg: 0.0,
          pitchDeg: 0.0,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.0,
          meshDepthRatio: 0.16,
          nowOverride: flatCursor,
        );
        expect(res.directionsPassed, isFalse);
        flatRejected = res.rejectedSpoof;
      }
      expect(flatRejected, isTrue);

      // 3. ATTACK B: Static photo held still for 13 seconds -> timeout spoof rejection
      final staticTracker = RandomDirectional3dTracker(random: math.Random(99));
      bool staticRejected = false;
      for (int sec = 0; sec <= 13; sec++) {
        final res = staticTracker.update(
          trackingId: 30,
          yawDeg: 1.0,
          pitchDeg: 0.5,
          horizNoseRatio: 0.50,
          vertNoseRatio: 0.46,
          cheekAsymmetry: 0.01,
          meshDepthRatio: 0.18,
          nowOverride: t0.add(Duration(seconds: sec)),
        );
        expect(res.directionsPassed, isFalse);
        staticRejected = res.rejectedSpoof;
      }
      expect(staticRejected, isTrue);
    },
  );

  test('AppTheme exposes distinct Cosmic Light and Hallmark Dusk themes', () {
    expect(AppTheme.cosmicLightTheme.brightness, Brightness.light);
    expect(AppTheme.duskTheme.brightness, Brightness.dark);
  });

  testWidgets(
    'KeyboardSafeActionBar stays clickable and shows keyboard-hide button when keyboard is open',
    (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.cosmicLightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              viewInsets: EdgeInsets.only(bottom: 300),
            ),
            child: Builder(
              builder: (context) {
                final keyboardOpen =
                    MediaQuery.viewInsetsOf(context).bottom > 0;
                return Scaffold(
                  body: Column(
                    children: [
                      const Expanded(child: SizedBox()),
                      KeyboardSafeActionBar(
                        label: 'Cerrar Sesión y Volver al Inicio',
                        compactLabel: 'Cerrar Sesión',
                        icon: Icons.logout_rounded,
                        destructive: true,
                        isKeyboardOpen: keyboardOpen,
                        onPressed: () => tapped = true,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Cerrar Sesión'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_hide_rounded), findsOneWidget);

      await tester.tap(find.text('Cerrar Sesión'));
      await tester.pump();
      expect(tapped, isTrue);
    },
  );

  test(
    'AuthService enforces strict 1:1 profile login (Admin cannot enter Supervisor and vice versa)',
    () {
      expect(
        AuthService.resolveRoleForEmail('admin@constructcheck.mx'),
        UserRole.admin,
      );
      expect(
        AuthService.resolveRoleForEmail('supervisor@constructcheck.mx'),
        UserRole.supervisor,
      );
      expect(
        AuthService.resolveRoleForEmail('capataz@constructcheck.mx'),
        UserRole.supervisor,
      );
      expect(
        AuthService.resolveRoleForEmail('dev@constructcheck.mx'),
        UserRole.dev,
      );

      // Admin trying to sign into Supervisor or Dev profile -> rejected
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.admin,
          expectedRole: UserRole.supervisor,
        ),
        isNotNull,
      );
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.admin,
          expectedRole: UserRole.dev,
        ),
        isNotNull,
      );
      // Dev trying to sign into Admin profile -> rejected
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.dev,
          expectedRole: UserRole.admin,
        ),
        isNotNull,
      );
      // Supervisor trying to sign into Admin profile -> rejected
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.supervisor,
          expectedRole: UserRole.admin,
        ),
        isNotNull,
      );
      // Matching profiles -> allowed
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.admin,
          expectedRole: UserRole.admin,
        ),
        isNull,
      );
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.dev,
          expectedRole: UserRole.dev,
        ),
        isNull,
      );
      expect(
        AuthService.validateExpectedRole(
          resolvedRole: UserRole.supervisor,
          expectedRole: UserRole.supervisor,
        ),
        isNull,
      );
    },
  );

  test(
    'buildWorkerDayAttendances classifies on-time (green), late (orange), and missing (red)',
    () {
      const obra = ObraModel.defaultObra; // 08:00 - 17:00
      final day = DateTime(2026, 12, 28);
      final workers = [
        const EmpleadoModel(
          id: 'e1',
          nombre: 'Ana Puntual',
          puesto: 'Residente',
          cuadrilla: 'A',
          obraId: 'obra_01',
        ),
        const EmpleadoModel(
          id: 'e2',
          nombre: 'Luis Retardo',
          puesto: 'Fierrero',
          cuadrilla: 'B',
          obraId: 'obra_01',
        ),
        const EmpleadoModel(
          id: 'e3',
          nombre: 'Pedro Ausente',
          puesto: 'Albañil',
          cuadrilla: 'A',
          obraId: 'obra_01',
        ),
      ];

      final records = [
        AsistenciaModel(
          id: 'a1',
          empleadoId: 'e1',
          empleadoNombre: 'Ana Puntual',
          obraId: 'obra_01',
          tipo: 'ENTRADA',
          timestamp: DateTime(2026, 12, 28, 7, 55),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 5,
          confianzaFacial: 96,
          estadoSync: 'SINCRONIZADO',
        ),
        AsistenciaModel(
          id: 'a2',
          empleadoId: 'e1',
          empleadoNombre: 'Ana Puntual',
          obraId: 'obra_01',
          tipo: 'SALIDA',
          timestamp: DateTime(2026, 12, 28, 17, 5),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 5,
          confianzaFacial: 95,
          estadoSync: 'SINCRONIZADO',
        ),
        AsistenciaModel(
          id: 'a3',
          empleadoId: 'e2',
          empleadoNombre: 'Luis Retardo',
          obraId: 'obra_01',
          tipo: 'ENTRADA',
          timestamp: DateTime(2026, 12, 28, 8, 25),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 8,
          confianzaFacial: 94,
          estadoSync: 'SINCRONIZADO',
        ),
      ];

      final rows = buildWorkerDayAttendances(
        empleados: workers,
        asistencias: records,
        date: day,
        resolveObra: (_) => obra,
        fallbackObra: obra,
      );

      expect(rows[0].checkIn.status, CheckStatusColor.onTime);
      expect(rows[0].checkOut.status, CheckStatusColor.onTime);
      expect(rows[1].checkIn.status, CheckStatusColor.lateOrEarly);
      expect(rows[1].checkOut.status, CheckStatusColor.missing);
      expect(rows[2].checkIn.status, CheckStatusColor.missing);
      expect(rows[2].checkOut.status, CheckStatusColor.missing);
    },
  );

  test(
    'Demo catalog seeds provide 7 illustrated Activos and 7 illustrated Gastos',
    () {
      final activos = buildDemoActivosSeed(obraId: 'obra_01');
      final gastos = buildDemoGastosSeed(obraId: 'obra_01');

      expect(activos.length, 7);
      expect(gastos.length, 7);
      expect(
        activos.every(
          (a) => a.fotoBase64 != null && a.fotoBase64!.length > 500,
        ),
        isTrue,
      );
      expect(
        gastos.every(
          (g) => g.fotoTicketBase64 != null && g.fotoTicketBase64!.length > 500,
        ),
        isTrue,
      );
      expect(gastos.map((g) => g.categoria).toSet().length, greaterThanOrEqualTo(5));
    },
  );

  test(
    'RandomDirectional3dTracker uses timed return-to-center cue without blocking on center angle and preserves progress across 2s gaps',
    () {
      final t0 = DateTime(2026, 12, 28, 12, 0, 0);
      final tracker = RandomDirectional3dTracker(random: math.Random(42));
      final firstTarget = tracker.currentTarget!;

      double hitYaw = 0;
      double hitPitch = 0;
      switch (firstTarget) {
        case LookDirection.up:
          hitPitch = 11.0;
        case LookDirection.down:
          hitPitch = -11.0;
        case LookDirection.left:
          hitYaw = 14.0;
        case LookDirection.right:
          hitYaw = -14.0;
      }

      // Frame 0: start
      tracker.update(
        trackingId: 1,
        yawDeg: 0,
        pitchDeg: 0,
        horizNoseRatio: 0.50,
        vertNoseRatio: 0.46,
        cheekAsymmetry: 0.0,
        nowOverride: t0,
      );

      // Hit target direction -> enters timed "Regresa al centro" cue (1330ms)
      final hitRes = tracker.update(
        trackingId: 1,
        yawDeg: hitYaw,
        pitchDeg: hitPitch,
        horizNoseRatio: 0.35,
        vertNoseRatio: 0.40,
        cheekAsymmetry: -0.20,
        nowOverride: t0.add(const Duration(milliseconds: 500)),
      );
      expect(hitRes.isTransitioning, isTrue);
      expect(hitRes.target, isNull);
      expect(hitRes.circle.completedCount, 1);

      // At +800ms (< 1330ms), still showing "Regresa al centro" pacing pause
      final midPauseRes = tracker.update(
        trackingId: 1,
        yawDeg: hitYaw,
        pitchDeg: hitPitch,
        horizNoseRatio: 0.35,
        vertNoseRatio: 0.40,
        cheekAsymmetry: -0.20,
        nowOverride: t0.add(const Duration(milliseconds: 1300)),
      );
      expect(midPauseRes.isTransitioning, isTrue);
      expect(midPauseRes.stepNumber, 1);

      // After 1330ms pause elapses, MUST advance to step 2 even if head is NOT geometrically centered!
      final advancedRes = tracker.update(
        trackingId: 1,
        yawDeg: hitYaw,
        pitchDeg: hitPitch,
        horizNoseRatio: 0.35,
        vertNoseRatio: 0.40,
        cheekAsymmetry: -0.20,
        nowOverride: t0.add(const Duration(milliseconds: 1900)),
      );
      expect(advancedRes.isTransitioning, isFalse);
      expect(advancedRes.stepNumber, 2);
      expect(advancedRes.target, isNotNull);
      expect(advancedRes.target, isNot(firstTarget));
      expect(advancedRes.circle.completedCount, 1);

      // Brief 1.8s face dropout (within 2s grace tolerance) MUST keep completed arrow & step 2 intact
      final afterBriefGapRes = tracker.update(
        trackingId: 99,
        yawDeg: 0.0,
        pitchDeg: 0.0,
        horizNoseRatio: 0.50,
        vertNoseRatio: 0.46,
        cheekAsymmetry: 0.0,
        nowOverride: t0.add(const Duration(milliseconds: 3700)),
      );
      expect(afterBriefGapRes.stepNumber, 2);
      expect(afterBriefGapRes.circle.completedCount, 1);
      expect(afterBriefGapRes.rejectedSpoof, isFalse);
    },
  );

  test(
    'CatalogosOperacionModel serializes cleanly and matches shifts with Obra schedule',
    () {
      const cat = CatalogosOperacionModel.defaults;
      final roundTrip = CatalogosOperacionModel.fromMap(cat.toMap());

      expect(roundTrip.puestos.length, cat.puestos.length);
      expect(roundTrip.cuadrillas.length, cat.cuadrillas.length);
      expect(roundTrip.turnos.length, cat.turnos.length);

      final matched = roundTrip.findTurnoByHorario('08:00', '17:00');
      expect(matched, isNotNull);
      expect(matched!.nombre, 'Matutino');

      final withLegacy = roundTrip.opcionesConActual(
        roundTrip.cuadrillas,
        'Cuadrilla Histórica',
      );
      expect(withLegacy.first, 'Cuadrilla Histórica');
      expect(withLegacy.length, roundTrip.cuadrillas.length + 1);
    },
  );

  test(
    'ActivoModel.evaluarMedicion detects fuel/mileage anomalies accurately',
    () {
      // 1. Normal usage: 10% tank (~6.5 L) over 60 km -> ~10.8 L/100km (normal)
      final ok = ActivoModel.evaluarMedicion(
        nivelAnteriorPct: 80,
        nivelNuevoPct: 70,
        kmAnterior: 1000,
        kmNuevo: 1060,
        capacidadLitros: 65,
        consumoEsperadoPor100Km: 14,
      );
      expect(ok.anomalia, isFalse);
      expect(ok.consumoPorcentaje, 10.0);

      // 2. Sudden fuel drop with almost no mileage -> anomaly
      final leak = ActivoModel.evaluarMedicion(
        nivelAnteriorPct: 80,
        nivelNuevoPct: 50,
        kmAnterior: 1060,
        kmNuevo: 1062,
        capacidadLitros: 65,
      );
      expect(leak.anomalia, isTrue);
      expect(leak.tipoAlerta, 'COMBUSTIBLE_ANOMALO');

      // 3. Regressive odometer -> anomaly
      final backKm = ActivoModel.evaluarMedicion(
        nivelAnteriorPct: 70,
        nivelNuevoPct: 70,
        kmAnterior: 1060,
        kmNuevo: 1010,
      );
      expect(backKm.anomalia, isTrue);
      expect(backKm.tipoAlerta, 'KILOMETRAJE_ANOMALO');
    },
  );

  test(
    'EmpleadoModel serializes payroll and puedeRegistrarGastos permission cleanly',
    () {
      const emp = EmpleadoModel(
        id: 'emp_test',
        nombre: 'Carlos Comisión',
        puesto: 'Supervisor',
        cuadrilla: 'Cuadrilla A',
        obraId: 'obra_01',
        salarioDiario: 500,
        diasLaborablesSemana: 6,
        puedeRegistrarGastos: true,
      );
      expect(emp.pagoSemanalEfectivo, 3000);
      final restored = EmpleadoModel.fromMap('emp_test', emp.toMap());
      expect(restored.salarioDiario, 500);
      expect(restored.diasLaborablesSemana, 6);
      expect(restored.puedeRegistrarGastos, isTrue);
    },
  );

  test(
    'buildWorkerDayAttendances honors configurable per-Obra check-in before/after tolerances',
    () {
      const customObra = ObraModel(
        id: 'obra_tol',
        nombre: 'Obra Tolerancias',
        latitud: 20.58,
        longitud: -100.38,
        radioMetros: 100,
        horaEntrada: '08:00',
        horaSalida: '17:00',
        toleranciaAntesMinutos: 10, // Valid start: 07:50
        toleranciaDespuesMinutos: 5, // Valid end: 08:05
      );
      final day = DateTime(2026, 12, 28);
      final workers = [
        const EmpleadoModel(
          id: 'w1',
          nombre: 'Muy Temprano',
          puesto: 'Albañil',
          cuadrilla: 'A',
          obraId: 'obra_tol',
        ),
        const EmpleadoModel(
          id: 'w2',
          nombre: 'Dentro Ventana',
          puesto: 'Albañil',
          cuadrilla: 'A',
          obraId: 'obra_tol',
        ),
        const EmpleadoModel(
          id: 'w3',
          nombre: 'Retardo 6 Min',
          puesto: 'Albañil',
          cuadrilla: 'A',
          obraId: 'obra_tol',
        ),
      ];
      final records = [
        AsistenciaModel(
          id: 'r1',
          empleadoId: 'w1',
          empleadoNombre: 'Muy Temprano',
          obraId: 'obra_tol',
          tipo: 'ENTRADA',
          timestamp: DateTime(2026, 12, 28, 7, 45), // 15 min before (>10 min tol)
          latitud: 20.58,
          longitud: -100.38,
          distanciaMetros: 4,
          confianzaFacial: 95,
          estadoSync: 'SINCRONIZADO',
        ),
        AsistenciaModel(
          id: 'r2',
          empleadoId: 'w2',
          empleadoNombre: 'Dentro Ventana',
          obraId: 'obra_tol',
          tipo: 'ENTRADA',
          timestamp: DateTime(2026, 12, 28, 8, 5), // exactly +5 min (valid)
          latitud: 20.58,
          longitud: -100.38,
          distanciaMetros: 4,
          confianzaFacial: 95,
          estadoSync: 'SINCRONIZADO',
        ),
        AsistenciaModel(
          id: 'r3',
          empleadoId: 'w3',
          empleadoNombre: 'Retardo 6 Min',
          obraId: 'obra_tol',
          tipo: 'ENTRADA',
          timestamp: DateTime(2026, 12, 28, 8, 6), // +6 min (>5 min tol)
          latitud: 20.58,
          longitud: -100.38,
          distanciaMetros: 4,
          confianzaFacial: 95,
          estadoSync: 'SINCRONIZADO',
        ),
      ];

      final rows = buildWorkerDayAttendances(
        empleados: workers,
        asistencias: records,
        date: day,
        resolveObra: (_) => customObra,
        fallbackObra: customObra,
      );

      expect(rows[0].checkIn.status, CheckStatusColor.lateOrEarly);
      expect(rows[0].checkIn.label, contains('Antes'));
      expect(rows[1].checkIn.status, CheckStatusColor.onTime);
      expect(rows[2].checkIn.status, CheckStatusColor.lateOrEarly);
      expect(rows[2].checkIn.label, contains('Tarde'));
    },
  );

  test(
    'EmpleadoModel 1-to-1 personal phone binding serializes and unbinds cleanly',
    () {
      final bound = EmpleadoModel(
        id: 'emp_dev',
        nombre: 'Sofía Personal',
        puesto: 'Residente',
        cuadrilla: 'A',
        obraId: 'obra_01',
        dispositivoVinculadoId: 'dev_abc123456',
        dispositivoVinculadoNombre: 'Celular Android',
        dispositivoVinculadoFecha: DateTime(2026, 12, 28, 8, 0),
      );
      expect(bound.tieneDispositivoVinculado, isTrue);
      final restored = EmpleadoModel.fromMap('emp_dev', bound.toMap());
      expect(restored.dispositivoVinculadoId, 'dev_abc123456');

      final unbound = restored.copyWith(clearDispositivoVinculado: true);
      expect(unbound.tieneDispositivoVinculado, isFalse);
      expect(unbound.dispositivoVinculadoId, isNull);
    },
  );

  test('ConfigNotificacionesModel round-trips frequency and toggles cleanly', () {
    const cfg = ConfigNotificacionesModel(
      frecuencia: 'SEMANAL',
      horaResumen: '18:30',
      diaResumenSemanal: 'Viernes',
      incluirRetardos: true,
      incluirFaltasSalida: false,
      incluirAuditorias60s: true,
      incluirAnomaliasCombustible: true,
      pushHabilitado: true,
    );
    final restored = ConfigNotificacionesModel.fromMap(cfg.toMap());
    expect(restored.frecuencia, 'SEMANAL');
    expect(restored.horaResumen, '18:30');
    expect(restored.incluirFaltasSalida, isFalse);
  });

  test(
    'Test scenario generates 3 distinct Obras with 7 workers + 1 Supervisor each and realistic random Check-In/Out',
    () {
      final obras = buildTestScenarioObras();
      final empleados = buildTestScenarioEmpleados();

      expect(obras.length, 3);
      expect(empleados.length, 24);
      for (final obra in obras) {
        final byObra = empleados.where((e) => e.obraId == obra.id).toList();
        expect(byObra.length, 8);
        expect(
          byObra.where((e) => e.puesto == 'Supervisor de Obra').length,
          1,
        );
      }

      final targetDay = DateTime(2026, 12, 22);
      final sim = buildRandomAttendanceForDate(
        targetDate: targetDay,
        empleados: empleados,
        obras: obras,
        random: math.Random(42),
      );

      expect(sim.asistencias.length, greaterThanOrEqualTo(24));
      expect(sim.normales + sim.retardos, 24);
      expect(sim.normales, greaterThan(sim.retardos));
      expect(
        sim.asistencias.every(
          (a) =>
              a.timestamp.year == 2026 &&
              a.timestamp.month == 12 &&
              a.timestamp.day == 22,
        ),
        isTrue,
      );
    },
  );

  test(
    'EventualidadNotaModel and SolicitudTiempoExtraModel serialize cleanly',
    () {
      final nota = EventualidadNotaModel(
        eventualidadId: 'retardo_abc',
        obraId: 'obra_01',
        empleadoId: 'emp_01',
        empleadoNombre: 'Carlos Mendoza Ruiz',
        fechaIso: '2026-12-28',
        tipo: 'Retardo +18 min',
        descartada: false,
        comentarioSupervisor: 'Tráfico en acceso norte',
        comentarioAdmin: 'Justificado',
        actualizadoEn: DateTime(2026, 12, 28, 9, 0),
      );
      final restoredNota =
          EventualidadNotaModel.fromMap('retardo_abc', nota.toMap());
      expect(restoredNota.comentarioSupervisor, 'Tráfico en acceso norte');
      expect(restoredNota.comentarioAdmin, 'Justificado');
      expect(restoredNota.descartada, isFalse);

      final extra = SolicitudTiempoExtraModel(
        id: 'te_01',
        obraId: 'obra_01',
        empleadoId: 'emp_01',
        empleadoNombre: 'Carlos Mendoza Ruiz',
        fechaClave: '2026-12-28',
        origen: 'DETECTADO_SALIDA_TARDIA',
        horaSalidaEsperada: '17:00',
        horaSalidaReal: '19:30',
        horasExtra: 2.5,
        estado: 'PENDIENTE_ADMIN',
        comentarioSupervisor: 'Colado de losa de emergencia',
        comentarioAdmin: 'Confirmar avance con fotos',
        destinatarioComentarioAdmin: 'SUPERVISOR',
        creadoEn: DateTime(2026, 12, 28, 19, 31),
        actualizadoEn: DateTime(2026, 12, 28, 19, 35),
      );
      final restoredExtra =
          SolicitudTiempoExtraModel.fromMap('te_01', extra.toMap());
      expect(restoredExtra.horasExtra, 2.5);
      expect(restoredExtra.pendienteAdmin, isTrue);
      expect(restoredExtra.comentarioSupervisor, 'Colado de losa de emergencia');
      expect(restoredExtra.destinatarioComentarioAdmin, 'SUPERVISOR');
    },
  );

  test(
    'buildRandomWorkersPerObra generates 7 unique randomized workers per Obra with random puestos and cuadrillas',
    () {
      final obras = buildTestScenarioObras();
      final workers = buildRandomWorkersPerObra(
        obras: obras,
        countPerObra: 7,
        puestosCatalogo: const ['Oficial Albañil', 'Electricista', 'Plomero'],
        cuadrillasCatalogo: const ['Cuadrilla Norte', 'Cuadrilla Sur'],
        random: math.Random(123),
      );

      expect(workers.length, 21);
      expect(workers.map((w) => w.nombre).toSet().length, 21);
      for (final o in obras) {
        final byObra = workers.where((w) => w.obraId == o.id).toList();
        expect(byObra.length, 7);
        expect(
          byObra.every((w) =>
              ['Oficial Albañil', 'Electricista', 'Plomero'].contains(w.puesto)),
          isTrue,
        );
        expect(
          byObra.every((w) =>
              ['Cuadrilla Norte', 'Cuadrilla Sur'].contains(w.cuadrilla)),
          isTrue,
        );
      }
    },
  );

  test(
    'SecuritySanitizer strips XSS payloads while preserving apostrophes and Spanish accents',
    () {
      expect(
        SecuritySanitizer.sanitizeText("  José O'Connor Peña  "),
        "José O'Connor Peña",
      );
      final cleaned = SecuritySanitizer.sanitizeText(
        "<script>alert('xss')</script>María D'Angelo onclick=evil() javascript:void(0)",
      );
      expect(cleaned.toLowerCase().contains('<script'), isFalse);
      expect(cleaned.toLowerCase().contains('javascript:'), isFalse);
      expect(cleaned.toLowerCase().contains('onclick='), isFalse);
      expect(cleaned.contains("María D'Angelo"), isTrue);
      expect(
        SecuritySanitizer.normalizeEmail('  ADMIN@ConstructCheck.MX '),
        'admin@constructcheck.mx',
      );
    },
  );

  test(
    'SecuritySanitizer validates JPEG/PNG magic bytes and enforces 5 MB upload ceiling',
    () {
      final validJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      final validPng = Uint8List.fromList(
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00],
      );
      final fakeSvg = Uint8List.fromList('<svg onload=alert(1)>'.codeUnits);
      final oversizedJpeg = Uint8List(5 * 1024 * 1024 + 10);
      oversizedJpeg[0] = 0xFF;
      oversizedJpeg[1] = 0xD8;
      oversizedJpeg[2] = 0xFF;

      expect(SecuritySanitizer.validateImageBytes(validJpeg), isNull);
      expect(SecuritySanitizer.validateImageBytes(validPng), isNull);
      expect(SecuritySanitizer.validateImageBytes(fakeSvg), isNotNull);
      expect(SecuritySanitizer.validateImageBytes(oversizedJpeg), isNotNull);
    },
  );

  test(
    'SecuritySanitizer builds deterministic 2-minute idempotency IDs and CompanyLicenseModel enforces B2B limits',
    () {
      final t1 = DateTime.utc(2026, 12, 29, 14, 0, 10);
      final t2 = DateTime.utc(2026, 12, 29, 14, 1, 50);
      final t3 = DateTime.utc(2026, 12, 29, 14, 2, 10);
      final id1 = SecuritySanitizer.buildAttendanceIdempotencyId(
        companyId: 'comp_mx_01',
        empleadoId: 'emp_01',
        tipo: 'ENTRADA',
        utcTime: t1,
      );
      final id2 = SecuritySanitizer.buildAttendanceIdempotencyId(
        companyId: 'comp_mx_01',
        empleadoId: 'emp_01',
        tipo: 'ENTRADA',
        utcTime: t2,
      );
      final id3 = SecuritySanitizer.buildAttendanceIdempotencyId(
        companyId: 'comp_mx_01',
        empleadoId: 'emp_01',
        tipo: 'ENTRADA',
        utcTime: t3,
      );
      expect(id1, id2);
      expect(id1, isNot(id3));

      final activeLicense = CompanyLicenseModel(
        companyId: 'comp_mx_01',
        nombre: 'Constructora Norte SA de CV',
        licensePlan: 'starter',
        licenseStatus: 'active',
        isActive: true,
        maxEmployees: 35,
        expirationDate: DateTime.now().toUtc().add(const Duration(days: 30)),
      );
      expect(activeLicense.isValidForOperations, isTrue);
      expect(activeLicense.canAddEmployee(34), isTrue);
      expect(activeLicense.canAddEmployee(35), isFalse);

      final expiredLicense = CompanyLicenseModel(
        companyId: 'comp_mx_02',
        nombre: 'Constructora Sur',
        licensePlan: 'starter',
        licenseStatus: 'expired',
        isActive: true,
        maxEmployees: 35,
        expirationDate: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      );
      expect(expiredLicense.isValidForOperations, isFalse);
      expect(expiredLicense.canAddEmployee(1), isFalse);
    },
  );

  testWidgets(
    'ComprobanteScreen (CC-17) shows only Registro Correcto and time without technical audit clutter',
    (WidgetTester tester) async {
      final record = AsistenciaModel(
        id: 'att_test_1',
        empleadoId: 'emp_01',
        empleadoNombre: 'Carlos Mendoza',
        obraId: 'obra_01',
        tipo: 'ENTRADA',
        timestamp: DateTime(2026, 12, 29, 8, 5),
        latitud: 20.58879,
        longitud: -100.38989,
        distanciaMetros: 12.4,
        confianzaFacial: 96.2,
        estadoSync: 'SINCRONIZADO',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ComprobanteScreen(asistencia: record),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text('Registro Correcto'), findsOneWidget);
      expect(find.text('08:05'), findsOneWidget);
      expect(find.text('Coordenadas'), findsNothing);
      expect(find.text('Distancia'), findsNothing);
      expect(find.text('ID Empleado'), findsNothing);
      expect(find.text('Comprobante digital'), findsNothing);

      // Dispose cleanly before auto-return timer fires in unit test environment
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'AvanceObraModel infers sprint estado cleanly and MensajeObraModel round-trips chat + photos',
    () {
      // Legacy doc without explicit estado -> inferred from porcentajeReal
      final inferredDone = AvanceObraModel.fromMap('av_1', {
        'obraId': 'obra_01',
        'titulo': 'Colado losa nivel 1',
        'fasePlaneacion': 'Estructura',
        'periodo': 'Diario',
        'porcentajeReal': 100,
        'porcentajePlaneado': 100,
        'descripcion': 'Terminado sin contratiempos',
        'reportadoPor': 'Supervisor',
        'fecha': DateTime(2026, 12, 29, 10, 0).toIso8601String(),
      });
      expect(inferredDone.estado, 'completado');

      final inferredPending = AvanceObraModel.fromMap('av_2', {
        'obraId': 'obra_01',
        'titulo': 'Cimbra nivel 2',
        'porcentajeReal': 0,
        'fecha': DateTime(2026, 12, 29, 11, 0).toIso8601String(),
      });
      expect(inferredPending.estado, 'pendiente');

      final started = inferredPending.copyWith(
        estado: 'en_curso',
        porcentajeReal: 45,
        descripcion: 'Iniciado por cuadrilla estructural',
      );
      expect(started.estado, 'en_curso');
      expect(started.porcentajeReal, 45);
      expect(started.toMap()['estado'], 'en_curso');

      // MensajeObraModel round-trip
      final msg = MensajeObraModel(
        id: 'msg_1',
        obraId: 'obra_01',
        autorRol: 'ADMIN',
        autorNombre: 'Administrador',
        texto: 'Favor de revisar nivelación del eje B',
        fotoBase64: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAAB',
        fecha: DateTime(2026, 12, 29, 12, 30),
      );
      final parsed = MensajeObraModel.fromMap('msg_1', msg.toMap());
      expect(parsed.isAdmin, isTrue);
      expect(parsed.isSupervisor, isFalse);
      expect(parsed.hasPhoto, isTrue);
      expect(parsed.texto, 'Favor de revisar nivelación del eje B');
    },
  );

  test(
    'AvisoCambioModel round-trips and AppProvider diff helpers detect Obra and Empleado changes accurately',
    () {
      const baseObra = ObraModel.defaultObra;
      final editedObra = baseObra.copyWith(
        latitud: baseObra.latitud + 0.002,
        radioMetros: 150,
        horaEntrada: '07:30',
      );
      final obraDiffs = AppProvider.buildObraDiff(baseObra, editedObra);
      expect(obraDiffs.length, 3);
      expect(obraDiffs.any((d) => d.contains('150 m')), isTrue);
      expect(obraDiffs.any((d) => d.contains('07:30')), isTrue);

      final empPrev = EmpleadoModel(
        id: 'emp_10',
        nombre: 'Luis Pérez',
        puesto: 'Albañil',
        cuadrilla: 'Cuadrilla A',
        obraId: 'obra_01',
        jornada: 'Matutino (08:00–17:00)',
      );
      final empNext = empPrev.copyWith(
        obraId: 'obra_02',
        puesto: 'Oficial',
        puedeRegistrarGastos: true,
      );
      final empDiffs = AppProvider.buildEmpleadoDiff(
        empPrev,
        empNext,
        prevObraNombre: 'Obra Norte',
        nextObraNombre: 'Obra Sur',
      );
      expect(empDiffs.length, 3);
      expect(empDiffs.any((d) => d.contains('Obra Norte → Obra Sur')), isTrue);

      final aviso = AvisoCambioModel(
        id: 'aviso_1',
        tipo: 'EMPLEADO_CAMBIO',
        obraId: 'obra_02',
        obraNombre: 'Obra Sur',
        empleadoId: 'emp_10',
        empleadoNombre: 'Luis Pérez',
        titulo: 'Actualización de perfil laboral',
        detalles: empDiffs,
        fecha: DateTime(2026, 12, 29, 13, 0),
        requiereSupervisor: true,
        requiereTrabajador: true,
      );
      final roundTrip = AvisoCambioModel.fromMap('aviso_1', aviso.toMap());
      expect(roundTrip.esCambioEmpleado, isTrue);
      expect(roundTrip.pendienteParaSupervisor, isTrue);
      expect(roundTrip.pendienteParaTrabajador, isTrue);
      expect(roundTrip.detalles.length, 3);
    },
  );

  testWidgets(
    'showAvisoCambioModal blocks confirmation until mandatory checkbox is ticked',
    (WidgetTester tester) async {
      bool confirmed = false;
      final aviso = AvisoCambioModel(
        id: 'aviso_ui_1',
        tipo: 'OBRA_CAMBIO',
        obraId: 'obra_01',
        obraNombre: 'Residencial El Marqués',
        titulo: 'Cambios en configuración de obra',
        detalles: const ['Radio de geocerca: 100 m → 150 m'],
        fecha: DateTime(2026, 12, 29, 13, 15),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showAvisoCambioModal(
                    ctx,
                    aviso: aviso,
                    paraTrabajador: false,
                    onConfirm: () async {
                      confirmed = true;
                    },
                  );
                },
                child: const Text('Abrir aviso'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir aviso'));
      await tester.pumpAndSettle();

      expect(find.text('Cambios en configuración de obra'), findsOneWidget);
      expect(find.text('Radio de geocerca: 100 m → 150 m'), findsOneWidget);

      // Tapping confirm BEFORE ticking checkbox must NOT confirm
      await tester.tap(find.text('Aceptar y continuar'));
      await tester.pump();
      expect(confirmed, isFalse);

      // Tick checkbox, then tap confirm -> must execute onConfirm and close modal
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('Aceptar y continuar'));
      await tester.pumpAndSettle();

      expect(confirmed, isTrue);
      expect(find.text('Cambios en configuración de obra'), findsNothing);
    },
  );

  test(
    'AppTheme 6-step system enforces 8pt spacing, 4-level type scale, zero drop shadows, and 100% opaque modal/card surfaces',
    () {
      expect(AppSpace.s8, 8.0);
      expect(AppSpace.s16, 16.0);
      expect(AppSpace.s24, 24.0);
      expect(AppSpace.s32, 32.0);
      expect(AppSpace.s48, 48.0);

      for (final dusk in [false, true]) {
        AppTheme.setDusk(dusk);
        expect(AppTheme.bsShadowSm, isEmpty);
        expect(AppTheme.bsShadowHero, isEmpty);
        // Modals and cards must ALWAYS be 100% opaque (alpha == 1.0)
        expect(AppTheme.cardBg.a, 1.0);
        expect(AppTheme.bsAccent.a, 1.0);
        expect(AppType.title.fontSize, 24);
        expect(AppType.headline.fontSize, 17);
        expect(AppType.body.fontSize, 14);
        expect(AppType.caption.fontSize, 12);
      }
      AppTheme.setDusk(false);
    },
  );

  testWidgets(
    'AttendanceStatusBoard renders cleanly inside SingleChildScrollView (Supervisor Asistencias) with read-only detail modal',
    (WidgetTester tester) async {
      final today = DateTime(2026, 12, 30);
      final obra = ObraModel.defaultObra;
      final emp = EmpleadoModel(
        id: 'emp_sup_1',
        nombre: 'Roberto Morales',
        puesto: 'Oficial Albañil',
        cuadrilla: 'Cuadrilla A',
        obraId: obra.id,
        activo: true,
        perfilFacialRegistrado: true,
      );
      final entry = AsistenciaModel(
        id: 'att_sup_1',
        empleadoId: emp.id,
        empleadoNombre: emp.nombre,
        obraId: obra.id,
        tipo: 'ENTRADA',
        timestamp: DateTime(2026, 12, 30, 8, 2),
        latitud: obra.latitud,
        longitud: obra.longitud,
        distanciaMetros: 8.0,
        confianzaFacial: 98.0,
        estadoSync: 'SINCRONIZADO',
      );

      final rows = buildWorkerDayAttendances(
        empleados: [emp],
        asistencias: [entry],
        date: today,
        resolveObra: (_) => obra,
        fallbackObra: obra,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.cosmicLightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Presentes hoy: 1 de 1'),
                  ),
                  AttendanceStatusBoard(
                    selectedDate: today,
                    onDateChanged: (_) {},
                    rows: rows,
                    showObraName: false,
                    isAdmin: false,
                    shrinkWrap: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Roberto Morales'), findsOneWidget);
      expect(find.text('1 A tiempo'), findsOneWidget);
      expect(find.text('08:02 · A tiempo'), findsOneWidget);
      expect(find.text('Sin salida'), findsOneWidget);

      // Tapping worker card opens read-only detail sheet without Admin edit/delete controls
      await tester.tap(find.text('Roberto Morales'));
      await tester.pumpAndSettle();
      expect(find.text('ENTRADA · 08:02'), findsOneWidget);
      expect(find.byTooltip('Editar'), findsNothing);
      expect(find.byTooltip('Eliminar'), findsNothing);
    },
  );

  test(
    'GeofenceDiffPreview computes center shift meters and zoom scale accurately',
    () {
      final zeroShift = GeofenceDiffPreview.centerShiftMeters(
        20.5881,
        -100.3899,
        20.5881,
        -100.3899,
      );
      expect(zeroShift, lessThan(0.5));

      final realShift = GeofenceDiffPreview.centerShiftMeters(
        20.5881,
        -100.3899,
        20.5890,
        -100.3899,
      );
      // ~0.0009 deg latitude ≈ 100 m
      expect(realShift, inInclusiveRange(90, 110));

      final smallZoom = GeofenceDiffPreview.zoomForRadius(60);
      final bigZoom = GeofenceDiffPreview.zoomForRadius(400);
      expect(smallZoom, greaterThan(bigZoom));
    },
  );

  test(
    'AvanceObraModel computes automatic progress from validated subtasks and countdowns',
    () {
      final now = DateTime(2026, 12, 30, 12, 0);
      final sub1 = SubtareaAvanceModel(
        id: 's1',
        titulo: 'Armado de acero',
        fechaLimite: now.add(const Duration(days: 2, hours: 4)),
        estado: SubtareaAvanceModel.estadoPendiente,
      );
      final sub2 = SubtareaAvanceModel(
        id: 's2',
        titulo: 'Colado de losa',
        fechaLimite: now.subtract(const Duration(days: 1, hours: 2)),
        estado: SubtareaAvanceModel.estadoEvidenciaEnviada,
      );

      expect(sub1.countdownLabel(now), 'Faltan 2d 4h');
      expect(sub2.isOverdue(now), isTrue);
      expect(sub2.countdownLabel(now), 'Atrasada 1d');

      // Initial: 0/2 validated, 1 in review -> 0% en_curso
      final initialAuto = AvanceObraModel.computeAutoProgress([sub1, sub2]);
      expect(initialAuto.porcentaje, 0.0);
      expect(initialAuto.estado, AvanceObraModel.estadoEnCurso);

      // Pure pending: 0/2 validated, 0 in review -> 0% pendiente
      final purePending = AvanceObraModel.computeAutoProgress([sub1]);
      expect(purePending.porcentaje, 0.0);
      expect(purePending.estado, AvanceObraModel.estadoPendiente);

      // 1/2 validated -> 50% en_curso
      final halfAuto = AvanceObraModel.computeAutoProgress([
        sub1.copyWith(estado: SubtareaAvanceModel.estadoValidada),
        sub2,
      ]);
      expect(halfAuto.porcentaje, 50.0);
      expect(halfAuto.estado, AvanceObraModel.estadoEnCurso);

      // 2/2 validated -> 100% completado
      final doneAuto = AvanceObraModel.computeAutoProgress([
        sub1.copyWith(estado: SubtareaAvanceModel.estadoValidada),
        sub2.copyWith(estado: SubtareaAvanceModel.estadoValidada),
      ]);
      expect(doneAuto.porcentaje, 100.0);
      expect(doneAuto.estado, AvanceObraModel.estadoCompletado);

      // Serialization round-trip preserves subtasks and auto %
      final model = AvanceObraModel(
        id: 'av_auto',
        obraId: 'obra_01',
        titulo: 'Estructura nivel 2',
        fasePlaneacion: 'Estructura',
        porcentajeReal: 0,
        descripcion: 'Entregar antes del viernes',
        reportadoPor: 'Administrador',
        fecha: now,
        subtareas: [
          sub1.copyWith(estado: SubtareaAvanceModel.estadoValidada),
          sub2,
        ],
      );
      final restored = AvanceObraModel.fromMap('av_auto', model.toMap());
      expect(restored.subtareas.length, 2);
      expect(restored.porcentajeCalculado, 50.0);
      expect(restored.estadoCalculado, AvanceObraModel.estadoEnCurso);
    },
  );

  testWidgets(
    'ObraMetaCollapsibleCard renders collapsed by default and expands subtasks on tap',
    (tester) async {
      final meta = AvanceObraModel(
        id: 'av_card',
        obraId: 'obra_01',
        titulo: 'Cimentación sector norte',
        fasePlaneacion: 'Cimentación',
        porcentajeReal: 50,
        descripcion: 'Verificar niveles',
        reportadoPor: 'Administrador',
        fecha: DateTime(2026, 12, 30, 10, 0),
        subtareas: [
          SubtareaAvanceModel(
            id: 's1',
            titulo: 'Excavación y plantilla',
            fechaLimite: DateTime.now().add(const Duration(days: 2)),
            estado: SubtareaAvanceModel.estadoValidada,
          ),
          SubtareaAvanceModel(
            id: 's2',
            titulo: 'Armado de zapatas',
            fechaLimite: DateTime.now().add(const Duration(days: 4)),
            estado: SubtareaAvanceModel.estadoPendiente,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.cosmicLightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ObraMetaCollapsibleCard(
                meta: meta,
                isAdmin: false,
                onOpenPhoto: ({
                  required base64,
                  required title,
                  required author,
                  required dateLabel,
                }) {},
              ),
            ),
          ),
        ),
      );

      // Collapsed by default: title + 50% visible, expand chevron shown
      expect(find.text('Cimentación sector norte'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

      // Tap to expand: subtasks and Supervisor daily progress / completion actions appear
      await tester.tap(find.text('Cimentación sector norte'));
      await tester.pumpAndSettle();
      expect(find.text('Armado de zapatas'), findsOneWidget);
      expect(find.text('Avance'), findsOneWidget);
      expect(find.text('Terminar'), findsOneWidget);

      // Verify evidence-gating helper: subtask without evidence cannot be completed
      expect(meta.subtareas[1].tieneEvidencia, isFalse);
      final withLog = meta.subtareas[1].copyWith(
        bitacora: [
          BitacoraSubtareaModel(
            id: 'b1',
            fecha: DateTime(2026, 12, 30, 14, 0),
            autorRol: 'SUPERVISOR',
            autorNombre: 'Supervisor',
            tipo: BitacoraSubtareaModel.tipoAvance,
            nota: 'Avance de armado del eje norte',
          ),
        ],
      );
      expect(withLog.tieneEvidencia, isTrue);
    },
  );

  test(
    'WorkerLiveGeofenceMap helpers format distances and compute zoom scale cleanly',
    () {
      expect(formatGeofenceDistance(42.4), '42 m');
      expect(formatGeofenceDistance(999.0), '999 m');
      expect(formatGeofenceDistance(1350.0), '1.35 km');

      final zoomSmall = computeGeofenceInitialZoom(50);
      final zoomLarge = computeGeofenceInitialZoom(500);
      expect(zoomSmall, greaterThan(zoomLarge));
      expect(zoomSmall, inInclusiveRange(12.2, 17.5));
      expect(zoomLarge, inInclusiveRange(12.2, 17.5));
    },
  );

  testWidgets(
    'GeofenceBanner renders live interactive map with user pin ("Tú"), live distance, and collapse toggle',
    (WidgetTester tester) async {
      const obra = ObraModel.defaultObra;
      int refreshCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.cosmicLightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: GeofenceBanner(
                obra: obra,
                distanceMeters: 42.0,
                isWithinGeofence: true,
                isSimulated: false,
                isRefreshing: false,
                locationError: null,
                userLat: obra.latitud + 0.00025,
                userLng: obra.longitud + 0.0002,
                isLiveTracking: true,
                showInteractiveMap: true,
                onRefresh: () => refreshCalls++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Dentro de geocerca permitida'), findsOneWidget);
      expect(find.text('42 m · En vivo'), findsOneWidget);
      expect(find.text('Tú'), findsOneWidget);
      expect(find.byTooltip('Centrar en geocerca'), findsOneWidget);
      expect(find.byTooltip('Ir a mi ubicación'), findsOneWidget);
      expect(find.byTooltip('Expandir mapa'), findsOneWidget);

      // Tap manual refresh button inside alert header
      await tester.tap(find.byTooltip('Actualizar GPS'));
      await tester.pump();
      expect(refreshCalls, 1);

      // Collapse and re-expand inline map smoothly
      await tester.tap(find.byTooltip('Ocultar mapa'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ver mapa en vivo'), findsOneWidget);
    },
  );
}
