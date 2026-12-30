export type WebRole = 'admin' | 'dev';

export interface WebUser {
  uid: string;
  email: string;
  role: WebRole;
  displayName: string;
}

export interface CompanyLicense {
  companyId: string;
  nombre: string;
  licensePlan: 'starter' | 'pro' | 'enterprise';
  licenseStatus: 'active' | 'trial' | 'suspended' | 'expired';
  isActive: boolean;
  maxEmployees: number;
  expirationDate: Date;
  basePriceMxn: number;
  ivaRate: number;
}

export interface Obra {
  id: string;
  nombre: string;
  latitud: number;
  longitud: number;
  radioMetros: number;
  horaEntrada: string;
  horaSalida: string;
  toleranciaAntesMinutos?: number;
  toleranciaDespuesMinutos?: number;
}

export interface Empleado {
  id: string;
  nombre: string;
  puesto: string;
  cuadrilla: string;
  obraId: string;
  activo: boolean;
  perfilFacialRegistrado: boolean;
  hasFaceDescriptor: boolean;
  fotoBase64?: string;
  direccion?: string;
  telefono?: string;
  jornada?: string;
  numeroImss?: string;
  vacacionesDisponibles?: number;
  permisosResumen?: string;
  contactoEmergenciaNombre?: string;
  contactoEmergenciaTelefono?: string;
  salarioDiario?: number;
  pagoSemanal?: number;
  diasLaborablesSemana?: number;
  puedeRegistrarGastos?: boolean;
  dispositivoVinculadoId?: string;
  dispositivoVinculadoNombre?: string;
  dispositivoVinculadoFecha?: Date;
}

export interface BitacoraActivoItem {
  id: string;
  tipo: string; // Asignación | Combustible | Falla | Refacción | Mantenimiento | Petición de Dinero | Ticket de Compra
  descripcion: string;
  kilometraje?: number;
  costo?: number;
  fechaIso: string;
}

export interface MedicionCombustible {
  id: string;
  fechaIso: string;
  empleadoId?: string;
  empleadoNombre: string;
  nivelAnteriorPct: number;
  nivelNuevoPct: number;
  kmAnterior: number;
  kmNuevo: number;
  consumoPorcentaje: number;
  litrosEstimados: number;
  anomalia: boolean;
  motivoAnomalia?: string;
}

export interface FuelEvaluation {
  consumoPorcentaje: number;
  deltaKm: number;
  litrosEstimados: number;
  litrosPor100Km?: number;
  anomalia: boolean;
  tipoAlerta?: 'COMBUSTIBLE_ANOMALO' | 'KILOMETRAJE_ANOMALO';
  motivo?: string;
}

export function evaluateFuelReading(params: {
  nivelAnteriorPct: number;
  nivelNuevoPct: number;
  kmAnterior: number;
  kmNuevo: number;
  capacidadLitros?: number;
  consumoEsperadoPor100Km?: number;
}): FuelEvaluation {
  const prevPct = Math.min(100, Math.max(0, params.nivelAnteriorPct));
  const nextPct = Math.min(100, Math.max(0, params.nivelNuevoPct));
  const cap = params.capacidadLitros && params.capacidadLitros > 0 ? params.capacidadLitros : 65;
  const expected =
    params.consumoEsperadoPor100Km && params.consumoEsperadoPor100Km > 0
      ? params.consumoEsperadoPor100Km
      : 14;
  const deltaKm = params.kmNuevo - params.kmAnterior;
  const consumoPct = prevPct > nextPct ? prevPct - nextPct : 0;
  const litros = (consumoPct / 100) * cap;

  if (deltaKm < 0) {
    return {
      consumoPorcentaje: Number(consumoPct.toFixed(1)),
      deltaKm: Number(deltaKm.toFixed(1)),
      litrosEstimados: Number(litros.toFixed(1)),
      anomalia: true,
      tipoAlerta: 'KILOMETRAJE_ANOMALO',
      motivo: `Kilometraje menor al registro previo (${Math.round(params.kmNuevo)} vs ${Math.round(params.kmAnterior)} km).`,
    };
  }

  if (consumoPct >= 15 && deltaKm <= 5) {
    return {
      consumoPorcentaje: Number(consumoPct.toFixed(1)),
      deltaKm: Number(deltaKm.toFixed(1)),
      litrosEstimados: Number(litros.toFixed(1)),
      anomalia: true,
      tipoAlerta: 'COMBUSTIBLE_ANOMALO',
      motivo: `Caída de ${Math.round(consumoPct)}% del tanque (~${litros.toFixed(1)} L) con solo ${deltaKm.toFixed(1)} km recorridos.`,
    };
  }

  let lPer100: number | undefined;
  if (deltaKm > 5 && litros > 0) {
    lPer100 = (litros / deltaKm) * 100;
    if (lPer100 > expected * 1.5) {
      return {
        consumoPorcentaje: Number(consumoPct.toFixed(1)),
        deltaKm: Number(deltaKm.toFixed(1)),
        litrosEstimados: Number(litros.toFixed(1)),
        litrosPor100Km: Number(lPer100.toFixed(1)),
        anomalia: true,
        tipoAlerta: 'COMBUSTIBLE_ANOMALO',
        motivo: `Consumo excesivo: ${lPer100.toFixed(1)} L/100km (${Math.round(consumoPct)}% del tanque en ${Math.round(deltaKm)} km; esperado ≤ ${Math.round(expected * 1.5)} L/100km).`,
      };
    }
  }

  return {
    consumoPorcentaje: Number(consumoPct.toFixed(1)),
    deltaKm: Number(deltaKm.toFixed(1)),
    litrosEstimados: Number(litros.toFixed(1)),
    litrosPor100Km: lPer100 !== undefined ? Number(lPer100.toFixed(1)) : undefined,
    anomalia: false,
  };
}

export interface Activo {
  id: string;
  nombre: string;
  categoria: string;
  placasSerie: string;
  obraId: string;
  responsableId?: string;
  responsableNombre?: string;
  kilometrajeActual: number;
  estado: string;
  fallasActuales?: string;
  refaccionesPendientes?: string;
  fotoBase64?: string;
  actualizadoEn: Date;
  nivelTanquePorcentaje?: number;
  capacidadTanqueLitros?: number;
  consumoEsperadoPor100Km?: number;
  ultimoConsumoPorcentaje?: number;
  alertaAnomalia?: boolean;
  motivoAnomalia?: string;
  ultimaMedicionFecha?: Date;
  historial?: BitacoraActivoItem[];
  historialCombustible?: MedicionCombustible[];
}

export interface AlertaAdmin {
  id: string;
  tipo: 'COMBUSTIBLE_ANOMALO' | 'KILOMETRAJE_ANOMALO' | 'ACTIVO_FALLA' | 'GENERAL' | string;
  titulo: string;
  mensaje: string;
  severidad: 'alta' | 'media' | 'baja' | string;
  activoId?: string;
  activoNombre?: string;
  empleadoId?: string;
  empleadoNombre?: string;
  obraId?: string;
  leida: boolean;
  fecha: Date;
  resueltaPor?: string;
  fechaResolucion?: Date;
}

export interface ConfigNotificaciones {
  frecuencia: 'INMEDIATA' | 'DIARIA' | 'SEMANAL' | 'DESACTIVADA';
  horaResumen: string;
  diaResumenSemanal: string;
  incluirRetardos: boolean;
  incluirFaltasSalida: boolean;
  incluirAuditorias60s: boolean;
  incluirAnomaliasCombustible: boolean;
  pushHabilitado: boolean;
}

export const DEFAULT_CONFIG_NOTIFICACIONES: ConfigNotificaciones = {
  frecuencia: 'DIARIA',
  horaResumen: '19:00',
  diaResumenSemanal: 'Viernes',
  incluirRetardos: true,
  incluirFaltasSalida: true,
  incluirAuditorias60s: true,
  incluirAnomaliasCombustible: true,
  pushHabilitado: true,
};

export interface GastoTicket {
  id: string;
  empleadoId: string;
  empleadoNombre: string;
  obraId: string;
  concepto: string;
  categoria: string;
  monto: number;
  requiereFactura: boolean;
  rfcFactura?: string;
  estado: string;
  notaAdmin?: string;
  fotoTicketBase64?: string;
  fecha: Date;
  activoId?: string;
  activoNombre?: string;
  tipoGasto?: 'TICKET_COMPRA' | 'PETICION_DINERO';
}

export type EstadoMetaObra = 'pendiente' | 'en_curso' | 'completado';
export type EstadoSubtareaAvance =
  | 'pendiente'
  | 'en_curso'
  | 'evidencia_enviada'
  | 'validada'
  | 'rechazada';

export type TipoBitacoraSubtarea =
  | 'AVANCE'
  | 'TERMINACION'
  | 'COMENTARIO'
  | 'VALIDACION'
  | 'CORRECCION';

export interface BitacoraSubtareaItem {
  id: string;
  fecha: Date;
  autorRol: 'ADMIN' | 'SUPERVISOR';
  autorNombre: string;
  tipo: TipoBitacoraSubtarea;
  nota: string;
  fotoBase64?: string;
}

export interface SubtareaAvance {
  id: string;
  titulo: string;
  fechaLimite: Date;
  estado: EstadoSubtareaAvance;
  evidenciaFotoBase64?: string;
  evidenciaNota?: string;
  enviadoPor?: string;
  fechaEvidencia?: Date;
  notaAdmin?: string;
  fechaValidacion?: Date;
  bitacora?: BitacoraSubtareaItem[];
}

export interface AvanceObra {
  id: string;
  obraId: string;
  titulo: string;
  fasePlaneacion: string;
  periodo: string;
  porcentajeReal: number;
  porcentajePlaneado: number;
  descripcion: string;
  reportadoPor: string;
  fotoBase64?: string;
  estado?: EstadoMetaObra;
  fecha: Date;
  fechaLimite?: Date;
  subtareas?: SubtareaAvance[];
}

export function subtareaHasEvidence(sub: SubtareaAvance): boolean {
  if (sub.estado === 'evidencia_enviada') return true;
  if (sub.evidenciaFotoBase64 && sub.evidenciaFotoBase64.trim().length > 0) return true;
  if (sub.evidenciaNota && sub.evidenciaNota.trim().length > 0) return true;
  return (sub.bitacora ?? []).some(
    (b) =>
      b.autorRol === 'SUPERVISOR' &&
      (Boolean(b.fotoBase64 && b.fotoBase64.trim()) || b.nota.trim().length > 0),
  );
}

export function computeAvanceAutoProgress(subtareas: SubtareaAvance[]): {
  porcentajeReal: number;
  estado: EstadoMetaObra;
} {
  if (!subtareas.length) {
    return { porcentajeReal: 0, estado: 'pendiente' };
  }
  const validated = subtareas.filter((s) => s.estado === 'validada').length;
  const hasActivity = subtareas.some(
    (s) =>
      s.estado === 'evidencia_enviada' ||
      s.estado === 'en_curso' ||
      subtareaHasEvidence(s),
  );
  const porcentajeReal = Math.round((validated / subtareas.length) * 100);
  const estado: EstadoMetaObra =
    validated >= subtareas.length
      ? 'completado'
      : validated > 0 || hasActivity
        ? 'en_curso'
        : 'pendiente';
  return { porcentajeReal, estado };
}

export function formatSubtareaCountdown(fechaLimite: Date, estado: EstadoSubtareaAvance): {
  label: string;
  overdue: boolean;
} {
  if (estado === 'validada') return { label: 'Completada', overdue: false };
  const diffMs = fechaLimite.getTime() - Date.now();
  if (diffMs < 0) {
    const absHours = Math.floor(Math.abs(diffMs) / 3600000);
    const absDays = Math.floor(absHours / 24);
    if (absDays >= 1) return { label: `Atrasada ${absDays}d`, overdue: true };
    if (absHours >= 1) return { label: `Atrasada ${absHours}h`, overdue: true };
    return { label: 'Vencida', overdue: true };
  }
  const totalHours = Math.floor(diffMs / 3600000);
  const days = Math.floor(totalHours / 24);
  const remHours = totalHours % 24;
  if (days >= 1) {
    return {
      label: remHours > 0 ? `Faltan ${days}d ${remHours}h` : `Faltan ${days}d`,
      overdue: false,
    };
  }
  if (totalHours >= 1) return { label: `Faltan ${totalHours}h`, overdue: false };
  const mins = Math.max(1, Math.floor(diffMs / 60000));
  return { label: `Vence en ${mins}m`, overdue: false };
}

export interface MensajeObra {
  id: string;
  obraId: string;
  autorRol: 'ADMIN' | 'SUPERVISOR';
  autorNombre: string;
  texto: string;
  fotoBase64?: string;
  fecha: Date;
}

export interface SolicitudCambio {
  id: string;
  tipo: 'OBRA_CONFIG' | 'EMPLEADO_CREAR' | 'EMPLEADO_EDITAR' | 'EMPLEADO_BIOMETRIA' | string;
  obraId: string;
  targetId: string;
  resumen: string;
  datosAnteriores: Record<string, unknown>;
  datosPropuestos: Record<string, unknown>;
  solicitadoPor: string;
  estado: 'PENDIENTE' | 'APROBADA' | 'RECHAZADA' | string;
  fechaSolicitud: Date;
  resueltoPor?: string;
  notaAdmin?: string;
  fechaResolucion?: Date;
}

export interface Asistencia {
  id: string;
  empleadoId: string;
  empleadoNombre: string;
  obraId: string;
  tipo: 'ENTRADA' | 'SALIDA';
  timestamp: Date;
  latitud: number;
  longitud: number;
  distanciaMetros: number;
  confianzaFacial: number;
  estadoSync: string;
  editadoPor?: string;
  motivoAuditoria?: string;
  fechaEdicion?: Date;
  requiereAuditoria?: boolean;
  estadoAuditoria?: string;
  motivoExcepcion?: string;
  fotoEvidenciaBase64?: string;
  origenDispositivo?: 'PERSONAL' | 'KIOSCO';
  esTiempoExtra?: boolean;
}

export interface EventualidadNota {
  eventualidadId: string;
  empleadoId?: string;
  empleadoNombre?: string;
  obraId?: string;
  tipo?: string;
  fechaIso?: string;
  comentarioSupervisor?: string;
  comentarioAdmin?: string;
  descartada?: boolean;
  actualizadoPor?: string;
  actualizadoEn: Date;
}

export type EstadoTiempoExtra =
  | 'PENDIENTE_SUPERVISOR'
  | 'PENDIENTE_ADMIN'
  | 'APROBADO'
  | 'RECHAZADO';

export interface SolicitudTiempoExtra {
  id: string;
  empleadoId: string;
  empleadoNombre: string;
  obraId: string;
  fechaClave: string;
  horasExtra: number;
  origen: 'EXPLICITO' | 'DETECTADO_SALIDA_TARDIA';
  estado: EstadoTiempoExtra;
  comentarioSupervisor?: string;
  comentarioAdmin?: string;
  destinatarioComentarioAdmin?: 'SUPERVISOR' | 'TRABAJADOR';
  revisadoPorSupervisor?: string;
  resueltoPorAdmin?: string;
  horaSalidaEsperada?: string;
  horaSalidaReal?: string;
  asistenciaId?: string;
  creadoEn: Date;
  actualizadoEn: Date;
}

export interface EnrichedAsistencia extends Asistencia {
  obraNombre: string;
  puesto: string;
  cuadrilla: string;
  horaEntradaEsperada: string;
  esRetardo: boolean;
  minutosRetardo: number;
  esAnticipado?: boolean;
  minutosAnticipado?: number;
}

export type DatePreset = 'today' | 'week' | 'month' | 'all' | 'custom';

export interface FilterState {
  preset: DatePreset;
  startDate: string; // YYYY-MM-DD
  endDate: string; // YYYY-MM-DD
  obraId: string; // 'ALL' or obra.id
  cuadrilla: string; // 'ALL' or cuadrilla name
  empleadoId: string; // 'ALL' or empleado.id
  tipo: 'ALL' | 'ENTRADA' | 'SALIDA';
}

export type TicketPriority = 'Baja' | 'Media' | 'Alta' | 'Crítica';
export type TicketStatus = 'Abierto' | 'En Progreso' | 'En Revisión' | 'Resuelto';
export type TicketCategory = 'Mejora' | 'Bug' | 'Mantenimiento' | 'Seguridad';

export interface TicketComment {
  id: string;
  autorEmail: string;
  autorRol: WebRole;
  mensaje: string;
  fecha: string; // ISO string
}

export interface DevTicket {
  id: string;
  titulo: string;
  modulo: string;
  tipo: TicketCategory;
  prioridad: TicketPriority;
  estado: TicketStatus;
  descripcion: string;
  creadoPor: string;
  creadoPorRol: WebRole;
  fechaCreacion: Date;
  fechaActualizacion: Date;
  comentarios: TicketComment[];
}

// ==================== DEV-ONLY SPRINTS & SDLC STUDIO ====================

export type SdlcStageKey =
  | 'requisitos'
  | 'arquitectura'
  | 'diseno'
  | 'desarrollo'
  | 'pruebas'
  | 'despliegue';

export type StageStatus = 'Pendiente' | 'En Progreso' | 'Completado' | 'Bloqueado';
export type StageOwner = 'Luis' | 'Antigravity AI' | 'Ambos';

export interface SdlcStage {
  key: SdlcStageKey;
  label: string;
  estado: StageStatus;
  responsable: StageOwner;
  notas: string;
  actualizadoEn: string; // ISO
}

export type SprintStatus = 'Planificado' | 'Activo' | 'Completado';

export interface SprintItem {
  id: string;
  codigo: string; // e.g. CC-101
  titulo: string;
  modulo: string;
  prioridad: TicketPriority;
  puntos: number;
  origen: 'Luis' | 'Propuesta AI';
  versionObjetivo: string;
  requisitosResumen: string;
  criteriosAceptacion: string;
  etapas: SdlcStage[];
  creadoEn: string; // ISO
  actualizadoEn: string; // ISO
}

export interface DevSprint {
  id: string;
  nombre: string;
  objetivo: string;
  versionMeta: string;
  estado: SprintStatus;
  fechaInicio: string; // YYYY-MM-DD
  fechaFin: string; // YYYY-MM-DD
  items: SprintItem[];
  creadoEn: string;
  actualizadoEn: string;
}

export interface AgentProposal {
  id: string;
  titulo: string;
  modulo: string;
  prioridad: TicketPriority;
  puntos: number;
  versionSugerida: string;
  problema: string;
  solucionPropuesta: string;
  impactoArquitectura: string;
  criteriosAceptacion: string;
}

export type BacklogColumn = 'todo' | 'in_progress' | 'done';

export type BacklogTargetUser =
  | 'Trabajador'
  | 'Supervisor'
  | 'Administrador'
  | 'Dev'
  | 'General';

export interface BacklogTask {
  id: string;
  code: string;
  title: string;
  column: BacklogColumn;
  isMvp: boolean;
  module: string;
  targetUser: BacklogTargetUser;
  targetTab: string;
  comments?: string;
  testSteps: string;
  priorityOrder: number;
  sprintTag?: string;
  companyId?: string;
  updatedAt?: string;
}

export interface PrdSection {
  title: string;
  bullets: string[];
}

export interface PrdChecklistItem {
  id: string;
  done: boolean;
  label: string;
}

export interface PrdDocument {
  raw: string;
  sections: PrdSection[];
  checklist: PrdChecklistItem[];
}

// ==================== CATÁLOGOS MAESTROS DE OPERACIÓN ====================

export interface TurnoCatalogo {
  id: string;
  nombre: string;
  dias: string;
  horaEntrada: string; // HH:mm
  horaSalida: string; // HH:mm
}

export interface CatalogosOperacion {
  puestos: string[];
  cuadrillas: string[];
  turnos: TurnoCatalogo[];
}

export const DEFAULT_CATALOGOS_OPERACION: CatalogosOperacion = {
  puestos: [
    'Residente de Obra',
    'Maestro Albañil',
    'Oficial Albañil',
    'Ayudante General',
    'Fierrero',
    'Carpintero de Obra Negra',
    'Electricista',
    'Plomero',
    'Operador de Maquinaria',
  ],
  cuadrillas: ['Cuadrilla A', 'Cuadrilla B', 'Cuadrilla C', 'Instalaciones'],
  turnos: [
    {
      id: 'turno_matutino',
      nombre: 'Matutino',
      dias: 'Lunes a Sábado',
      horaEntrada: '08:00',
      horaSalida: '17:00',
    },
    {
      id: 'turno_temprano',
      nombre: 'Obra Temprano',
      dias: 'Lunes a Sábado',
      horaEntrada: '07:00',
      horaSalida: '16:00',
    },
    {
      id: 'turno_vespertino',
      nombre: 'Vespertino',
      dias: 'Lunes a Sábado',
      horaEntrada: '13:00',
      horaSalida: '21:00',
    },
    {
      id: 'turno_admin',
      nombre: 'Administrativo',
      dias: 'Lunes a Viernes',
      horaEntrada: '09:00',
      horaSalida: '18:30',
    },
  ],
};

export function formatTurnoLabel(t: TurnoCatalogo): string {
  return `${t.nombre} · ${t.dias} ${t.horaEntrada}–${t.horaSalida}`;
}

