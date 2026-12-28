import 'dart:math' as math;

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_tiempo_extra_model.dart';

/// Escenario completo de prueba: 3 obras distintas, cada una con
/// 7 trabajadores + 1 Supervisor de Obra (24 colaboradores en total).
List<ObraModel> buildTestScenarioObras() {
  return const [
    ObraModel(
      id: 'obra_01',
      nombre: 'Residencial El Marqués',
      latitud: 20.5881,
      longitud: -100.3899,
      radioMetros: 100.0,
      horaEntrada: '08:00',
      horaSalida: '17:00',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    ),
    ObraModel(
      id: 'obra_02',
      nombre: 'Torre Corporativa Juriquilla',
      latitud: 20.7064,
      longitud: -100.4496,
      radioMetros: 120.0,
      horaEntrada: '07:30',
      horaSalida: '16:30',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    ),
    ObraModel(
      id: 'obra_03',
      nombre: 'Parque Industrial El Salto',
      latitud: 20.5568,
      longitud: -100.2895,
      radioMetros: 150.0,
      horaEntrada: '08:00',
      horaSalida: '17:00',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    ),
  ];
}

List<EmpleadoModel> buildTestScenarioEmpleados() {
  const templates = <({
    String obraId,
    String jornada,
    String supervisorId,
    String supervisorNombre,
    List<({String id, String nombre, String puesto, String cuadrilla, double salario})> workers,
  })>[
    (
      obraId: 'obra_01',
      jornada: 'Matutino · Lunes a Sábado 08:00–17:00',
      supervisorId: 'sup_obra_01',
      supervisorNombre: 'Ing. Roberto Salazar Vega',
      workers: [
        (id: 'emp_o1_01', nombre: 'Carlos Mendoza Ruiz', puesto: 'Oficial Albañil', cuadrilla: 'Cuadrilla A', salario: 520),
        (id: 'emp_o1_02', nombre: 'Miguel Ángel Torres', puesto: 'Fierrero', cuadrilla: 'Cuadrilla A', salario: 500),
        (id: 'emp_o1_03', nombre: 'José Luis Hernández', puesto: 'Electricista', cuadrilla: 'Cuadrilla B', salario: 560),
        (id: 'emp_o1_04', nombre: 'Fernando Ramírez Ortiz', puesto: 'Plomero', cuadrilla: 'Cuadrilla B', salario: 540),
        (id: 'emp_o1_05', nombre: 'Diego Morales Castro', puesto: 'Carpintero de Obra', cuadrilla: 'Cuadrilla A', salario: 510),
        (id: 'emp_o1_06', nombre: 'Héctor Gómez Silva', puesto: 'Ayudante General', cuadrilla: 'Cuadrilla C', salario: 390),
        (id: 'emp_o1_07', nombre: 'Raúl Vargas Medina', puesto: 'Operador Maquinaria', cuadrilla: 'Cuadrilla C', salario: 620),
      ],
    ),
    (
      obraId: 'obra_02',
      jornada: 'Matutino · Lunes a Sábado 07:30–16:30',
      supervisorId: 'sup_obra_02',
      supervisorNombre: 'Arq. Valeria Domínguez Cruz',
      workers: [
        (id: 'emp_o2_01', nombre: 'Alejandro Navarro Díaz', puesto: 'Oficial Albañil', cuadrilla: 'Estructura Norte', salario: 540),
        (id: 'emp_o2_02', nombre: 'Ricardo Paredes León', puesto: 'Soldador Estructural', cuadrilla: 'Estructura Norte', salario: 640),
        (id: 'emp_o2_03', nombre: 'Javier Castillo Flores', puesto: 'Fierrero', cuadrilla: 'Estructura Norte', salario: 510),
        (id: 'emp_o2_04', nombre: 'Eduardo Ríos Pacheco', puesto: 'Electricista', cuadrilla: 'Instalaciones', salario: 580),
        (id: 'emp_o2_05', nombre: 'Óscar Delgado Luna', puesto: 'Plomero', cuadrilla: 'Instalaciones', salario: 550),
        (id: 'emp_o2_06', nombre: 'Andrés Herrera Campos', puesto: 'Tablaroquero', cuadrilla: 'Acabados', salario: 520),
        (id: 'emp_o2_07', nombre: 'Martín Aguilar Reyes', puesto: 'Ayudante General', cuadrilla: 'Acabados', salario: 400),
      ],
    ),
    (
      obraId: 'obra_03',
      jornada: 'Matutino · Lunes a Sábado 08:00–17:00',
      supervisorId: 'sup_obra_03',
      supervisorNombre: 'Ing. Arturo Mendoza Solís',
      workers: [
        (id: 'emp_o3_01', nombre: 'Sergio López Guerrero', puesto: 'Operador Maquinaria', cuadrilla: 'Terracerías', salario: 650),
        (id: 'emp_o3_02', nombre: 'Francisco Jiménez Mora', puesto: 'Oficial Albañil', cuadrilla: 'Terracerías', salario: 520),
        (id: 'emp_o3_03', nombre: 'Daniel Bautista Peña', puesto: 'Soldador Estructural', cuadrilla: 'Nave Principal', salario: 630),
        (id: 'emp_o3_04', nombre: 'Gustavo Romero Nava', puesto: 'Electricista Industrial', cuadrilla: 'Nave Principal', salario: 610),
        (id: 'emp_o3_05', nombre: 'Iván Cortés Sánchez', puesto: 'Fierrero', cuadrilla: 'Nave Principal', salario: 500),
        (id: 'emp_o3_06', nombre: 'Jorge Chávez Ibarra', puesto: 'Pintor Industrial', cuadrilla: 'Acabados', salario: 490),
        (id: 'emp_o3_07', nombre: 'Pablo Soto Carrillo', puesto: 'Ayudante General', cuadrilla: 'Terracerías', salario: 395),
      ],
    ),
  ];

  final result = <EmpleadoModel>[];
  for (final group in templates) {
    // 1 Supervisor per Obra
    result.add(
      EmpleadoModel(
        id: group.supervisorId,
        nombre: group.supervisorNombre,
        puesto: 'Supervisor de Obra',
        cuadrilla: 'Supervisión',
        obraId: group.obraId,
        activo: true,
        perfilFacialRegistrado: true,
        jornada: group.jornada,
        salarioDiario: 850,
        pagoSemanal: 850 * 6,
        diasLaborablesSemana: 6,
        puedeRegistrarGastos: true,
      ),
    );
    // 7 Workers per Obra
    for (int i = 0; i < group.workers.length; i++) {
      final w = group.workers[i];
      result.add(
        EmpleadoModel(
          id: w.id,
          nombre: w.nombre,
          puesto: w.puesto,
          cuadrilla: w.cuadrilla,
          obraId: group.obraId,
          activo: true,
          perfilFacialRegistrado: true,
          jornada: group.jornada,
          salarioDiario: w.salario,
          pagoSemanal: w.salario * 6,
          diasLaborablesSemana: 6,
          puedeRegistrarGastos: i == 0,
        ),
      );
    }
  }
  return result;
}

int _parseHhmmToMin(String hhmm, int fallback) {
  final parts = hhmm.split(':');
  if (parts.length < 2) return fallback;
  final h = int.tryParse(parts[0].trim());
  final m = int.tryParse(parts[1].trim());
  if (h == null || m == null) return fallback;
  return h * 60 + m;
}

String _formatMinHhmm(int totalMin) {
  final norm = ((totalMin % (24 * 60)) + (24 * 60)) % (24 * 60);
  final h = (norm ~/ 60).toString().padLeft(2, '0');
  final m = (norm % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// Generates realistic randomized Check-In / Check-Out records (plus overtime
/// review requests when applicable) for a given date:
/// - ~80% normal on-time check-in/out
/// - ~20% late arrival (and occasional missing check-out)
/// - ~10% flagged for 60s contingency audit
({
  List<AsistenciaModel> asistencias,
  List<SolicitudTiempoExtraModel> solicitudesExtra,
  int normales,
  int retardos,
  int auditorias,
  int tiemposExtra,
}) buildRandomAttendanceForDate({
  required DateTime targetDate,
  required List<EmpleadoModel> empleados,
  required List<ObraModel> obras,
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final obraMap = {for (final o in obras) o.id: o};
  final fallbackObra = obras.isNotEmpty ? obras.first : ObraModel.defaultObra;
  final dateKey =
      '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';

  final asistencias = <AsistenciaModel>[];
  final solicitudesExtra = <SolicitudTiempoExtraModel>[];
  int normales = 0;
  int retardos = 0;
  int auditorias = 0;
  int tiemposExtra = 0;

  for (final emp in empleados.where((e) => e.activo)) {
    final obra = obraMap[emp.obraId] ?? fallbackObra;
    final entryBase = _parseHhmmToMin(obra.horaEntrada, 8 * 60);
    final exitBase = _parseHhmmToMin(obra.horaSalida, 17 * 60);

    final bool isNormal = rng.nextDouble() < 0.80;
    final bool needsAudit = rng.nextDouble() < 0.10;
    if (needsAudit) auditorias++;

    int checkInMin;
    if (isNormal) {
      normales++;
      final minOffset = -math.min(obra.toleranciaAntesMinutos, 12);
      final maxOffset = math.max(0, obra.toleranciaDespuesMinutos - 1);
      final span = math.max(1, maxOffset - minOffset + 1);
      checkInMin = entryBase + minOffset + rng.nextInt(span);
    } else {
      retardos++;
      checkInMin = entryBase + obra.toleranciaDespuesMinutos + 6 + rng.nextInt(42);
    }

    final checkInTs = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      checkInMin ~/ 60,
      checkInMin % 60,
      rng.nextInt(55),
    );

    asistencias.add(
      AsistenciaModel(
        id: '',
        empleadoId: emp.id,
        empleadoNombre: emp.nombre,
        obraId: obra.id,
        tipo: 'ENTRADA',
        timestamp: checkInTs,
        latitud: obra.latitud + (rng.nextDouble() - 0.5) * 0.0002,
        longitud: obra.longitud + (rng.nextDouble() - 0.5) * 0.0002,
        distanciaMetros: double.parse((4 + rng.nextDouble() * 28).toStringAsFixed(1)),
        confianzaFacial: needsAudit
            ? double.parse((62 + rng.nextDouble() * 14).toStringAsFixed(1))
            : double.parse((91 + rng.nextDouble() * 8).toStringAsFixed(1)),
        estadoSync: 'SINCRONIZADO',
        requiereAuditoria: needsAudit,
        estadoAuditoria: needsAudit ? 'PENDIENTE_AUDITORIA' : null,
        motivoExcepcion:
            needsAudit ? 'Simulación contingencia 60s (modo prueba)' : null,
        metodoVerificacion:
            needsAudit ? 'CONTINGENCIA_60S' : 'FACIAL_3D_DIRECCIONAL',
        origenDispositivo:
            emp.tieneDispositivoVinculado ? 'PERSONAL' : 'KIOSCO',
      ),
    );

    // 15% of late workers simulate missing Check-Out
    final bool skipCheckout = !isNormal && rng.nextDouble() < 0.15;
    if (skipCheckout) continue;

    // ~18% of workers register overtime (either explicit or late exit >30m)
    final double otRoll = rng.nextDouble();
    final bool hasExplicitOt = isNormal && otRoll < 0.10;
    final bool hasLateExitOt = isNormal && otRoll >= 0.10 && otRoll < 0.18;

    int checkOutMin;
    if (hasLateExitOt) {
      final extraMinutes = 55 + rng.nextInt(100); // ~1.0 to 2.5 hrs extra
      checkOutMin = exitBase + extraMinutes;
      final extraHours = double.parse((extraMinutes / 60.0).toStringAsFixed(2));
      tiemposExtra++;
      solicitudesExtra.add(
        SolicitudTiempoExtraModel(
          id: '',
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          fechaClave: dateKey,
          horasExtra: extraHours,
          origen: 'DETECTADO_SALIDA_TARDIA',
          estado: 'PENDIENTE_SUPERVISOR',
          horaSalidaEsperada: obra.horaSalida,
          horaSalidaReal: _formatMinHhmm(checkOutMin),
          creadoEn: DateTime.now(),
          actualizadoEn: DateTime.now(),
        ),
      );
    } else {
      checkOutMin = exitBase - 4 + rng.nextInt(18);
    }

    final checkOutTs = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      (checkOutMin ~/ 60).clamp(0, 23),
      checkOutMin % 60,
      rng.nextInt(55),
    );

    asistencias.add(
      AsistenciaModel(
        id: '',
        empleadoId: emp.id,
        empleadoNombre: emp.nombre,
        obraId: obra.id,
        tipo: 'SALIDA',
        timestamp: checkOutTs,
        latitud: obra.latitud + (rng.nextDouble() - 0.5) * 0.0002,
        longitud: obra.longitud + (rng.nextDouble() - 0.5) * 0.0002,
        distanciaMetros: double.parse((4 + rng.nextDouble() * 28).toStringAsFixed(1)),
        confianzaFacial: double.parse((92 + rng.nextDouble() * 7).toStringAsFixed(1)),
        estadoSync: 'SINCRONIZADO',
        metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
        origenDispositivo:
            emp.tieneDispositivoVinculado ? 'PERSONAL' : 'KIOSCO',
      ),
    );

    if (hasExplicitOt) {
      final otStartMin = checkOutMin + 10;
      final otDurationMin = 75 + rng.nextInt(90); // 1.25 - 2.75 hrs
      final otEndMin = otStartMin + otDurationMin;
      final otHours = double.parse((otDurationMin / 60.0).toStringAsFixed(2));
      tiemposExtra++;

      asistencias.add(
        AsistenciaModel(
          id: '',
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          tipo: 'ENTRADA',
          timestamp: DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            (otStartMin ~/ 60).clamp(0, 23),
            otStartMin % 60,
          ),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 8.5,
          confianzaFacial: 95.5,
          estadoSync: 'SINCRONIZADO',
          metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
          esTiempoExtra: true,
        ),
      );
      asistencias.add(
        AsistenciaModel(
          id: '',
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          tipo: 'SALIDA',
          timestamp: DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            (otEndMin ~/ 60).clamp(0, 23),
            otEndMin % 60,
          ),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 9.0,
          confianzaFacial: 95.0,
          estadoSync: 'SINCRONIZADO',
          metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
          esTiempoExtra: true,
        ),
      );

      solicitudesExtra.add(
        SolicitudTiempoExtraModel(
          id: '',
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          fechaClave: dateKey,
          horasExtra: otHours,
          origen: 'EXPLICITO',
          estado: 'PENDIENTE_SUPERVISOR',
          horaSalidaEsperada: obra.horaSalida,
          horaSalidaReal: _formatMinHhmm(otEndMin),
          creadoEn: DateTime.now(),
          actualizadoEn: DateTime.now(),
        ),
      );
    }
  }

  return (
    asistencias: asistencias,
    solicitudesExtra: solicitudesExtra,
    normales: normales,
    retardos: retardos,
    auditorias: auditorias,
    tiemposExtra: tiemposExtra,
  );
}

const List<String> _randomFirstNames = [
  'Adrián',
  'Alan',
  'Alberto',
  'Alejandro',
  'Andrés',
  'Ángel',
  'Antonio',
  'Arturo',
  'Bernardo',
  'Brayan',
  'Carlos',
  'César',
  'Cristian',
  'Daniel',
  'David',
  'Diego',
  'Edgar',
  'Eduardo',
  'Emiliano',
  'Enrique',
  'Erick',
  'Esteban',
  'Fabián',
  'Felipe',
  'Fernando',
  'Francisco',
  'Gabriel',
  'Gerardo',
  'Gustavo',
  'Héctor',
  'Hugo',
  'Ignacio',
  'Isaac',
  'Israel',
  'Iván',
  'Jaime',
  'Javier',
  'Jesús',
  'Joel',
  'Jorge',
  'José Luis',
  'Juan Pablo',
  'Julio',
  'Kevin',
  'Leonardo',
  'Luis Ángel',
  'Manuel',
  'Marco',
  'Mario',
  'Martín',
  'Mateo',
  'Mauricio',
  'Miguel',
  'Néstor',
  'Noé',
  'Omar',
  'Óscar',
  'Pablo',
  'Pedro',
  'Rafael',
  'Ramiro',
  'Raúl',
  'Ricardo',
  'Roberto',
  'Rodrigo',
  'Rubén',
  'Salvador',
  'Samuel',
  'Santiago',
  'Saúl',
  'Sergio',
  'Tomás',
  'Ulises',
  'Víctor',
];

const List<String> _randomLastNames = [
  'Aguilar',
  'Alvarado',
  'Álvarez',
  'Bautista',
  'Cabrera',
  'Campos',
  'Carrillo',
  'Castillo',
  'Castro',
  'Chávez',
  'Contreras',
  'Cortés',
  'Cruz',
  'Delgado',
  'Díaz',
  'Domínguez',
  'Espinoza',
  'Estrada',
  'Flores',
  'Fuentes',
  'García',
  'Gómez',
  'González',
  'Guerrero',
  'Gutiérrez',
  'Guzmán',
  'Hernández',
  'Herrera',
  'Ibarra',
  'Jiménez',
  'Juárez',
  'León',
  'López',
  'Luna',
  'Martínez',
  'Medina',
  'Méndez',
  'Mendoza',
  'Meza',
  'Molina',
  'Mora',
  'Morales',
  'Moreno',
  'Muñoz',
  'Nava',
  'Navarro',
  'Núñez',
  'Ortega',
  'Ortiz',
  'Pacheco',
  'Padilla',
  'Paredes',
  'Peña',
  'Pérez',
  'Ramírez',
  'Ramos',
  'Reyes',
  'Ríos',
  'Rivera',
  'Robles',
  'Rodríguez',
  'Rojas',
  'Romero',
  'Rosales',
  'Ruiz',
  'Salazar',
  'Sánchez',
  'Sandoval',
  'Santana',
  'Silva',
  'Solís',
  'Soto',
  'Suárez',
  'Torres',
  'Valdez',
  'Valencia',
  'Vargas',
  'Vázquez',
  'Vega',
  'Velázquez',
];

const List<String> _defaultRandomPuestos = [
  'Oficial Albañil',
  'Fierrero',
  'Electricista',
  'Plomero',
  'Carpintero de Obra',
  'Soldador Estructural',
  'Operador Maquinaria',
  'Tablaroquero',
  'Pintor Industrial',
  'Yesero',
  'Azulejero',
  'Ayudante General',
];

const List<String> _defaultRandomCuadrillas = [
  'Cuadrilla A',
  'Cuadrilla B',
  'Cuadrilla C',
  'Estructura Norte',
  'Estructura Sur',
  'Instalaciones',
  'Acabados',
  'Terracerías',
  'Cimentación',
];

/// Generates [countPerObra] (default 7) randomized employees for every Obra in [obras]
/// with unique random Mexican names, randomized puestos, and randomized cuadrillas.
List<EmpleadoModel> buildRandomWorkersPerObra({
  required List<ObraModel> obras,
  int countPerObra = 7,
  List<String>? puestosCatalogo,
  List<String>? cuadrillasCatalogo,
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final targetObras = obras.isEmpty ? [ObraModel.defaultObra] : obras;
  final puestosPool = (puestosCatalogo != null && puestosCatalogo.isNotEmpty)
      ? puestosCatalogo
          .where((p) => !p.toLowerCase().contains('supervisor'))
          .toList()
      : _defaultRandomPuestos;
  final cleanPuestos =
      puestosPool.isEmpty ? _defaultRandomPuestos : puestosPool;
  final cuadrillasPool =
      (cuadrillasCatalogo != null && cuadrillasCatalogo.isNotEmpty)
          ? cuadrillasCatalogo
          : _defaultRandomCuadrillas;

  final usedNames = <String>{};
  final out = <EmpleadoModel>[];

  String pickUniqueName() {
    for (int tries = 0; tries < 40; tries++) {
      final first = _randomFirstNames[rng.nextInt(_randomFirstNames.length)];
      final last1 = _randomLastNames[rng.nextInt(_randomLastNames.length)];
      var last2 = _randomLastNames[rng.nextInt(_randomLastNames.length)];
      if (last2 == last1) {
        last2 = _randomLastNames[
            (_randomLastNames.indexOf(last1) + 1) % _randomLastNames.length];
      }
      final full = '$first $last1 $last2';
      if (usedNames.add(full)) return full;
    }
    return 'Trabajador ${usedNames.length + 1}';
  }

  for (final obra in targetObras) {
    final jornada =
        'Matutino · Lunes a Sábado ${obra.horaEntrada}–${obra.horaSalida}';
    for (int i = 0; i < countPerObra; i++) {
      final puesto = cleanPuestos[rng.nextInt(cleanPuestos.length)];
      final cuadrilla = cuadrillasPool[rng.nextInt(cuadrillasPool.length)];
      final salarioDiario = (390 + rng.nextInt(32) * 10).toDouble();
      out.add(
        EmpleadoModel(
          id: '',
          nombre: pickUniqueName(),
          puesto: puesto,
          cuadrilla: cuadrilla,
          obraId: obra.id,
          activo: true,
          perfilFacialRegistrado: true,
          jornada: jornada,
          salarioDiario: salarioDiario,
          pagoSemanal: salarioDiario * 6,
          diasLaborablesSemana: 6,
          puedeRegistrarGastos: i == 0,
        ),
      );
    }
  }
  return out;
}
