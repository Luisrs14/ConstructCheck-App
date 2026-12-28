import { Timestamp } from 'firebase/firestore';
import type { Empleado, Obra } from '../types';

export interface SeedObraPayload {
  id: string;
  nombre: string;
  latitud: number;
  longitud: number;
  radioMetros: number;
  horaEntrada: string;
  horaSalida: string;
  toleranciaAntesMinutos: number;
  toleranciaDespuesMinutos: number;
}

export interface SeedEmpleadoPayload {
  id: string;
  nombre: string;
  puesto: string;
  cuadrilla: string;
  obraId: string;
  activo: boolean;
  perfilFacialRegistrado: boolean;
  jornada: string;
  salarioDiario: number;
  pagoSemanal: number;
  diasLaborablesSemana: number;
  puedeRegistrarGastos: boolean;
}

/**
 * Escenario de prueba unificado (espejo exacto de lib/data/test_scenario_seed.dart):
 * 3 obras distintas, cada una con 7 trabajadores + 1 Supervisor de Obra (24 personas).
 */
export function buildTestScenarioObras(): SeedObraPayload[] {
  return [
    {
      id: 'obra_01',
      nombre: 'Residencial El Marqués',
      latitud: 20.5881,
      longitud: -100.3899,
      radioMetros: 100,
      horaEntrada: '08:00',
      horaSalida: '17:00',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    },
    {
      id: 'obra_02',
      nombre: 'Torre Corporativa Juriquilla',
      latitud: 20.7064,
      longitud: -100.4496,
      radioMetros: 120,
      horaEntrada: '07:30',
      horaSalida: '16:30',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    },
    {
      id: 'obra_03',
      nombre: 'Parque Industrial El Salto',
      latitud: 20.5568,
      longitud: -100.2895,
      radioMetros: 150,
      horaEntrada: '08:00',
      horaSalida: '17:00',
      toleranciaAntesMinutos: 15,
      toleranciaDespuesMinutos: 10,
    },
  ];
}

export function buildTestScenarioEmpleados(): SeedEmpleadoPayload[] {
  const templates = [
    {
      obraId: 'obra_01',
      jornada: 'Matutino · Lunes a Sábado 08:00–17:00',
      supervisorId: 'sup_obra_01',
      supervisorNombre: 'Ing. Roberto Salazar Vega',
      workers: [
        { id: 'emp_o1_01', nombre: 'Carlos Mendoza Ruiz', puesto: 'Oficial Albañil', cuadrilla: 'Cuadrilla A', salario: 520 },
        { id: 'emp_o1_02', nombre: 'Miguel Ángel Torres', puesto: 'Fierrero', cuadrilla: 'Cuadrilla A', salario: 500 },
        { id: 'emp_o1_03', nombre: 'José Luis Hernández', puesto: 'Electricista', cuadrilla: 'Cuadrilla B', salario: 560 },
        { id: 'emp_o1_04', nombre: 'Fernando Ramírez Ortiz', puesto: 'Plomero', cuadrilla: 'Cuadrilla B', salario: 540 },
        { id: 'emp_o1_05', nombre: 'Diego Morales Castro', puesto: 'Carpintero de Obra', cuadrilla: 'Cuadrilla A', salario: 510 },
        { id: 'emp_o1_06', nombre: 'Héctor Gómez Silva', puesto: 'Ayudante General', cuadrilla: 'Cuadrilla C', salario: 390 },
        { id: 'emp_o1_07', nombre: 'Raúl Vargas Medina', puesto: 'Operador Maquinaria', cuadrilla: 'Cuadrilla C', salario: 620 },
      ],
    },
    {
      obraId: 'obra_02',
      jornada: 'Matutino · Lunes a Sábado 07:30–16:30',
      supervisorId: 'sup_obra_02',
      supervisorNombre: 'Arq. Valeria Domínguez Cruz',
      workers: [
        { id: 'emp_o2_01', nombre: 'Alejandro Navarro Díaz', puesto: 'Oficial Albañil', cuadrilla: 'Estructura Norte', salario: 540 },
        { id: 'emp_o2_02', nombre: 'Ricardo Paredes León', puesto: 'Soldador Estructural', cuadrilla: 'Estructura Norte', salario: 640 },
        { id: 'emp_o2_03', nombre: 'Javier Castillo Flores', puesto: 'Fierrero', cuadrilla: 'Estructura Norte', salario: 510 },
        { id: 'emp_o2_04', nombre: 'Eduardo Ríos Pacheco', puesto: 'Electricista', cuadrilla: 'Instalaciones', salario: 580 },
        { id: 'emp_o2_05', nombre: 'Óscar Delgado Luna', puesto: 'Plomero', cuadrilla: 'Instalaciones', salario: 550 },
        { id: 'emp_o2_06', nombre: 'Andrés Herrera Campos', puesto: 'Tablaroquero', cuadrilla: 'Acabados', salario: 520 },
        { id: 'emp_o2_07', nombre: 'Martín Aguilar Reyes', puesto: 'Ayudante General', cuadrilla: 'Acabados', salario: 400 },
      ],
    },
    {
      obraId: 'obra_03',
      jornada: 'Matutino · Lunes a Sábado 08:00–17:00',
      supervisorId: 'sup_obra_03',
      supervisorNombre: 'Ing. Arturo Mendoza Solís',
      workers: [
        { id: 'emp_o3_01', nombre: 'Sergio López Guerrero', puesto: 'Operador Maquinaria', cuadrilla: 'Terracerías', salario: 650 },
        { id: 'emp_o3_02', nombre: 'Francisco Jiménez Mora', puesto: 'Oficial Albañil', cuadrilla: 'Terracerías', salario: 520 },
        { id: 'emp_o3_03', nombre: 'Daniel Bautista Peña', puesto: 'Soldador Estructural', cuadrilla: 'Nave Principal', salario: 630 },
        { id: 'emp_o3_04', nombre: 'Gustavo Romero Nava', puesto: 'Electricista Industrial', cuadrilla: 'Nave Principal', salario: 610 },
        { id: 'emp_o3_05', nombre: 'Iván Cortés Sánchez', puesto: 'Fierrero', cuadrilla: 'Nave Principal', salario: 500 },
        { id: 'emp_o3_06', nombre: 'Jorge Chávez Ibarra', puesto: 'Pintor Industrial', cuadrilla: 'Acabados', salario: 490 },
        { id: 'emp_o3_07', nombre: 'Pablo Soto Carrillo', puesto: 'Ayudante General', cuadrilla: 'Terracerías', salario: 395 },
      ],
    },
  ];

  const out: SeedEmpleadoPayload[] = [];
  for (const g of templates) {
    out.push({
      id: g.supervisorId,
      nombre: g.supervisorNombre,
      puesto: 'Supervisor de Obra',
      cuadrilla: 'Supervisión',
      obraId: g.obraId,
      activo: true,
      perfilFacialRegistrado: true,
      jornada: g.jornada,
      salarioDiario: 850,
      pagoSemanal: 850 * 6,
      diasLaborablesSemana: 6,
      puedeRegistrarGastos: true,
    });
    g.workers.forEach((w, idx) => {
      out.push({
        id: w.id,
        nombre: w.nombre,
        puesto: w.puesto,
        cuadrilla: w.cuadrilla,
        obraId: g.obraId,
        activo: true,
        perfilFacialRegistrado: true,
        jornada: g.jornada,
        salarioDiario: w.salario,
        pagoSemanal: w.salario * 6,
        diasLaborablesSemana: 6,
        puedeRegistrarGastos: idx === 0,
      });
    });
  }
  return out;
}

function parseHhmmToMin(hhmm: string, fallback: number): number {
  const parts = hhmm.split(':');
  if (parts.length < 2) return fallback;
  const h = Number(parts[0]);
  const m = Number(parts[1]);
  if (Number.isNaN(h) || Number.isNaN(m)) return fallback;
  return h * 60 + m;
}

function formatMinHhmm(totalMin: number): string {
  const norm = ((totalMin % (24 * 60)) + 24 * 60) % (24 * 60);
  const h = String(Math.floor(norm / 60)).padStart(2, '0');
  const m = String(norm % 60).padStart(2, '0');
  return `${h}:${m}`;
}

export interface RandomAttendanceBatch {
  asistencias: Record<string, unknown>[];
  solicitudesExtra: Record<string, unknown>[];
  normales: number;
  retardos: number;
  auditorias: number;
  tiemposExtra: number;
}

/**
 * Genera registros aleatorios de Check-In / Check-Out para una fecha específica:
 * - ~80% entrada/salida normal a tiempo
 * - ~20% retardo (y ~15% de esos sin check-out)
 * - ~10% marcados con contingencia 60s para auditoría
 * - Algunos trabajadores con tiempo extra (explícito o salida tardía detectada)
 */
export function buildRandomAttendanceBatch(
  dateIso: string,
  empleados: Empleado[],
  obras: Obra[],
): RandomAttendanceBatch {
  const [yStr, mStr, dStr] = dateIso.split('-');
  const year = Number(yStr) || new Date().getFullYear();
  const month = (Number(mStr) || 1) - 1;
  const day = Number(dStr) || 1;

  const obraMap = new Map(obras.map((o) => [o.id, o]));
  const fallbackObra: Obra = obras[0] ?? {
    id: 'obra_01',
    nombre: 'Residencial El Marqués',
    latitud: 20.5881,
    longitud: -100.3899,
    radioMetros: 100,
    horaEntrada: '08:00',
    horaSalida: '17:00',
    toleranciaAntesMinutos: 15,
    toleranciaDespuesMinutos: 10,
  };

  const asistencias: Record<string, unknown>[] = [];
  const solicitudesExtra: Record<string, unknown>[] = [];
  let normales = 0;
  let retardos = 0;
  let auditorias = 0;
  let tiemposExtra = 0;

  for (const emp of empleados.filter((e) => e.activo !== false)) {
    const obra = obraMap.get(emp.obraId) ?? fallbackObra;
    const entryBase = parseHhmmToMin(obra.horaEntrada || '08:00', 8 * 60);
    const exitBase = parseHhmmToMin(obra.horaSalida || '17:00', 17 * 60);
    const tolAntes = obra.toleranciaAntesMinutos ?? 15;
    const tolDespues = obra.toleranciaDespuesMinutos ?? 10;

    const isNormal = Math.random() < 0.8;
    const needsAudit = Math.random() < 0.1;
    if (needsAudit) auditorias += 1;

    let checkInMin: number;
    if (isNormal) {
      normales += 1;
      const minOffset = -Math.min(tolAntes, 12);
      const maxOffset = Math.max(0, tolDespues - 1);
      const span = Math.max(1, maxOffset - minOffset + 1);
      checkInMin = entryBase + minOffset + Math.floor(Math.random() * span);
    } else {
      retardos += 1;
      checkInMin = entryBase + tolDespues + 6 + Math.floor(Math.random() * 42);
    }

    const checkInDate = new Date(
      year,
      month,
      day,
      Math.floor(checkInMin / 60),
      checkInMin % 60,
      Math.floor(Math.random() * 55),
    );

    const checkInDoc: Record<string, unknown> = {
      empleadoId: emp.id,
      empleadoNombre: emp.nombre,
      obraId: obra.id,
      tipo: 'ENTRADA',
      timestamp: Timestamp.fromDate(checkInDate),
      latitud: obra.latitud + (Math.random() - 0.5) * 0.0002,
      longitud: obra.longitud + (Math.random() - 0.5) * 0.0002,
      distanciaMetros: Number((4 + Math.random() * 28).toFixed(1)),
      confianzaFacial: needsAudit
        ? Number((62 + Math.random() * 14).toFixed(1))
        : Number((91 + Math.random() * 8).toFixed(1)),
      estadoSync: 'SINCRONIZADO',
      requiereAuditoria: needsAudit,
      metodoVerificacion: needsAudit ? 'CONTINGENCIA_60S' : 'FACIAL_3D_DIRECCIONAL',
      origenDispositivo: emp.dispositivoVinculadoId ? 'PERSONAL' : 'KIOSCO',
      esTiempoExtra: false,
    };
    if (needsAudit) {
      checkInDoc.estadoAuditoria = 'PENDIENTE_AUDITORIA';
      checkInDoc.motivoExcepcion = 'Simulación contingencia 60s (modo prueba)';
    }
    asistencias.push(checkInDoc);

    // 15% of late workers simulate missing Check-Out
    const skipCheckout = !isNormal && Math.random() < 0.15;
    if (skipCheckout) continue;

    // ~18% do overtime (half explicit, half auto-detected late check-out)
    const doOvertime = Math.random() < 0.18;
    const isAutoDetectedOt = doOvertime && Math.random() < 0.5;
    const otExtraMin = doOvertime ? 60 + Math.floor(Math.random() * 110) : 0;

    const regularOutMin = isAutoDetectedOt
      ? exitBase + otExtraMin
      : exitBase + Math.floor(Math.random() * 14) - 4;

    const regularOutDate = new Date(
      year,
      month,
      day,
      Math.floor(regularOutMin / 60),
      regularOutMin % 60,
      Math.floor(Math.random() * 55),
    );

    asistencias.push({
      empleadoId: emp.id,
      empleadoNombre: emp.nombre,
      obraId: obra.id,
      tipo: 'SALIDA',
      timestamp: Timestamp.fromDate(regularOutDate),
      latitud: obra.latitud + (Math.random() - 0.5) * 0.0002,
      longitud: obra.longitud + (Math.random() - 0.5) * 0.0002,
      distanciaMetros: Number((5 + Math.random() * 25).toFixed(1)),
      confianzaFacial: Number((92 + Math.random() * 7).toFixed(1)),
      estadoSync: 'SINCRONIZADO',
      requiereAuditoria: false,
      metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
      origenDispositivo: emp.dispositivoVinculadoId ? 'PERSONAL' : 'KIOSCO',
      esTiempoExtra: false,
    });

    if (doOvertime) {
      tiemposExtra += 1;
      const horasExtra = Number((otExtraMin / 60).toFixed(2));
      const nowTs = Timestamp.fromDate(regularOutDate);
      if (isAutoDetectedOt) {
        solicitudesExtra.push({
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          fechaClave: dateIso,
          horasExtra,
          origen: 'DETECTADO_SALIDA_TARDIA',
          estado: 'PENDIENTE_SUPERVISOR',
          horaSalidaEsperada: obra.horaSalida || '17:00',
          horaSalidaReal: formatMinHhmm(regularOutMin),
          creadoEn: nowTs,
          actualizadoEn: nowTs,
        });
      } else {
        const otInMin = regularOutMin + 10;
        const otOutMin = otInMin + otExtraMin;
        const otInDate = new Date(
          year,
          month,
          day,
          Math.floor(otInMin / 60),
          otInMin % 60,
          10,
        );
        const otOutDate = new Date(
          year,
          month,
          day,
          Math.floor(otOutMin / 60),
          otOutMin % 60,
          20,
        );

        asistencias.push({
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          tipo: 'ENTRADA',
          timestamp: Timestamp.fromDate(otInDate),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 8.5,
          confianzaFacial: 95.4,
          estadoSync: 'SINCRONIZADO',
          requiereAuditoria: false,
          metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
          origenDispositivo: 'KIOSCO',
          esTiempoExtra: true,
        });
        asistencias.push({
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          tipo: 'SALIDA',
          timestamp: Timestamp.fromDate(otOutDate),
          latitud: obra.latitud,
          longitud: obra.longitud,
          distanciaMetros: 9.1,
          confianzaFacial: 94.8,
          estadoSync: 'SINCRONIZADO',
          requiereAuditoria: false,
          metodoVerificacion: 'FACIAL_3D_DIRECCIONAL',
          origenDispositivo: 'KIOSCO',
          esTiempoExtra: true,
        });

        solicitudesExtra.push({
          empleadoId: emp.id,
          empleadoNombre: emp.nombre,
          obraId: obra.id,
          fechaClave: dateIso,
          horasExtra,
          origen: 'EXPLICITO',
          estado: 'PENDIENTE_SUPERVISOR',
          horaSalidaEsperada: obra.horaSalida || '17:00',
          horaSalidaReal: formatMinHhmm(otOutMin),
          creadoEn: Timestamp.fromDate(otOutDate),
          actualizadoEn: Timestamp.fromDate(otOutDate),
        });
      }
    }
  }

  return {
    asistencias,
    solicitudesExtra,
    normales,
    retardos,
    auditorias,
    tiemposExtra,
  };
}

const RANDOM_FIRST_NAMES = [
  'Adrián', 'Alan', 'Alberto', 'Alejandro', 'Andrés', 'Ángel', 'Antonio', 'Arturo',
  'Bernardo', 'Brayan', 'Carlos', 'César', 'Cristian', 'Daniel', 'David', 'Diego',
  'Edgar', 'Eduardo', 'Emiliano', 'Enrique', 'Erick', 'Esteban', 'Fabián', 'Felipe',
  'Fernando', 'Francisco', 'Gabriel', 'Gerardo', 'Gustavo', 'Héctor', 'Hugo', 'Ignacio',
  'Isaac', 'Israel', 'Iván', 'Jaime', 'Javier', 'Jesús', 'Joel', 'Jorge',
  'José Luis', 'Juan Pablo', 'Julio', 'Kevin', 'Leonardo', 'Luis Ángel', 'Manuel', 'Marco',
  'Mario', 'Martín', 'Mateo', 'Mauricio', 'Miguel', 'Néstor', 'Noé', 'Omar',
  'Óscar', 'Pablo', 'Pedro', 'Rafael', 'Ramiro', 'Raúl', 'Ricardo', 'Roberto',
  'Rodrigo', 'Rubén', 'Salvador', 'Samuel', 'Santiago', 'Saúl', 'Sergio', 'Tomás',
  'Ulises', 'Víctor',
];

const RANDOM_LAST_NAMES = [
  'Aguilar', 'Alvarado', 'Álvarez', 'Bautista', 'Cabrera', 'Campos', 'Carrillo', 'Castillo',
  'Castro', 'Chávez', 'Contreras', 'Cortés', 'Cruz', 'Delgado', 'Díaz', 'Domínguez',
  'Espinoza', 'Estrada', 'Flores', 'Fuentes', 'García', 'Gómez', 'González', 'Guerrero',
  'Gutiérrez', 'Guzmán', 'Hernández', 'Herrera', 'Ibarra', 'Jiménez', 'Juárez', 'León',
  'López', 'Luna', 'Martínez', 'Medina', 'Méndez', 'Mendoza', 'Meza', 'Molina',
  'Mora', 'Morales', 'Moreno', 'Muñoz', 'Nava', 'Navarro', 'Núñez', 'Ortega',
  'Ortiz', 'Pacheco', 'Padilla', 'Paredes', 'Peña', 'Pérez', 'Ramírez', 'Ramos',
  'Reyes', 'Ríos', 'Rivera', 'Robles', 'Rodríguez', 'Rojas', 'Romero', 'Rosales',
  'Ruiz', 'Salazar', 'Sánchez', 'Sandoval', 'Santana', 'Silva', 'Solís', 'Soto',
  'Suárez', 'Torres', 'Valdez', 'Valencia', 'Vargas', 'Vázquez', 'Vega', 'Velázquez',
];

const DEFAULT_RANDOM_PUESTOS = [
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

const DEFAULT_RANDOM_CUADRILLAS = [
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

export function buildRandomWorkersPerObra(
  obras: Obra[],
  countPerObra = 7,
  puestosCatalogo?: string[],
  cuadrillasCatalogo?: string[],
): Omit<SeedEmpleadoPayload, 'id'>[] {
  const targetObras: Obra[] =
    obras.length > 0
      ? obras
      : [
          {
            id: 'obra_01',
            nombre: 'Residencial El Marqués',
            latitud: 20.5881,
            longitud: -100.3899,
            radioMetros: 100,
            horaEntrada: '08:00',
            horaSalida: '17:00',
            toleranciaAntesMinutos: 15,
            toleranciaDespuesMinutos: 10,
          },
        ];

  const filteredPuestos = (puestosCatalogo ?? []).filter(
    (p) => !p.toLowerCase().includes('supervisor'),
  );
  const puestosPool =
    filteredPuestos.length > 0 ? filteredPuestos : DEFAULT_RANDOM_PUESTOS;
  const cuadrillasPool =
    cuadrillasCatalogo && cuadrillasCatalogo.length > 0
      ? cuadrillasCatalogo
      : DEFAULT_RANDOM_CUADRILLAS;

  const used = new Set<string>();
  const pickUniqueName = (): string => {
    for (let tries = 0; tries < 40; tries += 1) {
      const f = RANDOM_FIRST_NAMES[Math.floor(Math.random() * RANDOM_FIRST_NAMES.length)];
      const l1 = RANDOM_LAST_NAMES[Math.floor(Math.random() * RANDOM_LAST_NAMES.length)];
      let l2 = RANDOM_LAST_NAMES[Math.floor(Math.random() * RANDOM_LAST_NAMES.length)];
      if (l2 === l1) {
        l2 = RANDOM_LAST_NAMES[(RANDOM_LAST_NAMES.indexOf(l1) + 1) % RANDOM_LAST_NAMES.length];
      }
      const full = `${f} ${l1} ${l2}`;
      if (!used.has(full)) {
        used.add(full);
        return full;
      }
    }
    return `Trabajador ${used.size + 1}`;
  };

  const out: Omit<SeedEmpleadoPayload, 'id'>[] = [];
  for (const obra of targetObras) {
    const jornada = `Matutino · Lunes a Sábado ${obra.horaEntrada || '08:00'}–${obra.horaSalida || '17:00'}`;
    for (let i = 0; i < countPerObra; i += 1) {
      const puesto = puestosPool[Math.floor(Math.random() * puestosPool.length)];
      const cuadrilla = cuadrillasPool[Math.floor(Math.random() * cuadrillasPool.length)];
      const salarioDiario = 390 + Math.floor(Math.random() * 32) * 10;
      out.push({
        nombre: pickUniqueName(),
        puesto,
        cuadrilla,
        obraId: obra.id,
        activo: true,
        perfilFacialRegistrado: true,
        jornada,
        salarioDiario,
        pagoSemanal: salarioDiario * 6,
        diasLaborablesSemana: 6,
        puedeRegistrarGastos: i === 0,
      });
    }
  }
  return out;
}
