export type WebRole = 'admin' | 'dev';

export interface WebUser {
  uid: string;
  email: string;
  role: WebRole;
  displayName: string;
}

export interface Obra {
  id: string;
  nombre: string;
  latitud: number;
  longitud: number;
  radioMetros: number;
  horaEntrada: string;
  horaSalida: string;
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
}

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
}

export interface EnrichedAsistencia extends Asistencia {
  obraNombre: string;
  puesto: string;
  cuadrilla: string;
  horaEntradaEsperada: string;
  esRetardo: boolean;
  minutosRetardo: number;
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

