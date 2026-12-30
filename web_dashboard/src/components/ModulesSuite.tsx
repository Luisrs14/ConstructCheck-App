import { Fragment, useEffect, useMemo, useState, type ChangeEvent, type CSSProperties, type FormEvent } from 'react';
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';
import {
  AlertTriangle,
  ArrowRight,
  ArrowRightLeft,
  BarChart3,
  Camera,
  Check,
  ChevronDown,
  ChevronUp,
  ClipboardCopy,
  Clock,
  Database,
  Eye,
  FolderKanban,
  Fuel,
  MapPin,
  MessageSquare,
  MoreHorizontal,
  Pencil,
  Plus,
  Receipt,
  RotateCcw,
  Save,
  Send,
  Settings2,
  Smartphone,
  Sparkles,
  Trash2,
  Truck,
  Unlink,
  Users,
  Wrench,
  X,
} from 'lucide-react';
import { db, DEFAULT_COMPANY_ID } from '../firebase';
import { DEMO_ACTIVOS_SEED, DEMO_GASTOS_SEED } from '../data/demoCatalogSeed';
import { CatalogosOperacionPanel } from './CatalogosOperacionPanel';
import { sanitizeText, validateImageFile } from '../utils/security';
import {
  computeAvanceAutoProgress,
  evaluateFuelReading,
  formatSubtareaCountdown,
  formatTurnoLabel,
  subtareaHasEvidence,
  type Activo,
  type AlertaAdmin,
  type Asistencia,
  type AvanceObra,
  type BitacoraActivoItem,
  type BitacoraSubtareaItem,
  type CatalogosOperacion,
  type Empleado,
  type EstadoMetaObra,
  type GastoTicket,
  type MedicionCombustible,
  type MensajeObra,
  type Obra,
  type SubtareaAvance,
  type WebUser,
} from '../types';

export type WebTab =
  | 'hub'
  | 'obras'
  | 'aprobaciones'
  | 'analytics'
  | 'nominas'
  | 'rh'
  | 'activos'
  | 'gastos'
  | 'avances'
  | 'licencia'
  | 'dev'
  | 'sprints'
  | 'emulator';

export const MODULES_FIRESTORE_RULES = `// Usa el archivo firestore.rules en la raíz del repositorio:
// npx firebase-tools deploy --only firestore:rules --project constructcheck-uvm
match /solicitudes_cambio/{docId} {
  allow read: if request.auth != null;
  allow create: if request.auth != null && request.resource.data.estado == 'PENDIENTE';
  allow update, delete: if request.auth != null
    && request.auth.token.email is string
    && request.auth.token.email.lower().matches('^admin@.*');
}
match /activos/{docId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /gastos_tickets/{docId} {
  allow read, create: if request.auth != null;
  allow update, delete: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /avances_obra/{docId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /dev_sprints/{sprintId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && request.auth.token.email.lower().matches('^dev@.*');
}`;

/** Resize uploaded image in browser canvas to a compact JPEG base64 string (enforces strict JPEG/PNG MIME + 5 MB cap). */
async function compressImageFileToBase64(file: File, maxDim = 720, quality = 0.65): Promise<string> {
  const validationError = await validateImageFile(file);
  if (validationError) {
    throw new Error(validationError);
  }
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('No se pudo leer la imagen.'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('Formato de imagen inválido.'));
      img.onload = () => {
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
        const canvas = document.createElement('canvas');
        canvas.width = Math.max(1, Math.round(img.width * scale));
        canvas.height = Math.max(1, Math.round(img.height * scale));
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          reject(new Error('Canvas no disponible.'));
          return;
        }
        ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
        const dataUrl = canvas.toDataURL('image/jpeg', quality);
        const commaIdx = dataUrl.indexOf(',');
        resolve(commaIdx >= 0 ? dataUrl.slice(commaIdx + 1) : dataUrl);
      };
      img.src = String(reader.result ?? '');
    };
    reader.readAsDataURL(file);
  });
}

function toImgSrc(raw?: string): string | null {
  if (!raw) return null;
  if (raw.startsWith('data:image')) return raw;
  return `data:image/jpeg;base64,${raw}`;
}

function PermissionsBanner({
  missingPermission,
}: {
  missingPermission: boolean;
}) {
  const [copied, setCopied] = useState(false);
  if (!missingPermission) return null;

  const copyRules = async () => {
    try {
      await navigator.clipboard.writeText(MODULES_FIRESTORE_RULES);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2200);
    } catch {
      // Ignore clipboard failures
    }
  };

  return (
    <div className="sdlc-sync-banner">
      <div className="sdlc-sync-info">
        <Database size={16} aria-hidden="true" />
        <span>
          Firebase requiere reglas para las colecciones nuevas (<code>activos</code>, <code>gastos_tickets</code>, <code>avances_obra</code>). Copia y publícalas en Firestore Rules.
        </span>
      </div>
      <button type="button" className="btn btn-outline" onClick={() => void copyRules()}>
        {copied ? (
          <>
            <Check size={15} aria-hidden="true" /> Copiadas
          </>
        ) : (
          <>
            <ClipboardCopy size={15} aria-hidden="true" /> Reglas
          </>
        )}
      </button>
    </div>
  );
}

/* ==================== 1. ADMIN HUB (VIDEO 1: HERO + VISUAL METERS + GROUPED + ONE COLOR) ==================== */

interface AdminHubProps {
  user: WebUser;
  obras: Obra[];
  empleados: Empleado[];
  asistencias?: Asistencia[];
  totalAsistencias: number;
  activos: Activo[];
  gastos: GastoTicket[];
  avances: AvanceObra[];
  pendingSolicitudes: number;
  pendingTiempoExtra?: number;
  openTickets: number;
  onNavigate: (tab: WebTab) => void;
  onOpenObra?: (obraId: string) => void;
}

export function AdminHubView({
  user,
  obras,
  empleados,
  asistencias = [],
  totalAsistencias,
  activos,
  gastos,
  avances,
  pendingSolicitudes,
  pendingTiempoExtra = 0,
  openTickets,
  onNavigate,
  onOpenObra,
}: AdminHubProps) {
  const rhComplete = useMemo(
    () => empleados.filter((e) => Boolean(e.numeroImss && e.numeroImss.trim())).length,
    [empleados],
  );
  const activosFalla = useMemo(
    () => activos.filter((a) => a.estado !== 'Operativo').length,
    [activos],
  );
  const gastosPendientes = useMemo(
    () => gastos.filter((g) => g.estado === 'Pendiente').length,
    [gastos],
  );
  const montoPendiente = useMemo(
    () =>
      gastos
        .filter((g) => g.estado === 'Pendiente')
        .reduce((acc, g) => acc + g.monto, 0),
    [gastos],
  );

  // Video 1 Rule 1 & 2 ("Pick a Hero" + "Show it, don't chart it"):
  // Live visual presence & progress meters for every active construction site
  const sitePulse = useMemo(() => {
    const now = new Date();
    const isToday = (d: Date) =>
      d.getFullYear() === now.getFullYear() &&
      d.getMonth() === now.getMonth() &&
      d.getDate() === now.getDate();

    const todayEntriesByObra = new Map<string, Set<string>>();
    for (const a of asistencias) {
      if (a.tipo === 'ENTRADA' && isToday(a.timestamp)) {
        const set = todayEntriesByObra.get(a.obraId) ?? new Set<string>();
        set.add(a.empleadoId);
        todayEntriesByObra.set(a.obraId, set);
      }
    }

    return obras.map((o) => {
      const assigned = empleados.filter((e) => e.obraId === o.id && e.activo).length;
      const present = todayEntriesByObra.get(o.id)?.size ?? 0;
      const presencePct = assigned > 0 ? Math.min(100, Math.round((present / assigned) * 100)) : 0;
      const siteAvances = avances.filter((av) => av.obraId === o.id);
      const avgProgress =
        siteAvances.length > 0
          ? Math.round(
              siteAvances.reduce((acc, av) => {
                const pct = av.subtareas?.length
                  ? computeAvanceAutoProgress(av.subtareas).porcentajeReal
                  : av.porcentajeReal;
                return acc + pct;
              }, 0) / siteAvances.length,
            )
          : 0;
      return {
        obra: o,
        assigned,
        present,
        presencePct,
        avgProgress,
        metasCount: siteAvances.length,
      };
    });
  }, [obras, empleados, asistencias, avances]);

  const totalPresentToday = useMemo(
    () => sitePulse.reduce((acc, s) => acc + s.present, 0),
    [sitePulse],
  );
  const totalActiveStaff = useMemo(
    () => empleados.filter((e) => e.activo).length,
    [empleados],
  );

  // Video 1 Rule 4 ("One color — save the alert accent for the ONE thing that needs you")
  const priorityAction = useMemo<{
    eyebrow: string;
    title: string;
    detail: string;
    ctaLabel: string;
    tab: WebTab;
    isUrgent: boolean;
  }>(() => {
    if (pendingSolicitudes > 0) {
      return {
        eyebrow: '1 prioridad pendiente',
        title: `${pendingSolicitudes} solicitud(es) del Supervisor`,
        detail: 'Cambios en obra, horarios o personal esperando autorización.',
        ctaLabel: 'Revisar aprobaciones',
        tab: 'aprobaciones',
        isUrgent: true,
      };
    }
    if (pendingTiempoExtra > 0) {
      return {
        eyebrow: '1 prioridad pendiente',
        title: `${pendingTiempoExtra} reporte(s) de Tiempo Extra`,
        detail: 'Jornadas extendidas listas para validar antes de cierre de nómina.',
        ctaLabel: 'Validar tiempo extra',
        tab: 'nominas',
        isUrgent: true,
      };
    }
    if (gastosPendientes > 0) {
      return {
        eyebrow: '1 prioridad pendiente',
        title: `${gastosPendientes} ticket(s) por autorizar`,
        detail: `$${montoPendiente.toFixed(0)} MXN en comprobantes de obra.`,
        ctaLabel: 'Revisar gastos',
        tab: 'gastos',
        isUrgent: true,
      };
    }
    if (activosFalla > 0) {
      return {
        eyebrow: '1 prioridad pendiente',
        title: `${activosFalla} activo(s) con alerta`,
        detail: 'Unidades en mantenimiento o con falla reportada.',
        ctaLabel: 'Ver flotilla',
        tab: 'activos',
        isUrgent: true,
      };
    }
    return {
      eyebrow: 'Estado operativo',
      title: 'Operación al corriente',
      detail: 'Sin solicitudes ni gastos pendientes de autorización.',
      ctaLabel: 'Ver reportes',
      tab: 'analytics',
      isUrgent: false,
    };
  }, [pendingSolicitudes, pendingTiempoExtra, gastosPendientes, montoPendiente, activosFalla]);

  // Video 1 Rule 3 ("Group it"): 2 clean functional groups instead of an 8-card uniform grid
  const operationGroup: {
    tab: WebTab;
    title: string;
    metric: string;
    alertCount?: number;
    icon: typeof BarChart3;
  }[] = [
    {
      tab: 'obras',
      title: 'Obra y Avances',
      metric: `${obras.length} obra(s) · ${avances.length} metas`,
      icon: MapPin,
    },
    {
      tab: 'analytics',
      title: 'Reportes y Asistencias',
      metric: `${totalAsistencias} registros totales`,
      icon: BarChart3,
    },
    {
      tab: 'activos',
      title: 'Activos y Maquinaria',
      metric: `${activos.length} unidades registradas`,
      alertCount: activosFalla,
      icon: Truck,
    },
  ];

  const peopleFinanceGroup: {
    tab: WebTab;
    title: string;
    metric: string;
    alertCount?: number;
    icon: typeof BarChart3;
  }[] = [
    {
      tab: 'nominas',
      title: 'Nóminas y Tiempo Extra',
      metric: `${empleados.length} colaboradores`,
      alertCount: pendingTiempoExtra,
      icon: Clock,
    },
    {
      tab: 'rh',
      title: 'Recursos Humanos',
      metric: `${rhComplete}/${empleados.length} expedientes con IMSS`,
      icon: Users,
    },
    {
      tab: 'gastos',
      title: 'Gastos y Tickets',
      metric:
        gastosPendientes > 0
          ? `$${montoPendiente.toFixed(0)} MXN pendientes`
          : `${gastos.length} comprobantes`,
      alertCount: gastosPendientes,
      icon: Receipt,
    },
    {
      tab: 'dev',
      title: 'Canal Dev y Soporte',
      metric: openTickets > 0 ? `${openTickets} ticket(s) abierto(s)` : 'Sin incidencias',
      alertCount: openTickets,
      icon: Wrench,
    },
  ];

  if (user.role === 'dev') {
    peopleFinanceGroup.push(
      {
        tab: 'sprints',
        title: 'Sprints y SDLC',
        metric: 'Ingeniería y roadmap',
        icon: FolderKanban,
      },
      {
        tab: 'emulator',
        title: 'Emulador Android',
        metric: 'Vista previa móvil',
        icon: Smartphone,
      },
    );
  }

  return (
    <div className="hub-command-layout">
      {/* HERO BAND (Video 1: Rule 1 Pick a Hero + Rule 2 Show it, don't chart it + Rule 4 One Color) */}
      <section className="hub-hero-grid" aria-label="Resumen operativo en vivo">
        <div className="hub-hero-main">
          <div className="hub-hero-head">
            <div>
              <div className="hub-eyebrow">Operación en vivo · Hoy</div>
              <h3 className="hub-hero-title">
                {obras.length} obra(s) activas
              </h3>
            </div>
            <div className="hub-hero-counter">
              <span className="hub-hero-big num">
                {totalPresentToday}
                <span className="hub-hero-denom">/{totalActiveStaff}</span>
              </span>
              <span className="hub-hero-caption">presentes hoy</span>
            </div>
          </div>

          {sitePulse.length === 0 ? (
            <div className="ui-empty-state">
              <div className="ui-empty-title">Aún no hay obras configuradas</div>
              <div className="ui-empty-sub">Crea tu primera obra para ver asistencia y avances en vivo.</div>
              <button type="button" className="btn btn-primary" onClick={() => onNavigate('obras')}>
                Ir a Obra
              </button>
            </div>
          ) : (
            <div className="site-meters-list">
              {sitePulse.map((s) => (
                <button
                  key={s.obra.id}
                  type="button"
                  className="site-meter-row"
                  onClick={() => (onOpenObra ? onOpenObra(s.obra.id) : onNavigate('obras'))}
                >
                  <div className="site-meter-top">
                    <span className="site-meter-name">{s.obra.nombre}</span>
                    <span className="site-meter-meta num">
                      {s.present}/{s.assigned} presentes ({s.presencePct}%)
                      {s.avgProgress !== null ? ` · Avance ${s.avgProgress}%` : ''}
                    </span>
                  </div>
                  <div className="site-meter-track" aria-hidden="true">
                    <div
                      className={`site-meter-fill ${s.presencePct === 0 ? 'is-muted' : ''}`}
                      style={{ width: `${Math.max(s.presencePct, s.present > 0 ? 6 : 0)}%` }}
                    />
                  </div>
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Focused single priority card — Rule 4: One accent color for what needs attention */}
        <div className={`hub-hero-priority ${priorityAction.isUrgent ? 'is-urgent' : ''}`}>
          <div className="hub-priority-top">
            <span className="hub-eyebrow">{priorityAction.eyebrow}</span>
            <h3 className="hub-priority-title">{priorityAction.title}</h3>
            <p className="hub-priority-detail">{priorityAction.detail}</p>
          </div>
          <button
            type="button"
            className={`btn btn-full ${priorityAction.isUrgent ? 'btn-priority-action' : 'btn-primary'}`}
            onClick={() => onNavigate(priorityAction.tab)}
          >
            <span>{priorityAction.ctaLabel}</span>
            <ArrowRight size={16} aria-hidden="true" />
          </button>
        </div>
      </section>

      {/* GROUPED BANDS (Video 1: Rule 3 Group it + Rule 5 Rearrange on tablet/phone) */}
      <section className="hub-groups-grid" aria-label="Módulos agrupados">
        <div className="hub-group-card">
          <div className="hub-group-title">Operación en Obra</div>
          <div className="hub-group-list">
            {operationGroup.map((item) => {
              const Icon = item.icon;
              return (
                <button
                  key={item.tab}
                  type="button"
                  className="hub-list-row"
                  onClick={() => onNavigate(item.tab)}
                >
                  <span className="hub-row-icon">
                    <Icon size={18} aria-hidden="true" />
                  </span>
                  <span className="hub-row-text">
                    <span className="hub-row-title">{item.title}</span>
                    <span className="hub-row-sub num">{item.metric}</span>
                  </span>
                  {item.alertCount && item.alertCount > 0 ? (
                    <span className="sidebar-alert-pill">{item.alertCount}</span>
                  ) : null}
                  <ArrowRight size={15} className="hub-row-chevron" aria-hidden="true" />
                </button>
              );
            })}
          </div>
        </div>

        <div className="hub-group-card">
          <div className="hub-group-title">Personal, Finanzas y Soporte</div>
          <div className="hub-group-list">
            {peopleFinanceGroup.map((item) => {
              const Icon = item.icon;
              return (
                <button
                  key={item.tab}
                  type="button"
                  className="hub-list-row"
                  onClick={() => onNavigate(item.tab)}
                >
                  <span className="hub-row-icon">
                    <Icon size={18} aria-hidden="true" />
                  </span>
                  <span className="hub-row-text">
                    <span className="hub-row-title">{item.title}</span>
                    <span className="hub-row-sub num">{item.metric}</span>
                  </span>
                  {item.alertCount && item.alertCount > 0 ? (
                    <span className="sidebar-alert-pill">{item.alertCount}</span>
                  ) : null}
                  <ArrowRight size={15} className="hub-row-chevron" aria-hidden="true" />
                </button>
              );
            })}
          </div>
        </div>
      </section>
    </div>
  );
}

/* ==================== 2. RECURSOS HUMANOS (RH) ==================== */

interface RhModuleProps {
  user: WebUser;
  empleados: Empleado[];
  obras: Obra[];
  catalogos: CatalogosOperacion;
  asistencias: Asistencia[];
}

type RhColKey =
  | 'asistenciaSem'
  | 'nominaSem'
  | 'salarioDiario'
  | 'jornada'
  | 'cuadrilla'
  | 'gastos'
  | 'dispositivo'
  | 'imss'
  | 'vacaciones'
  | 'emergencia';

const DEFAULT_RH_COLS: Record<RhColKey, boolean> = {
  asistenciaSem: true,
  nominaSem: true,
  jornada: true,
  salarioDiario: false,
  cuadrilla: false,
  gastos: false,
  dispositivo: true,
  imss: false,
  vacaciones: false,
  emergencia: false,
};

const RH_COL_STORAGE_KEY = 'cc_rh_cols_v2';

const RH_COL_LABELS: { key: RhColKey; label: string }[] = [
  { key: 'asistenciaSem', label: 'Asistencia semanal (E/S)' },
  { key: 'nominaSem', label: 'Nómina semanal' },
  { key: 'salarioDiario', label: 'Sueldo diario' },
  { key: 'jornada', label: 'Jornada / Turno' },
  { key: 'cuadrilla', label: 'Cuadrilla' },
  { key: 'gastos', label: 'Comisión de gastos' },
  { key: 'dispositivo', label: 'Celular vinculado' },
  { key: 'imss', label: 'IMSS' },
  { key: 'vacaciones', label: 'Vacaciones' },
  { key: 'emergencia', label: 'Contacto de emergencia' },
];

function ensureWithCurrent(options: string[], current: string): string[] {
  const clean = options.filter((o) => o.trim().length > 0);
  if (current.trim() && !clean.includes(current.trim())) {
    return [current.trim(), ...clean];
  }
  return clean;
}

function getStartOfCurrentWeek(): Date {
  const now = new Date();
  const day = now.getDay(); // 0=Sun..6=Sat
  const diffToMonday = day === 0 ? -6 : 1 - day;
  const start = new Date(now.getFullYear(), now.getMonth(), now.getDate() + diffToMonday);
  start.setHours(0, 0, 0, 0);
  return start;
}

export function RhModuleView({
  user,
  empleados,
  obras,
  catalogos,
  asistencias,
}: RhModuleProps) {
  const [rhView, setRhView] = useState<'expedientes' | 'catalogos'>('expedientes');
  const [search, setSearch] = useState('');
  const [obraFilter, setObraFilter] = useState('ALL');
  const [cuadrillaFilter, setCuadrillaFilter] = useState('ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [editing, setEditing] = useState<Empleado | null>(null);
  const [reassignTarget, setReassignTarget] = useState<Empleado | null>(null);
  const [reassignObraId, setReassignObraId] = useState('');
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [colMenuOpen, setColMenuOpen] = useState(false);
  const [visibleCols, setVisibleCols] = useState<Record<RhColKey, boolean>>(() => {
    try {
      const saved = localStorage.getItem(RH_COL_STORAGE_KEY);
      if (saved) {
        return {
          ...DEFAULT_RH_COLS,
          ...(JSON.parse(saved) as Partial<Record<RhColKey, boolean>>),
        };
      }
    } catch {
      // Ignore storage errors
    }
    return DEFAULT_RH_COLS;
  });

  const toggleCol = (key: RhColKey) => {
    setVisibleCols((prev) => {
      const next = { ...prev, [key]: !prev[key] };
      try {
        localStorage.setItem(RH_COL_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore storage errors
      }
      return next;
    });
  };

  const turnoLabels = useMemo(
    () => catalogos.turnos.map((t) => formatTurnoLabel(t)),
    [catalogos.turnos],
  );

  // Weekly attendance summary per employee (complete Check-In + Check-Out days in current week)
  const weeklyStatsByEmp = useMemo(() => {
    const weekStart = getStartOfCurrentWeek();
    const map = new Map<string, Map<string, { hasIn: boolean; hasOut: boolean }>>();

    for (const a of asistencias) {
      if (a.timestamp < weekStart) continue;
      const dayKey = `${a.timestamp.getFullYear()}-${a.timestamp.getMonth()}-${a.timestamp.getDate()}`;
      let empDays = map.get(a.empleadoId);
      if (!empDays) {
        empDays = new Map();
        map.set(a.empleadoId, empDays);
      }
      const cur = empDays.get(dayKey) ?? { hasIn: false, hasOut: false };
      if (a.tipo === 'ENTRADA') cur.hasIn = true;
      else cur.hasOut = true;
      empDays.set(dayKey, cur);
    }

    const result = new Map<string, { completeDays: number; activeDays: number }>();
    for (const [empId, days] of map.entries()) {
      let completeDays = 0;
      for (const status of days.values()) {
        if (status.hasIn && status.hasOut) completeDays++;
      }
      result.set(empId, { completeDays, activeDays: days.size });
    }
    return result;
  }, [asistencias]);

  // Form states (strictly backed by Admin catalogs)
  const [nombre, setNombre] = useState('');
  const [puesto, setPuesto] = useState(catalogos.puestos[0] ?? 'Oficial Albañil');
  const [cuadrilla, setCuadrilla] = useState(catalogos.cuadrillas[0] ?? 'Cuadrilla A');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [telefono, setTelefono] = useState('');
  const [direccion, setDireccion] = useState('');
  const [jornada, setJornada] = useState(turnoLabels[0] ?? 'Matutino · Lunes a Sábado 08:00–17:00');
  const [salarioDiario, setSalarioDiario] = useState('');
  const [pagoSemanal, setPagoSemanal] = useState('');
  const [diasSemana, setDiasSemana] = useState('6');
  const [puedeRegistrarGastos, setPuedeRegistrarGastos] = useState(false);
  const [numeroImss, setNumeroImss] = useState('');
  const [vacaciones, setVacaciones] = useState('12');
  const [permisos, setPermisos] = useState('');
  const [emergNombre, setEmergNombre] = useState('');
  const [emergTel, setEmergTel] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(
    () => new Map(obras.map((o) => [o.id, o.nombre])),
    [obras],
  );

  const cuadrillaOptions = useMemo(() => {
    const set = new Set<string>();
    for (const c of catalogos.cuadrillas) {
      if (c.trim()) set.add(c.trim());
    }
    for (const e of empleados) {
      if (e.cuadrilla.trim()) set.add(e.cuadrilla.trim());
    }
    return Array.from(set).sort((a, b) => a.localeCompare(b, 'es'));
  }, [catalogos.cuadrillas, empleados]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return empleados.filter((e) => {
      if (obraFilter !== 'ALL' && e.obraId !== obraFilter) return false;
      if (cuadrillaFilter !== 'ALL' && e.cuadrilla.trim() !== cuadrillaFilter) return false;
      if (!q) return true;
      return (
        e.nombre.toLowerCase().includes(q) ||
        e.puesto.toLowerCase().includes(q) ||
        e.cuadrilla.toLowerCase().includes(q) ||
        (e.numeroImss ?? '').toLowerCase().includes(q)
      );
    });
  }, [empleados, obraFilter, cuadrillaFilter, search]);

  const useGroupedPrefilter =
    search.trim() === '' && obraFilter === 'ALL' && cuadrillaFilter === 'ALL';

  const groupedByObraCuadrilla = useMemo(() => {
    if (!useGroupedPrefilter) return [];
    const obraMap = new Map<
      string,
      { obraId: string; obraNombre: string; cuadrillas: Map<string, Empleado[]> }
    >();
    for (const emp of filtered) {
      const oId = emp.obraId || 'sin_obra';
      const oName = obraNames.get(oId) ?? oId;
      let oEntry = obraMap.get(oId);
      if (!oEntry) {
        oEntry = { obraId: oId, obraNombre: oName, cuadrillas: new Map() };
        obraMap.set(oId, oEntry);
      }
      const cuadKey = emp.cuadrilla.trim() || 'Sin cuadrilla';
      const list = oEntry.cuadrillas.get(cuadKey) ?? [];
      list.push(emp);
      oEntry.cuadrillas.set(cuadKey, list);
    }
    return Array.from(obraMap.values())
      .sort((a, b) => a.obraNombre.localeCompare(b.obraNombre, 'es'))
      .map((o) => {
        const cuadrillas = Array.from(o.cuadrillas.entries())
          .sort((a, b) => a[0].localeCompare(b[0], 'es'))
          .map(([nombre, items]) => ({
            nombre,
            items: [...items].sort((x, y) => x.nombre.localeCompare(y.nombre, 'es')),
          }));
        const total = cuadrillas.reduce((acc, c) => acc + c.items.length, 0);
        return {
          obraId: o.obraId,
          obraNombre: o.obraNombre,
          total,
          cuadrillas,
        };
      });
  }, [filtered, obraNames, useGroupedPrefilter]);

  const openEditor = (emp: Empleado | null) => {
    setEditing(emp);
    setNombre(emp?.nombre ?? '');
    setPuesto(emp?.puesto || catalogos.puestos[0] || 'Oficial Albañil');
    setCuadrilla(emp?.cuadrilla || catalogos.cuadrillas[0] || 'Cuadrilla A');
    setObraId(emp?.obraId ?? obras[0]?.id ?? 'obra_01');
    setTelefono(emp?.telefono ?? '');
    setDireccion(emp?.direccion ?? '');
    setJornada(emp?.jornada || turnoLabels[0] || 'Matutino · Lunes a Sábado 08:00–17:00');
    setSalarioDiario(emp?.salarioDiario ? String(emp.salarioDiario) : '');
    setPagoSemanal(emp?.pagoSemanal ? String(emp.pagoSemanal) : '');
    setDiasSemana(String(emp?.diasLaborablesSemana ?? 6));
    setPuedeRegistrarGastos(Boolean(emp?.puedeRegistrarGastos));
    setNumeroImss(emp?.numeroImss ?? '');
    setVacaciones(String(emp?.vacacionesDisponibles ?? 12));
    setPermisos(emp?.permisosResumen ?? '');
    setEmergNombre(emp?.contactoEmergenciaNombre ?? '');
    setEmergTel(emp?.contactoEmergenciaTelefono ?? '');
    setFotoBase64(emp?.fotoBase64);
    setDrawerOpen(true);
  };

  const emitEmployeeNotice = async (
    emp: { id: string; nombre: string; obraId: string },
    detalles: string[],
  ) => {
    if (detalles.length === 0) return;
    try {
      await addDoc(collection(db, 'avisos_cambio'), {
        companyId: DEFAULT_COMPANY_ID,
        tipo: 'EMPLEADO_CAMBIO',
        obraId: emp.obraId,
        obraNombre: obraNames.get(emp.obraId) ?? emp.obraId,
        empleadoId: emp.id,
        empleadoNombre: emp.nombre,
        titulo: 'Actualización de perfil laboral',
        detalles,
        creadoPor: user.displayName || 'Administrador',
        fecha: Timestamp.now(),
        requiereSupervisor: true,
        requiereTrabajador: true,
        leidoPorSupervisor: false,
        leidoPorTrabajador: false,
      });
    } catch {
      // Non-fatal: primary RH update already succeeded.
    }
  };

  const handleQuickReassignObra = async (e: FormEvent) => {
    e.preventDefault();
    if (!reassignTarget || !reassignObraId) return;
    setSaving(true);
    try {
      const prevObraName = obraNames.get(reassignTarget.obraId) ?? reassignTarget.obraId;
      const nextObraName = obraNames.get(reassignObraId) ?? reassignObraId;
      await updateDoc(doc(db, 'empleados', reassignTarget.id), {
        obraId: reassignObraId,
      });
      if (reassignTarget.obraId !== reassignObraId) {
        await emitEmployeeNotice(
          { id: reassignTarget.id, nombre: reassignTarget.nombre, obraId: reassignObraId },
          [`Obra asignada: ${prevObraName} → ${nextObraName}`],
        );
      }
      setFeedback(
        `${reassignTarget.nombre} reasignado a "${nextObraName}" y aviso enviado.`,
      );
      setReassignTarget(null);
    } catch {
      setFeedback('Error al reasignar obra en Firestore.');
    } finally {
      setSaving(false);
    }
  };

  const handleUnbindDevice = async (emp: Empleado) => {
    if (!emp.dispositivoVinculadoId) return;
    if (
      !window.confirm(
        `¿Desvincular el celular personal de ${emp.nombre}? Podrá enlazar un nuevo equipo o usar el Kiosco compartido.`,
      )
    ) {
      return;
    }
    try {
      await updateDoc(doc(db, 'empleados', emp.id), {
        dispositivoVinculadoId: null,
        dispositivoVinculadoNombre: null,
        dispositivoVinculadoFecha: null,
      });
      await emitEmployeeNotice(emp, ['Dispositivo personal desvinculado por Administración']);
      setFeedback(`Celular desvinculado del perfil de ${emp.nombre}.`);
    } catch {
      setFeedback('Solo un Administrador puede desvincular dispositivos.');
    }
  };

  const handlePhotoUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 480, 0.7);
      setFotoBase64(b64);
    } catch (err) {
      setFeedback(
        err instanceof Error
          ? err.message
          : 'No se pudo procesar la foto seleccionada (solo JPG/PNG hasta 5 MB).',
      );
    }
  };

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    const cleanNombre = sanitizeText(nombre, 100);
    if (!cleanNombre) return;
    setSaving(true);
    try {
      const parsedDays = Math.min(7, Math.max(1, Math.round(Number(diasSemana) || 6)));
      const parsedDaily = Number(salarioDiario);
      const parsedWeekly = Number(pagoSemanal);
      const safeDaily = Number.isFinite(parsedDaily) && parsedDaily > 0 ? parsedDaily : undefined;
      const safeWeekly =
        Number.isFinite(parsedWeekly) && parsedWeekly > 0
          ? parsedWeekly
          : safeDaily
            ? Number((safeDaily * parsedDays).toFixed(2))
            : undefined;

      const cleanPuesto = sanitizeText(puesto, 80) || catalogos.puestos[0] || 'Oficial Albañil';
      const cleanCuadrilla = sanitizeText(cuadrilla, 80) || catalogos.cuadrillas[0] || 'Cuadrilla A';
      const cleanJornada = sanitizeText(jornada, 120);
      const cleanTelefono = sanitizeText(telefono, 40);
      const cleanImss = sanitizeText(numeroImss, 40);

      const payload: Record<string, unknown> = {
        nombre: cleanNombre,
        puesto: cleanPuesto,
        cuadrilla: cleanCuadrilla,
        obraId,
        activo: true,
        telefono: cleanTelefono,
        direccion: sanitizeText(direccion, 180),
        jornada: cleanJornada,
        numeroImss: cleanImss,
        vacacionesDisponibles: Math.max(0, Number(vacaciones) || 0),
        permisosResumen: sanitizeText(permisos, 200),
        contactoEmergenciaNombre: sanitizeText(emergNombre, 100),
        contactoEmergenciaTelefono: sanitizeText(emergTel, 40),
        diasLaborablesSemana: parsedDays,
        puedeRegistrarGastos,
        ...(safeDaily !== undefined ? { salarioDiario: safeDaily } : {}),
        ...(safeWeekly !== undefined ? { pagoSemanal: safeWeekly } : {}),
        ...(fotoBase64 ? { fotoBase64 } : {}),
      };

      if (editing) {
        const diffs: string[] = [];
        if (editing.obraId !== obraId) {
          diffs.push(
            `Obra asignada: ${obraNames.get(editing.obraId) ?? editing.obraId} → ${obraNames.get(obraId) ?? obraId}`,
          );
        }
        if (editing.puesto.trim() !== cleanPuesto) {
          diffs.push(`Puesto: ${editing.puesto} → ${cleanPuesto}`);
        }
        if (editing.cuadrilla.trim() !== cleanCuadrilla) {
          diffs.push(`Cuadrilla: ${editing.cuadrilla} → ${cleanCuadrilla}`);
        }
        if ((editing.jornada ?? '').trim() !== cleanJornada) {
          diffs.push(
            `Turno: ${(editing.jornada ?? '').trim() || 'Horario de obra'} → ${cleanJornada || 'Horario de obra'}`,
          );
        }
        if (Boolean(editing.puedeRegistrarGastos) !== puedeRegistrarGastos) {
          diffs.push(
            `Permiso de gastos: ${puedeRegistrarGastos ? 'Habilitado' : 'Deshabilitado'}`,
          );
        }
        if (safeDaily !== undefined && editing.salarioDiario !== safeDaily) {
          diffs.push(`Salario diario actualizado a $${safeDaily.toFixed(0)} MXN`);
        }
        if (safeWeekly !== undefined && editing.pagoSemanal !== safeWeekly) {
          diffs.push(`Pago semanal actualizado a $${safeWeekly.toFixed(0)} MXN`);
        }
        if ((editing.telefono ?? '').trim() !== cleanTelefono) {
          diffs.push('Teléfono actualizado en expediente RH');
        }
        if ((editing.numeroImss ?? '').trim() !== cleanImss) {
          diffs.push('Número IMSS actualizado en expediente RH');
        }

        await updateDoc(doc(db, 'empleados', editing.id), payload);
        await emitEmployeeNotice({ id: editing.id, nombre: cleanNombre, obraId }, diffs);
        setFeedback(`Expediente RH de ${cleanNombre} actualizado y aviso enviado.`);
      } else {
        await addDoc(collection(db, 'empleados'), {
          ...payload,
          companyId: DEFAULT_COMPANY_ID,
          perfilFacialRegistrado: false,
        });
        setFeedback(`Colaborador ${cleanNombre} registrado en RH.`);
      }
      setDrawerOpen(false);
    } catch {
      setFeedback('Error al guardar expediente RH en Firestore.');
    } finally {
      setSaving(false);
    }
  };

  const puestoSelectOpts = useMemo(
    () => ensureWithCurrent(catalogos.puestos, puesto),
    [catalogos.puestos, puesto],
  );
  const cuadrillaSelectOpts = useMemo(
    () => ensureWithCurrent(catalogos.cuadrillas, cuadrilla),
    [catalogos.cuadrillas, cuadrilla],
  );
  const turnoSelectOpts = useMemo(
    () => ensureWithCurrent(turnoLabels, jornada),
    [turnoLabels, jornada],
  );

  const visibleColCount =
    3 +
    Object.values(visibleCols).filter(Boolean).length;

  const renderEmpRow = (emp: Empleado, indented = false) => {
    const imgSrc = toImgSrc(emp.fotoBase64);
    const weekStat = weeklyStatsByEmp.get(emp.id) ?? {
      completeDays: 0,
      activeDays: 0,
    };
    const targetDays = emp.diasLaborablesSemana ?? 6;
    const weeklyPay =
      emp.pagoSemanal && emp.pagoSemanal > 0
        ? emp.pagoSemanal
        : emp.salarioDiario && emp.salarioDiario > 0
          ? emp.salarioDiario * targetDays
          : 0;
    const dailyPay =
      emp.salarioDiario && emp.salarioDiario > 0
        ? emp.salarioDiario
        : weeklyPay > 0
          ? weeklyPay / targetDays
          : 0;

    return (
      <tr key={emp.id} className="row-clickable" onClick={() => openEditor(emp)}>
        <td className={indented ? 'rh-grouped-worker-cell' : undefined}>
          <div className="row-person">
            {imgSrc ? (
              <img src={imgSrc} alt={emp.nombre} className="avatar-thumb" />
            ) : (
              <div className="avatar-fallback">
                {emp.nombre.slice(0, 2).toUpperCase()}
              </div>
            )}
            <div>
              <div className="cell-strong">{emp.nombre}</div>
              <div className="cell-muted">{emp.telefono || ''}</div>
            </div>
          </div>
        </td>
        <td>
          <div className="cell-strong">{emp.puesto}</div>
          <div className="cell-muted">
            {obraNames.get(emp.obraId) ?? emp.obraId}
          </div>
        </td>
        {visibleCols.asistenciaSem && (
          <td className="cell-nowrap">
            <div className="cell-strong num">
              {weekStat.completeDays} / {targetDays} días
            </div>
            <div className="cell-muted" style={{ fontSize: 11.5 }}>
              {weekStat.activeDays > weekStat.completeDays
                ? `${weekStat.activeDays - weekStat.completeDays} sin salida`
                : 'E/S completos'}
            </div>
          </td>
        )}
        {visibleCols.nominaSem && (
          <td className="cell-nowrap">
            {weeklyPay > 0 ? (
              <>
                <div className="cell-strong num">
                  ${weeklyPay.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
                </div>
                <div className="cell-muted num" style={{ fontSize: 11.5 }}>
                  ${dailyPay.toLocaleString('es-MX', { maximumFractionDigits: 0 })}/día
                </div>
              </>
            ) : (
              <span className="cell-muted">Sin definir</span>
            )}
          </td>
        )}
        {visibleCols.salarioDiario && (
          <td className="cell-nowrap num">
            {dailyPay > 0
              ? `$${dailyPay.toLocaleString('es-MX', { maximumFractionDigits: 0 })}`
              : '—'}
          </td>
        )}
        {visibleCols.jornada && (
          <td>
            <span className="cell-muted">{emp.jornada || 'Estándar'}</span>
          </td>
        )}
        {visibleCols.cuadrilla && (
          <td className="cell-nowrap">{emp.cuadrilla}</td>
        )}
        {visibleCols.gastos && (
          <td className="cell-nowrap">
            {emp.puedeRegistrarGastos ? (
              <span className="badge badge-green">Comisión</span>
            ) : (
              <span className="cell-muted">No</span>
            )}
          </td>
        )}
        {visibleCols.dispositivo && (
          <td className="cell-nowrap">
            {emp.dispositivoVinculadoId ? (
              <span
                className="badge badge-green"
                title={
                  emp.dispositivoVinculadoNombre
                    ? `${emp.dispositivoVinculadoNombre}`
                    : emp.dispositivoVinculadoId
                }
              >
                <Smartphone size={11} aria-hidden="true" /> Personal
              </span>
            ) : (
              <span className="cell-muted">Kiosco</span>
            )}
          </td>
        )}
        {visibleCols.imss && (
          <td className="cell-nowrap">
            {emp.numeroImss ? (
              <span className="mono-code">{emp.numeroImss}</span>
            ) : (
              <span className="badge badge-orange">Sin IMSS</span>
            )}
          </td>
        )}
        {visibleCols.vacaciones && (
          <td className="cell-nowrap num">
            {emp.vacacionesDisponibles ?? 12} d
          </td>
        )}
        {visibleCols.emergencia && (
          <td>
            <div className="cell-strong">
              {emp.contactoEmergenciaNombre || 'Sin definir'}
            </div>
            <div className="cell-muted">{emp.contactoEmergenciaTelefono || ''}</div>
          </td>
        )}
        <td
          className="cell-nowrap col-actions"
          onClick={(e) => e.stopPropagation()}
        >
          <div className="row-actions">
            {emp.dispositivoVinculadoId && user.role === 'admin' && (
              <button
                type="button"
                className="icon-btn"
                data-tooltip="Desvincular celular"
                aria-label="Desvincular celular personal"
                onClick={() => void handleUnbindDevice(emp)}
              >
                <Unlink size={15} aria-hidden="true" />
              </button>
            )}
            <button
              type="button"
              className="icon-btn"
              data-tooltip="Cambiar obra"
              aria-label="Cambiar obra asignada"
              onClick={() => {
                setReassignTarget(emp);
                setReassignObraId(emp.obraId);
              }}
            >
              <ArrowRightLeft size={15} aria-hidden="true" />
            </button>
            {imgSrc && (
              <button
                type="button"
                className="icon-btn"
                data-tooltip="Ver foto"
                aria-label="Ver foto"
                onClick={() => setPhotoPreview(imgSrc)}
              >
                <Eye size={16} aria-hidden="true" />
              </button>
            )}
            <button
              type="button"
              className="icon-btn"
              data-tooltip="Editar"
              aria-label="Editar expediente RH"
              onClick={() => openEditor(emp)}
            >
              <Pencil size={16} aria-hidden="true" />
            </button>
          </div>
        </td>
      </tr>
    );
  };

  return (
    <div>
      {feedback && <div className="alert-success">{feedback}</div>}

      {/* Top RH Section Switch: Expedientes | Catálogos (Turnos, Puestos, Cuadrillas, Obras) */}
      <div className="card filter-panel">
        <div className="preset-row" style={{ marginBottom: 0, paddingBottom: 0, borderBottom: 'none' }}>
          <div className="preset-group" role="tablist" aria-label="Secciones de RH">
            <button
              type="button"
              role="tab"
              aria-selected={rhView === 'expedientes'}
              className={`preset-tab ${rhView === 'expedientes' ? 'active' : ''}`}
              onClick={() => setRhView('expedientes')}
            >
              Expedientes RH ({empleados.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={rhView === 'catalogos'}
              className={`preset-tab ${rhView === 'catalogos' ? 'active' : ''}`}
              onClick={() => setRhView('catalogos')}
            >
              Catálogos
            </button>
          </div>
          {rhView === 'expedientes' && (
            <button type="button" className="btn btn-primary" onClick={() => openEditor(null)}>
              <Plus size={15} aria-hidden="true" /> Nuevo Colaborador
            </button>
          )}
        </div>
      </div>

      {rhView === 'catalogos' ? (
        <CatalogosOperacionPanel user={user} catalogos={catalogos} obras={obras} />
      ) : (
        <div className="card filter-panel">
          <div className="preset-row">
            <div className="action-group">
              <input
                type="text"
                className="input input-auto"
                placeholder="Buscar por nombre, puesto o cuadrilla…"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
              <select
                className="input input-auto"
                value={obraFilter}
                onChange={(e) => setObraFilter(e.target.value)}
                aria-label="Filtrar por obra"
              >
                <option value="ALL">Todas las obras</option>
                {obras.map((o) => (
                  <option key={o.id} value={o.id}>
                    {o.nombre}
                  </option>
                ))}
              </select>
              <select
                className="input input-auto"
                value={cuadrillaFilter}
                onChange={(e) => setCuadrillaFilter(e.target.value)}
                aria-label="Filtrar por cuadrilla"
              >
                <option value="ALL">Todas las cuadrillas</option>
                {cuadrillaOptions.map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>
            </div>

            <div className="col-picker-wrap">
              <button
                type="button"
                className={`btn btn-outline col-picker-btn ${colMenuOpen ? 'is-open' : ''}`}
                onClick={() => setColMenuOpen((prev) => !prev)}
                aria-expanded={colMenuOpen}
                title="Mostrar u ocultar columnas de RH"
              >
                <Settings2 size={15} aria-hidden="true" />
                <span>Columnas</span>
              </button>
              {colMenuOpen && (
                <div className="col-picker-popover" role="menu" aria-label="Columnas de RH">
                  <div className="col-picker-title">Columnas visibles</div>
                  {RH_COL_LABELS.map(({ key, label }) => (
                    <label key={key} className="col-picker-option">
                      <input
                        type="checkbox"
                        checked={visibleCols[key]}
                        onChange={() => toggleCol(key)}
                      />
                      <span>{label}</span>
                    </label>
                  ))}
                </div>
              )}
            </div>
          </div>

          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Colaborador</th>
                  <th>Obra y Puesto</th>
                  {visibleCols.asistenciaSem && <th>Asistencia sem.</th>}
                  {visibleCols.nominaSem && <th>Nómina semanal</th>}
                  {visibleCols.salarioDiario && <th>Sueldo diario</th>}
                  {visibleCols.jornada && <th>Jornada</th>}
                  {visibleCols.cuadrilla && <th>Cuadrilla</th>}
                  {visibleCols.gastos && <th>Gastos</th>}
                  {visibleCols.dispositivo && <th>Celular</th>}
                  {visibleCols.imss && <th>IMSS</th>}
                  {visibleCols.vacaciones && <th>Vacaciones</th>}
                  {visibleCols.emergencia && <th>Contacto Emergencia</th>}
                  <th className="col-actions">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {filtered.length === 0 ? (
                  <tr>
                    <td colSpan={visibleColCount} className="cell-empty">
                      <div className="ui-empty-state">
                        <div className="ui-empty-title">
                          {search.trim()
                            ? `Sin coincidencias para "${search.trim()}"`
                            : 'Sin colaboradores en esta vista'}
                        </div>
                        <div className="ui-empty-sub">
                          Prueba con otro puesto o cuadrilla, o limpia los filtros activos.
                        </div>
                        <div className="search-suggest-chips">
                          {catalogos.cuadrillas.slice(0, 3).map((c) => (
                            <button
                              key={c}
                              type="button"
                              className="search-suggest-chip"
                              onClick={() => {
                                setObraFilter('all');
                                setSearch(c);
                              }}
                            >
                              {c}
                            </button>
                          ))}
                          <button
                            type="button"
                            className="btn btn-outline"
                            onClick={() => {
                              setSearch('');
                              setObraFilter('all');
                            }}
                          >
                            Limpiar filtros
                          </button>
                        </div>
                      </div>
                    </td>
                  </tr>
                ) : useGroupedPrefilter ? (
                  groupedByObraCuadrilla.map((obraGroup) => (
                    <Fragment key={obraGroup.obraId}>
                      <tr className="rh-obra-group-row">
                        <td colSpan={visibleColCount}>
                          <div className="rh-obra-group-head">
                            <span className="rh-obra-group-title">
                              <span className="rh-obra-dot" aria-hidden="true" />
                              {obraGroup.obraNombre}
                            </span>
                            <span className="badge badge-info">
                              {obraGroup.total} colaborador{obraGroup.total === 1 ? '' : 'es'}
                            </span>
                          </div>
                        </td>
                      </tr>
                      {obraGroup.cuadrillas.map((cuad) => (
                        <Fragment key={`${obraGroup.obraId}__${cuad.nombre}`}>
                          <tr className="rh-cuadrilla-group-row">
                            <td colSpan={visibleColCount}>
                              <span className="rh-cuadrilla-bullet">
                                {cuad.nombre} ({cuad.items.length})
                              </span>
                            </td>
                          </tr>
                          {cuad.items.map((emp) => renderEmpRow(emp, true))}
                        </Fragment>
                      ))}
                    </Fragment>
                  ))
                ) : (
                  filtered.map((emp) => renderEmpRow(emp, false))
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Quick Reassign Obra Modal */}
      {reassignTarget && (
        <div className="geo-modal-backdrop" onClick={() => !saving && setReassignTarget(null)}>
          <div
            className="geo-confirm-modal"
            role="dialog"
            aria-modal="true"
            aria-label="Reasignar trabajador de obra"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="geo-confirm-head">
              <div>
                <h3>Cambiar obra de {reassignTarget.nombre}</h3>
                <p className="cell-muted">
                  Obra actual: {obraNames.get(reassignTarget.obraId) ?? reassignTarget.obraId}
                </p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => !saving && setReassignTarget(null)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>
            <form onSubmit={(e) => void handleQuickReassignObra(e)}>
              <div className="form-group">
                <label htmlFor="rh-reassign-obra">Nueva obra asignada</label>
                <select
                  id="rh-reassign-obra"
                  className="input"
                  value={reassignObraId}
                  onChange={(e) => setReassignObraId(e.target.value)}
                >
                  {obras.map((o) => (
                    <option key={o.id} value={o.id}>
                      {o.nombre}
                    </option>
                  ))}
                </select>
              </div>
              <div className="geo-confirm-actions">
                <button
                  type="button"
                  className="btn btn-outline"
                  disabled={saving}
                  onClick={() => setReassignTarget(null)}
                >
                  Cancelar
                </button>
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  {saving ? 'Guardando…' : 'Aplicar cambio'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* RH Editor Drawer */}
      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer slide-drawer-wide"
            role="dialog"
            aria-modal="true"
            aria-label="Expediente RH"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{editing ? editing.nombre : 'Nuevo Colaborador'}</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleSave}>
              <div className="photo-upload-row">
                {toImgSrc(fotoBase64) ? (
                  <img
                    src={toImgSrc(fotoBase64) ?? ''}
                    alt="Foto colaborador"
                    className="avatar-thumb avatar-thumb-lg"
                  />
                ) : (
                  <div className="avatar-fallback avatar-thumb-lg">RH</div>
                )}
                <label className="btn btn-outline file-upload-label">
                  <Camera size={15} aria-hidden="true" /> Subir / cambiar foto
                  <input
                    type="file"
                    accept="image/jpeg,image/png"
                    className="sr-only"
                    onChange={(e) => void handlePhotoUpload(e)}
                  />
                </label>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-nombre">Nombre completo</label>
                  <input
                    id="rh-nombre"
                    className="input"
                    value={nombre}
                    onChange={(e) => setNombre(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-obra">Obra asignada</label>
                  <select
                    id="rh-obra"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-puesto">Puesto</label>
                  <select
                    id="rh-puesto"
                    className="input"
                    value={puesto}
                    onChange={(e) => setPuesto(e.target.value)}
                  >
                    {puestoSelectOpts.map((p) => (
                      <option key={p} value={p}>
                        {p}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="rh-cuad">Cuadrilla</label>
                  <select
                    id="rh-cuad"
                    className="input"
                    value={cuadrilla}
                    onChange={(e) => setCuadrilla(e.target.value)}
                  >
                    {cuadrillaSelectOpts.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-3">
                <div className="form-group">
                  <label htmlFor="rh-sal-dia">Sueldo diario (MXN)</label>
                  <input
                    id="rh-sal-dia"
                    type="number"
                    min={0}
                    step="10"
                    className="input num"
                    placeholder="Ej. 450"
                    value={salarioDiario}
                    onChange={(e) => {
                      const val = e.target.value;
                      setSalarioDiario(val);
                      const num = Number(val);
                      const d = Math.min(7, Math.max(1, Number(diasSemana) || 6));
                      if (Number.isFinite(num) && num > 0) {
                        setPagoSemanal(String(Math.round(num * d)));
                      }
                    }}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-pago-sem">Nómina semanal (MXN)</label>
                  <input
                    id="rh-pago-sem"
                    type="number"
                    min={0}
                    step="50"
                    className="input num"
                    placeholder="Ej. 2700"
                    value={pagoSemanal}
                    onChange={(e) => {
                      const val = e.target.value;
                      setPagoSemanal(val);
                      const num = Number(val);
                      const d = Math.min(7, Math.max(1, Number(diasSemana) || 6));
                      if (Number.isFinite(num) && num > 0) {
                        setSalarioDiario(String(Math.round(num / d)));
                      }
                    }}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-dias-sem">Días / semana</label>
                  <select
                    id="rh-dias-sem"
                    className="input"
                    value={diasSemana}
                    onChange={(e) => {
                      const d = Number(e.target.value) || 6;
                      setDiasSemana(e.target.value);
                      const daily = Number(salarioDiario);
                      if (Number.isFinite(daily) && daily > 0) {
                        setPagoSemanal(String(Math.round(daily * d)));
                      }
                    }}
                  >
                    {[5, 6, 7].map((d) => (
                      <option key={d} value={String(d)}>
                        {d} días
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <label className="checkbox-row" style={{ marginBottom: 12 }}>
                <input
                  type="checkbox"
                  checked={puedeRegistrarGastos}
                  onChange={(e) => setPuedeRegistrarGastos(e.target.checked)}
                />
                <span>Autorizado para registrar gastos (comisión / compras de obra)</span>
              </label>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-imss">Número de Seguridad Social (IMSS)</label>
                  <input
                    id="rh-imss"
                    className="input"
                    placeholder="Ej. 12345678901"
                    value={numeroImss}
                    onChange={(e) => setNumeroImss(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-vac">Vacaciones disponibles (días)</label>
                  <input
                    id="rh-vac"
                    type="number"
                    min={0}
                    className="input"
                    value={vacaciones}
                    onChange={(e) => setVacaciones(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-tel">Teléfono personal</label>
                  <input
                    id="rh-tel"
                    className="input"
                    value={telefono}
                    onChange={(e) => setTelefono(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-jornada">Turno</label>
                  <select
                    id="rh-jornada"
                    className="input"
                    value={jornada}
                    onChange={(e) => setJornada(e.target.value)}
                  >
                    {turnoSelectOpts.map((t) => (
                      <option key={t} value={t}>
                        {t}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="rh-dir">Dirección de domicilio</label>
                <input
                  id="rh-dir"
                  className="input"
                  value={direccion}
                  onChange={(e) => setDireccion(e.target.value)}
                />
              </div>

              <div className="form-group">
                <label htmlFor="rh-perm">Permisos, incapacidades y notas RH</label>
                <textarea
                  id="rh-perm"
                  className="input"
                  rows={2}
                  value={permisos}
                  onChange={(e) => setPermisos(e.target.value)}
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-en">Contacto de emergencia (Nombre)</label>
                  <input
                    id="rh-en"
                    className="input"
                    value={emergNombre}
                    onChange={(e) => setEmergNombre(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-et">Teléfono de emergencia</label>
                  <input
                    id="rh-et"
                    className="input"
                    value={emergTel}
                    onChange={(e) => setEmergTel(e.target.value)}
                  />
                </div>
              </div>

              <button type="submit" className="btn btn-primary btn-full" disabled={saving}>
                {saving ? 'Guardando…' : 'Guardar Expediente RH'}
              </button>
            </form>
          </div>
        </div>
      )}

      {photoPreview && (
        <div className="slide-overlay" onClick={() => setPhotoPreview(null)}>
          <div className="photo-modal" onClick={(e) => e.stopPropagation()}>
            <img src={photoPreview} alt="Fotografía de colaborador" className="photo-modal-img" />
            <button
              type="button"
              className="btn btn-outline btn-full"
              onClick={() => setPhotoPreview(null)}
            >
              Cerrar vista
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 3. ACTIVOS Y MAQUINARIA ==================== */

const ASSET_CATEGORIES = ['Camioneta', 'Maquinaria', 'Herramienta'];
const ASSET_STATUSES = ['Operativo', 'En Mantenimiento', 'Con Falla'];

interface ActivosModuleProps {
  user: WebUser;
  activos: Activo[];
  obras: Obra[];
  empleados: Empleado[];
  gastos: GastoTicket[];
  alertas: AlertaAdmin[];
  onMarkAlertRead: (alertaId: string) => Promise<void>;
  missingPermission: boolean;
}

export function ActivosModuleView({
  user,
  activos,
  obras,
  empleados,
  gastos,
  alertas,
  onMarkAlertRead,
  missingPermission,
}: ActivosModuleProps) {
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [editing, setEditing] = useState<Activo | null>(null);
  const [timelineTargetId, setTimelineTargetId] = useState<string | null>(null);
  const [timelineActionMode, setTimelineActionMode] = useState<'none' | 'event' | 'money'>('none');
  const [evTipo, setEvTipo] = useState<'Falla' | 'Asignación' | 'Mantenimiento' | 'Refacción'>('Falla');
  const [evDescripcion, setEvDescripcion] = useState('');
  const [evRespId, setEvRespId] = useState('');
  const [evEstado, setEvEstado] = useState('Operativo');
  const [moneyTipo, setMoneyTipo] = useState<'PETICION_DINERO' | 'TICKET_COMPRA'>('PETICION_DINERO');
  const [moneyConcepto, setMoneyConcepto] = useState('');
  const [moneyMonto, setMoneyMonto] = useState('');
  const [moneyFoto, setMoneyFoto] = useState<string | undefined>(undefined);
  const [savingTimeline, setSavingTimeline] = useState(false);
  const [fuelTarget, setFuelTarget] = useState<Activo | null>(null);
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<{ kind: 'success' | 'error'; text: string } | null>(
    null,
  );
  const [seeding, setSeeding] = useState(false);
  const [savingFuel, setSavingFuel] = useState(false);

  // Asset editor state
  const [nombre, setNombre] = useState('');
  const [categoria, setCategoria] = useState(ASSET_CATEGORIES[0]);
  const [placasSerie, setPlacasSerie] = useState('');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [responsableId, setResponsableId] = useState('');
  const [km, setKm] = useState('0');
  const [tankPct, setTankPct] = useState('100');
  const [tankCap, setTankCap] = useState('65');
  const [expectedL100, setExpectedL100] = useState('14');
  const [estado, setEstado] = useState(ASSET_STATUSES[0]);
  const [fallas, setFallas] = useState('');
  const [refacciones, setRefacciones] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  // Fuel & mileage reading modal state
  const [fuelEmpId, setFuelEmpId] = useState('');
  const [fuelTankNew, setFuelTankNew] = useState<number>(80);
  const [fuelKmNew, setFuelKmNew] = useState<string>('0');

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);
  const unreadAlerts = useMemo(
    () => alertas.filter((a) => !a.leida),
    [alertas],
  );

  const timelineTarget = useMemo(
    () => (timelineTargetId ? activos.find((a) => a.id === timelineTargetId) ?? null : null),
    [activos, timelineTargetId],
  );

  const openTimeline = (item: Activo) => {
    setTimelineTargetId(item.id);
    setTimelineActionMode('none');
    setEvTipo('Falla');
    setEvDescripcion('');
    setEvRespId(item.responsableId ?? '');
    setEvEstado(item.estado);
    setMoneyTipo('PETICION_DINERO');
    setMoneyConcepto('');
    setMoneyMonto('');
    setMoneyFoto(undefined);
    setOpenMenuId(null);
  };

  const handleSaveTimelineEvent = async (e: FormEvent) => {
    e.preventDefault();
    if (!timelineTarget || !evDescripcion.trim()) return;
    setSavingTimeline(true);
    setFeedback(null);
    const emp = empleados.find((x) => x.id === evRespId);
    const nextRespName = emp?.nombre ?? timelineTarget.responsableNombre ?? '';
    const item: BitacoraActivoItem = {
      id: `ev_${Date.now()}`,
      tipo: evTipo,
      descripcion: evDescripcion.trim(),
      kilometraje: timelineTarget.kilometrajeActual,
      fechaIso: new Date().toISOString(),
    };
    const nextHist = [item, ...(timelineTarget.historial ?? [])].slice(0, 80);
    try {
      await updateDoc(doc(db, 'activos', timelineTarget.id), {
        estado: evEstado,
        responsableId: emp?.id ?? timelineTarget.responsableId ?? '',
        responsableNombre: nextRespName,
        ...(evTipo === 'Falla' ? { fallasActuales: evDescripcion.trim() } : {}),
        ...(evTipo === 'Refacción' ? { refaccionesPendientes: evDescripcion.trim() } : {}),
        historial: nextHist,
        actualizadoEn: Timestamp.now(),
      });
      setEvDescripcion('');
      setTimelineActionMode('none');
      setFeedback({
        kind: 'success',
        text: `Evento "${evTipo}" registrado en la bitácora de ${timelineTarget.nombre}.`,
      });
    } catch {
      setFeedback({ kind: 'error', text: 'No se pudo guardar el evento en la bitácora.' });
    } finally {
      setSavingTimeline(false);
    }
  };

  const handleUploadMoneyPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 640, 0.72);
      setMoneyFoto(b64);
    } catch {
      setFeedback({ kind: 'error', text: 'No se pudo procesar la foto del ticket.' });
    }
  };

  const handleSaveTimelineMoney = async (e: FormEvent) => {
    e.preventDefault();
    const monto = Number(moneyMonto);
    if (!timelineTarget || !moneyConcepto.trim() || !Number.isFinite(monto) || monto <= 0) return;
    setSavingTimeline(true);
    setFeedback(null);
    const now = Timestamp.now();
    const tipoLabel =
      moneyTipo === 'PETICION_DINERO' ? 'Requisición de Fondos' : 'Comprobación de Gasto';
    const bitacoraItem: BitacoraActivoItem = {
      id: `gas_${Date.now()}`,
      tipo: tipoLabel,
      descripcion: moneyConcepto.trim(),
      costo: monto,
      kilometraje: timelineTarget.kilometrajeActual,
      fechaIso: new Date().toISOString(),
    };
    const nextHist = [bitacoraItem, ...(timelineTarget.historial ?? [])].slice(0, 80);

    try {
      await addDoc(collection(db, 'gastos_tickets'), {
        empleadoId: timelineTarget.responsableId || user.uid,
        empleadoNombre: timelineTarget.responsableNombre || user.displayName,
        obraId: timelineTarget.obraId,
        concepto: `[${timelineTarget.nombre}] ${moneyConcepto.trim()}`,
        categoria: 'Refacciones',
        monto,
        requiereFactura: false,
        estado: 'Pendiente',
        ...(moneyFoto ? { fotoTicketBase64: moneyFoto } : {}),
        activoId: timelineTarget.id,
        activoNombre: timelineTarget.nombre,
        tipoGasto: moneyTipo,
        fecha: now,
      });

      await updateDoc(doc(db, 'activos', timelineTarget.id), {
        refaccionesPendientes:
          moneyTipo === 'PETICION_DINERO'
            ? moneyConcepto.trim()
            : timelineTarget.refaccionesPendientes ?? '',
        historial: nextHist,
        actualizadoEn: now,
      });

      setMoneyConcepto('');
      setMoneyMonto('');
      setMoneyFoto(undefined);
      setTimelineActionMode('none');
      setFeedback({
        kind: 'success',
        text:
          moneyTipo === 'PETICION_DINERO'
            ? `Requisición de fondos por $${monto.toLocaleString('es-MX')} enviada y vinculada a ${timelineTarget.nombre}.`
            : `Comprobación de gasto por $${monto.toLocaleString('es-MX')} registrada en ${timelineTarget.nombre}.`,
      });
    } catch {
      setFeedback({
        kind: 'error',
        text: 'No se pudo registrar la solicitud o ticket en Firestore.',
      });
    } finally {
      setSavingTimeline(false);
    }
  };

  const filtered = useMemo(
    () =>
      activos.filter((a) => {
        if (statusFilter === 'ALL') return true;
        if (statusFilter === 'ANOMALIA') return Boolean(a.alertaAnomalia);
        return a.estado === statusFilter;
      }),
    [activos, statusFilter],
  );

  const openEditor = (item: Activo | null) => {
    setEditing(item);
    setNombre(item?.nombre ?? '');
    setCategoria(item?.categoria ?? ASSET_CATEGORIES[0]);
    setPlacasSerie(item?.placasSerie ?? '');
    setObraId(item?.obraId ?? obras[0]?.id ?? 'obra_01');
    setResponsableId(item?.responsableId ?? '');
    setKm(String(item?.kilometrajeActual ?? 0));
    setTankPct(String(Math.round(item?.nivelTanquePorcentaje ?? 100)));
    setTankCap(String(Math.round(item?.capacidadTanqueLitros ?? 65)));
    setExpectedL100(String(item?.consumoEsperadoPor100Km ?? 14));
    setEstado(item?.estado ?? ASSET_STATUSES[0]);
    setFallas(item?.fallasActuales ?? '');
    setRefacciones(item?.refaccionesPendientes ?? '');
    setFotoBase64(item?.fotoBase64);
    setOpenMenuId(null);
    setDrawerOpen(true);
  };

  const openFuelModal = (item: Activo) => {
    setFuelTarget(item);
    setFuelEmpId(item.responsableId ?? '');
    setFuelTankNew(Math.round(item.nivelTanquePorcentaje ?? 100));
    setFuelKmNew(String(Math.round(item.kilometrajeActual ?? 0)));
    setOpenMenuId(null);
  };

  const liveFuelEval = useMemo(() => {
    if (!fuelTarget) return null;
    const parsedKm = Number(fuelKmNew);
    return evaluateFuelReading({
      nivelAnteriorPct: fuelTarget.nivelTanquePorcentaje ?? 100,
      nivelNuevoPct: fuelTankNew,
      kmAnterior: fuelTarget.kilometrajeActual,
      kmNuevo: Number.isFinite(parsedKm) ? parsedKm : fuelTarget.kilometrajeActual,
      capacidadLitros: fuelTarget.capacidadTanqueLitros ?? 65,
      consumoEsperadoPor100Km: fuelTarget.consumoEsperadoPor100Km ?? 14,
    });
  }, [fuelTarget, fuelTankNew, fuelKmNew]);

  const handleSaveFuelReading = async (e: FormEvent) => {
    e.preventDefault();
    if (!fuelTarget || !liveFuelEval) return;
    setSavingFuel(true);
    setFeedback(null);

    const parsedKm = Number(fuelKmNew);
    const nextKm = Number.isFinite(parsedKm) && parsedKm >= 0 ? parsedKm : fuelTarget.kilometrajeActual;
    const assignedEmp = empleados.find((emp) => emp.id === fuelEmpId);
    const empName = assignedEmp?.nombre ?? fuelTarget.responsableNombre ?? 'Sin asignar';
    const now = Timestamp.now();

    const reading: MedicionCombustible = {
      id: `med_${Date.now()}`,
      fechaIso: new Date().toISOString(),
      ...(assignedEmp?.id ? { empleadoId: assignedEmp.id } : {}),
      empleadoNombre: empName,
      nivelAnteriorPct: Math.round(fuelTarget.nivelTanquePorcentaje ?? 100),
      nivelNuevoPct: Math.round(fuelTankNew),
      kmAnterior: fuelTarget.kilometrajeActual,
      kmNuevo: nextKm,
      consumoPorcentaje: liveFuelEval.consumoPorcentaje,
      litrosEstimados: liveFuelEval.litrosEstimados,
      anomalia: liveFuelEval.anomalia,
      ...(liveFuelEval.motivo ? { motivoAnomalia: liveFuelEval.motivo } : {}),
    };

    const nextHistory = [reading, ...(fuelTarget.historialCombustible ?? [])].slice(0, 50);

    try {
      await updateDoc(doc(db, 'activos', fuelTarget.id), {
        responsableId: assignedEmp?.id ?? fuelTarget.responsableId ?? '',
        responsableNombre: empName,
        kilometrajeActual: nextKm,
        nivelTanquePorcentaje: Math.round(fuelTankNew),
        ultimoConsumoPorcentaje: liveFuelEval.consumoPorcentaje,
        alertaAnomalia: liveFuelEval.anomalia,
        motivoAnomalia: liveFuelEval.motivo ?? '',
        ultimaMedicionFecha: now,
        historialCombustible: nextHistory,
        actualizadoEn: now,
      });

      if (liveFuelEval.anomalia) {
        await addDoc(collection(db, 'alertas_admin'), {
          tipo: liveFuelEval.tipoAlerta ?? 'COMBUSTIBLE_ANOMALO',
          titulo: `Anomalía en ${fuelTarget.nombre}`,
          mensaje: `${liveFuelEval.motivo ?? 'Consumo fuera de rango'} Operador: ${empName}. Registrado por ${user.displayName}.`,
          severidad: 'alta',
          activoId: fuelTarget.id,
          activoNombre: fuelTarget.nombre,
          ...(assignedEmp?.id ? { empleadoId: assignedEmp.id } : {}),
          empleadoNombre: empName,
          obraId: fuelTarget.obraId,
          leida: false,
          fecha: now,
        });
        setFeedback({
          kind: 'error',
          text: `Anomalía detectada en ${fuelTarget.nombre}: se envió notificación automática al Administrador.`,
        });
      } else {
        setFeedback({
          kind: 'success',
          text: `Medición registrada en ${fuelTarget.nombre} (tanque ${fuelTankNew}%, consumo ${liveFuelEval.consumoPorcentaje}%).`,
        });
      }
      setFuelTarget(null);
    } catch {
      setFeedback({
        kind: 'error',
        text: 'No se pudo guardar la medición de combustible en Firestore.',
      });
    } finally {
      setSavingFuel(false);
    }
  };

  const handleUploadAssetPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 640, 0.72);
      setFotoBase64(b64);
    } catch {
      setFeedback({ kind: 'error', text: 'No se pudo procesar la fotografía del activo.' });
    }
  };

  const seedDemoActivos = async () => {
    setSeeding(true);
    setFeedback(null);
    try {
      const targetObra = obras[0]?.id ?? 'obra_01';
      let created = 0;
      for (const item of DEMO_ACTIVOS_SEED) {
        if (activos.some((a) => a.id === item.id)) continue;
        await setDoc(doc(db, 'activos', item.id), {
          nombre: item.nombre,
          categoria: item.categoria,
          placasSerie: item.placasSerie,
          obraId: targetObra,
          responsableNombre: item.responsableNombre,
          kilometrajeActual: item.kilometrajeActual,
          nivelTanquePorcentaje: 80,
          capacidadTanqueLitros: 65,
          consumoEsperadoPor100Km: 14,
          ultimoConsumoPorcentaje: 0,
          alertaAnomalia: false,
          estado: item.estado,
          fallasActuales: item.fallasActuales,
          refaccionesPendientes: item.refaccionesPendientes,
          fotoBase64: item.fotoBase64,
          historial: [],
          historialCombustible: [],
          actualizadoEn: Timestamp.now(),
        });
        created++;
      }
      setFeedback({
        kind: 'success',
        text:
          created > 0
            ? `Se cargaron ${created} activos de prueba con ilustraciones técnicas.`
            : 'Los 7 activos de prueba ya estaban cargados.',
      });
    } catch {
      setFeedback({
        kind: 'error',
        text: 'Error de permisos en Firestore al cargar activos de prueba.',
      });
    } finally {
      setSeeding(false);
    }
  };

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    if (!nombre.trim()) return;
    const respEmp = empleados.find((emp) => emp.id === responsableId);
    const payload = {
      nombre: nombre.trim(),
      categoria,
      placasSerie: placasSerie.trim(),
      obraId,
      responsableId: respEmp?.id ?? '',
      responsableNombre: respEmp?.nombre ?? '',
      kilometrajeActual: Math.max(0, Number(km) || 0),
      nivelTanquePorcentaje: Math.min(100, Math.max(0, Number(tankPct) || 0)),
      capacidadTanqueLitros: Math.min(5000, Math.max(1, Number(tankCap) || 65)),
      consumoEsperadoPor100Km: Math.min(500, Math.max(0.5, Number(expectedL100) || 14)),
      estado,
      fallasActuales: fallas.trim(),
      refaccionesPendientes: refacciones.trim(),
      ...(fotoBase64 ? { fotoBase64 } : {}),
      actualizadoEn: Timestamp.now(),
    };
    try {
      if (editing) {
        await updateDoc(doc(db, 'activos', editing.id), payload);
        setFeedback({ kind: 'success', text: `Activo ${payload.nombre} actualizado.` });
      } else {
        await addDoc(collection(db, 'activos'), {
          ...payload,
          ultimoConsumoPorcentaje: 0,
          alertaAnomalia: false,
          historial: [],
          historialCombustible: [],
        });
        setFeedback({ kind: 'success', text: `Activo ${payload.nombre} registrado.` });
      }
      setDrawerOpen(false);
    } catch {
      setFeedback({ kind: 'error', text: 'Error de permisos en Firestore para activos.' });
    }
  };

  const handleQuickStatus = async (item: Activo, nextStatus: string) => {
    setOpenMenuId(null);
    try {
      await updateDoc(doc(db, 'activos', item.id), {
        estado: nextStatus,
        actualizadoEn: Timestamp.now(),
      });
      setFeedback({ kind: 'success', text: `${item.nombre} marcado como ${nextStatus}.` });
    } catch {
      setFeedback({ kind: 'error', text: 'Error al actualizar estado.' });
    }
  };

  const handleDelete = async (item: Activo) => {
    setOpenMenuId(null);
    if (!window.confirm(`¿Eliminar el activo ${item.nombre}?`)) return;
    try {
      await deleteDoc(doc(db, 'activos', item.id));
      setFeedback({ kind: 'success', text: `Activo ${item.nombre} eliminado.` });
    } catch {
      setFeedback({ kind: 'error', text: 'Error al eliminar activo.' });
    }
  };

  const badgeForStatus = (st: string) => {
    if (st === 'Operativo') return 'badge-green';
    if (st === 'En Mantenimiento') return 'badge-orange';
    return 'badge-red';
  };

  const anomalyCount = useMemo(
    () => activos.filter((a) => a.alertaAnomalia).length,
    [activos],
  );

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && (
        <div className={feedback.kind === 'error' ? 'alert-error' : 'alert-success'}>
          {feedback.text}
        </div>
      )}

      {/* Unread Anomaly Notifications Banner for Admin */}
      {unreadAlerts.length > 0 && (
        <div className="card anomaly-banner-card">
          <div className="anomaly-banner-head">
            <span className="anomaly-banner-title">
              <AlertTriangle size={16} aria-hidden="true" />
              {unreadAlerts.length} alerta(s) de consumo / kilometraje por revisar
            </span>
          </div>
          <div className="anomaly-banner-list">
            {unreadAlerts.slice(0, 4).map((al) => (
              <div key={al.id} className="anomaly-banner-row">
                <div>
                  <strong>{al.titulo}</strong>
                  <span className="cell-muted"> · {al.mensaje}</span>
                </div>
                <button
                  type="button"
                  className="btn btn-outline"
                  style={{ minHeight: 32, padding: '4px 10px', fontSize: 12 }}
                  onClick={() => void onMarkAlertRead(al.id)}
                >
                  Atendida
                </button>
              </div>
            ))}
          </div>
        </div>
      )}

      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group">
            {['ALL', ...ASSET_STATUSES, ...(anomalyCount > 0 ? ['ANOMALIA'] : [])].map((st) => (
              <button
                key={st}
                type="button"
                className={`preset-tab ${statusFilter === st ? 'active' : ''}`}
                onClick={() => setStatusFilter(st)}
              >
                {st === 'ALL'
                  ? `Todos (${activos.length})`
                  : st === 'ANOMALIA'
                    ? `Anomalías (${anomalyCount})`
                    : st}
              </button>
            ))}
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {activos.length < 7 && (
              <button
                type="button"
                className="btn btn-outline"
                disabled={seeding}
                onClick={() => void seedDemoActivos()}
              >
                <Sparkles size={15} aria-hidden="true" />
                {seeding ? 'Cargando…' : 'Cargar 7 ejemplos con fotos'}
              </button>
            )}
            <button type="button" className="btn btn-primary" onClick={() => openEditor(null)}>
              <Plus size={15} aria-hidden="true" /> Nuevo Activo
            </button>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Unidad / Equipo</th>
                <th>Obra y Operador</th>
                <th>Tanque y Km</th>
                <th>Consumo</th>
                <th>Estado</th>
                <th className="col-actions">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} className="cell-empty">
                    Sin activos registrados. Usa “Cargar 7 ejemplos con fotos” o “Nuevo Activo”.
                  </td>
                </tr>
              ) : (
                filtered.map((a) => {
                  const thumb = toImgSrc(a.fotoBase64);
                  const tankLevel = Math.round(a.nivelTanquePorcentaje ?? 100);
                  return (
                    <tr
                      key={a.id}
                      className="row-clickable"
                      title="Ver bitácora y continuidad del activo"
                      onClick={() => openTimeline(a)}
                    >
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          {thumb ? (
                            <img
                              src={thumb}
                              alt={a.nombre}
                              style={{
                                width: 46,
                                height: 46,
                                borderRadius: 10,
                                objectFit: 'cover',
                                border: '1px solid var(--border-subtle)',
                                background: '#F8F9FA',
                                flexShrink: 0,
                              }}
                            />
                          ) : (
                            <div
                              style={{
                                width: 46,
                                height: 46,
                                borderRadius: 10,
                                display: 'grid',
                                placeItems: 'center',
                                background: 'var(--well-bg)',
                                flexShrink: 0,
                              }}
                            >
                              <Truck size={18} aria-hidden="true" />
                            </div>
                          )}
                          <div>
                            <div className="cell-strong">{a.nombre}</div>
                            <div className="cell-muted">
                              {a.categoria} · {a.placasSerie || 'S/N'}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td>
                        <div className="cell-strong">{obraNames.get(a.obraId) ?? a.obraId}</div>
                        <div className="cell-muted">{a.responsableNombre || 'Sin asignar'}</div>
                      </td>
                      <td className="cell-nowrap">
                        <div className="fuel-cell-row">
                          <span className="num cell-strong">{tankLevel}%</span>
                          <div className="fuel-bar-track" aria-hidden="true">
                            <div
                              className={`fuel-bar-fill ${tankLevel <= 20 ? 'low' : ''}`}
                              style={{ width: `${tankLevel}%` }}
                            />
                          </div>
                        </div>
                        <div className="cell-muted num" style={{ fontSize: 11.5 }}>
                          {a.kilometrajeActual.toLocaleString('es-MX')} km
                        </div>
                      </td>
                      <td className="cell-nowrap">
                        {a.alertaAnomalia ? (
                          <span className="badge badge-red" title={a.motivoAnomalia}>
                            Anomalía ({a.ultimoConsumoPorcentaje ?? 0}%)
                          </span>
                        ) : (a.ultimoConsumoPorcentaje ?? 0) > 0 ? (
                          <span className="num cell-muted">-{a.ultimoConsumoPorcentaje}%</span>
                        ) : (
                          <span className="cell-muted">Normal</span>
                        )}
                      </td>
                      <td className="cell-nowrap">
                        {a.estado === 'Operativo' ? (
                          <span className="cell-muted">Operativo</span>
                        ) : (
                          <span className={`badge ${badgeForStatus(a.estado)}`}>{a.estado}</span>
                        )}
                      </td>
                      <td
                        className="cell-nowrap col-actions"
                        onClick={(e) => e.stopPropagation()}
                      >
                        <div className="row-actions">
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Registrar gasolina y km"
                            aria-label="Registrar gasolina y kilometraje"
                            onClick={() => openFuelModal(a)}
                          >
                            <Fuel size={16} aria-hidden="true" />
                          </button>
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Editar activo"
                            aria-label="Editar activo"
                            onClick={() => openEditor(a)}
                          >
                            <Pencil size={16} aria-hidden="true" />
                          </button>
                          <div className="overflow-wrap">
                            <button
                              type="button"
                              className="icon-btn"
                              data-tooltip="Más acciones"
                              aria-label="Más acciones"
                              onClick={() => setOpenMenuId(openMenuId === a.id ? null : a.id)}
                            >
                              <MoreHorizontal size={16} aria-hidden="true" />
                            </button>
                            {openMenuId === a.id && (
                              <div className="overflow-menu" role="menu">
                                {ASSET_STATUSES.map((st) => (
                                  <button
                                    key={st}
                                    type="button"
                                    className="overflow-item"
                                    onClick={() => void handleQuickStatus(a, st)}
                                  >
                                    <span>Marcar {st}</span>
                                  </button>
                                ))}
                                <button
                                  type="button"
                                  className="overflow-item overflow-item-danger"
                                  onClick={() => void handleDelete(a)}
                                >
                                  <Trash2 size={15} aria-hidden="true" />
                                  <span>Eliminar activo</span>
                                </button>
                              </div>
                            )}
                          </div>
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Fuel & Mileage Measurement + Worker Assignment Modal */}
      {fuelTarget && liveFuelEval && (
        <div className="geo-modal-backdrop" onClick={() => !savingFuel && setFuelTarget(null)}>
          <div
            className="geo-confirm-modal"
            role="dialog"
            aria-modal="true"
            aria-label="Control de combustible y kilometraje"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="geo-confirm-head">
              <div>
                <h3>Combustible y Km · {fuelTarget.nombre}</h3>
                <p className="cell-muted">
                  Previo: {Math.round(fuelTarget.nivelTanquePorcentaje ?? 100)}% tanque ·{' '}
                  {fuelTarget.kilometrajeActual.toLocaleString('es-MX')} km
                </p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => !savingFuel && setFuelTarget(null)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form onSubmit={(e) => void handleSaveFuelReading(e)}>
              <div className="form-group">
                <label htmlFor="fuel-emp">Trabajador asignado</label>
                <select
                  id="fuel-emp"
                  className="input"
                  value={fuelEmpId}
                  onChange={(e) => setFuelEmpId(e.target.value)}
                >
                  <option value="">Sin asignar</option>
                  {empleados.map((emp) => (
                    <option key={emp.id} value={emp.id}>
                      {emp.nombre}
                    </option>
                  ))}
                </select>
              </div>

              <div className="form-group">
                <div className="geo-slider-head">
                  <label htmlFor="fuel-tank">Nivel actual del tanque</label>
                  <span className="badge badge-blue num">{fuelTankNew}%</span>
                </div>
                <input
                  id="fuel-tank"
                  type="range"
                  min={0}
                  max={100}
                  step={5}
                  value={fuelTankNew}
                  onChange={(e) => setFuelTankNew(Number(e.target.value))}
                  className="geo-range"
                  style={{ '--range-progress': `${fuelTankNew}%` } as CSSProperties}
                />
              </div>

              <div className="form-group">
                <label htmlFor="fuel-km">Kilometraje actual</label>
                <input
                  id="fuel-km"
                  type="number"
                  min={0}
                  step="1"
                  className="input num"
                  value={fuelKmNew}
                  onChange={(e) => setFuelKmNew(e.target.value)}
                  required
                />
              </div>

              <div className="geo-diff-box">
                <div className="geo-diff-row">
                  <span className="cell-muted">Consumo del tanque</span>
                  <strong className="num">
                    {liveFuelEval.consumoPorcentaje}% (~{liveFuelEval.litrosEstimados} L)
                  </strong>
                </div>
                <div className="geo-diff-row">
                  <span className="cell-muted">Distancia recorrida</span>
                  <strong className="num">{liveFuelEval.deltaKm} km</strong>
                </div>
                {liveFuelEval.litrosPor100Km !== undefined && (
                  <div className="geo-diff-row">
                    <span className="cell-muted">Rendimiento estimado</span>
                    <strong className="num">{liveFuelEval.litrosPor100Km} L / 100 km</strong>
                  </div>
                )}
              </div>

              {liveFuelEval.anomalia && (
                <div className="alert-error" style={{ marginTop: 12, marginBottom: 0 }}>
                  <strong>Anomalía detectada:</strong> {liveFuelEval.motivo} Al guardar se enviará
                  notificación al Administrador.
                </div>
              )}

              <div className="geo-confirm-actions" style={{ marginTop: 14 }}>
                <button
                  type="button"
                  className="btn btn-outline"
                  disabled={savingFuel}
                  onClick={() => setFuelTarget(null)}
                >
                  Cancelar
                </button>
                <button type="submit" className="btn btn-primary" disabled={savingFuel}>
                  {savingFuel ? 'Guardando…' : 'Registrar medición'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Asset Operational Timeline & Continuity Drawer (opens on row click) */}
      {timelineTarget && (() => {
        const linkedGastos = gastos.filter((g) => g.activoId === timelineTarget.id);
        type UnifiedEntry = {
          id: string;
          fecha: Date;
          kind: 'fuel' | 'anomaly' | 'event' | 'money' | 'ticket';
          badge: string;
          title: string;
          detail: string;
        };
        const entries: UnifiedEntry[] = [];
        for (const m of timelineTarget.historialCombustible ?? []) {
          entries.push({
            id: `f_${m.id}`,
            fecha: new Date(m.fechaIso),
            kind: m.anomalia ? 'anomaly' : 'fuel',
            badge: m.anomalia ? 'Anomalía' : 'Entrega / Combustible',
            title: `${m.empleadoNombre} entregó con ${Math.round(m.nivelNuevoPct)}% tanque · ${m.kmNuevo.toLocaleString('es-MX')} km`,
            detail: m.anomalia
              ? (m.motivoAnomalia ?? 'Consumo fuera de rango')
              : `Consumo ${m.consumoPorcentaje}% (~${m.litrosEstimados} L) · Recorrido ${Math.round(m.kmNuevo - m.kmAnterior)} km`,
          });
        }
        for (const ev of timelineTarget.historial ?? []) {
          entries.push({
            id: `e_${ev.id}`,
            fecha: new Date(ev.fechaIso),
            kind:
              ev.tipo === 'Requisición de Fondos' || ev.tipo === 'Petición de Dinero'
                ? 'money'
                : ev.tipo === 'Comprobación de Gasto' || ev.tipo === 'Ticket de Compra'
                  ? 'ticket'
                  : 'event',
            badge: ev.tipo,
            title: ev.descripcion,
            detail:
              ev.costo !== undefined
                ? `Importe: $${ev.costo.toLocaleString('es-MX')} MXN`
                : ev.kilometraje !== undefined
                  ? `${ev.kilometraje.toLocaleString('es-MX')} km/hrs`
                  : 'Registro operativo',
          });
        }
        for (const g of linkedGastos) {
          entries.push({
            id: `g_${g.id}`,
            fecha: g.fecha,
            kind: g.tipoGasto === 'PETICION_DINERO' ? 'money' : 'ticket',
            badge: g.tipoGasto === 'PETICION_DINERO' ? 'Requisición' : 'Comprobante',
            title: `${g.concepto} · $${g.monto.toLocaleString('es-MX')} MXN`,
            detail: `${g.empleadoNombre} · Estado: ${g.estado}`,
          });
        }
        entries.sort((a, b) => b.fecha.getTime() - a.fecha.getTime());

        const thumb = toImgSrc(timelineTarget.fotoBase64);

        return (
          <div className="slide-overlay" onClick={() => setTimelineTargetId(null)}>
            <div
              className="slide-drawer slide-drawer-wide"
              role="dialog"
              aria-modal="true"
              aria-label={`Bitácora de ${timelineTarget.nombre}`}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="slide-header">
                <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                  {thumb ? (
                    <img
                      src={thumb}
                      alt={timelineTarget.nombre}
                      style={{
                        width: 48,
                        height: 48,
                        borderRadius: 10,
                        objectFit: 'cover',
                        border: '1px solid var(--border-subtle)',
                      }}
                    />
                  ) : (
                    <div
                      style={{
                        width: 48,
                        height: 48,
                        borderRadius: 10,
                        display: 'grid',
                        placeItems: 'center',
                        background: 'var(--well-bg)',
                      }}
                    >
                      <Truck size={20} aria-hidden="true" />
                    </div>
                  )}
                  <div>
                    <h3>{timelineTarget.nombre}</h3>
                    <span className="cell-muted" style={{ fontSize: 12.5 }}>
                      {timelineTarget.categoria} · {obraNames.get(timelineTarget.obraId) ?? timelineTarget.obraId} ·{' '}
                      {timelineTarget.responsableNombre || 'Sin operador'}
                    </span>
                  </div>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button
                    type="button"
                    className="icon-btn"
                    title="Editar ficha técnica (nombre, alias, serie)"
                    aria-label="Editar ficha"
                    onClick={() => {
                      const target = timelineTarget;
                      setTimelineTargetId(null);
                      openEditor(target);
                    }}
                  >
                    <Pencil size={16} aria-hidden="true" />
                  </button>
                  <button
                    type="button"
                    className="icon-btn"
                    aria-label="Cerrar bitácora"
                    onClick={() => setTimelineTargetId(null)}
                  >
                    <X size={18} aria-hidden="true" />
                  </button>
                </div>
              </div>

              <div className="slide-body">
                {/* Quick live summary strip */}
                <div className="asset-timeline-stats">
                  <div className="asset-timeline-stat">
                    <span className="cell-muted">Tanque</span>
                    <strong className="num">
                      {Math.round(timelineTarget.nivelTanquePorcentaje ?? 100)}%
                    </strong>
                  </div>
                  <div className="asset-timeline-stat">
                    <span className="cell-muted">Kilometraje</span>
                    <strong className="num">
                      {timelineTarget.kilometrajeActual.toLocaleString('es-MX')} km
                    </strong>
                  </div>
                  <div className="asset-timeline-stat">
                    <span className="cell-muted">Estado</span>
                    <span className={`badge ${badgeForStatus(timelineTarget.estado)}`}>
                      {timelineTarget.estado}
                    </span>
                  </div>
                </div>

                {/* Continuity Quick Actions */}
                <div className="asset-timeline-actions">
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => {
                      const target = timelineTarget;
                      openFuelModal(target);
                    }}
                  >
                    <Fuel size={14} aria-hidden="true" /> Gasolina / Km
                  </button>
                  <button
                    type="button"
                    className={`btn ${timelineActionMode === 'event' ? 'btn-primary' : 'btn-outline'}`}
                    onClick={() =>
                      setTimelineActionMode((m) => (m === 'event' ? 'none' : 'event'))
                    }
                  >
                    <Wrench size={14} aria-hidden="true" /> Evento / Falla
                  </button>
                  <button
                    type="button"
                    className={`btn ${timelineActionMode === 'money' ? 'btn-primary' : 'btn-outline'}`}
                    onClick={() =>
                      setTimelineActionMode((m) => (m === 'money' ? 'none' : 'money'))
                    }
                  >
                    <Receipt size={14} aria-hidden="true" /> Requisición / Comprobación
                  </button>
                </div>

                {/* Inline Form 1: Operational Event / Failure / Reassignment */}
                {timelineActionMode === 'event' && (
                  <form className="asset-inline-form" onSubmit={(e) => void handleSaveTimelineEvent(e)}>
                    <div className="asset-inline-form-title">Registrar continuidad / falla</div>
                    <div className="form-row-2">
                      <div className="form-group">
                        <label htmlFor="ev-tipo">Tipo</label>
                        <select
                          id="ev-tipo"
                          className="input"
                          value={evTipo}
                          onChange={(e) =>
                            setEvTipo(
                              e.target.value as 'Falla' | 'Asignación' | 'Mantenimiento' | 'Refacción',
                            )
                          }
                        >
                          <option value="Falla">Falla / Daño</option>
                          <option value="Asignación">Cambio de operador</option>
                          <option value="Mantenimiento">Mantenimiento</option>
                          <option value="Refacción">Refacción requerida</option>
                        </select>
                      </div>
                      <div className="form-group">
                        <label htmlFor="ev-estado">Estado actual</label>
                        <select
                          id="ev-estado"
                          className="input"
                          value={evEstado}
                          onChange={(e) => setEvEstado(e.target.value)}
                        >
                          {ASSET_STATUSES.map((st) => (
                            <option key={st} value={st}>
                              {st}
                            </option>
                          ))}
                        </select>
                      </div>
                    </div>

                    <div className="form-group">
                      <label htmlFor="ev-resp">Operador asignado</label>
                      <select
                        id="ev-resp"
                        className="input"
                        value={evRespId}
                        onChange={(e) => setEvRespId(e.target.value)}
                      >
                        <option value="">Sin asignar</option>
                        {empleados.map((emp) => (
                          <option key={emp.id} value={emp.id}>
                            {emp.nombre}
                          </option>
                        ))}
                      </select>
                    </div>

                    <div className="form-group">
                      <label htmlFor="ev-desc">¿Qué sucedió con el activo?</label>
                      <textarea
                        id="ev-desc"
                        className="input"
                        rows={2}
                        placeholder="Ej. Se rompió el disco de corte de concreto; equipo detenido en obra."
                        value={evDescripcion}
                        onChange={(e) => setEvDescripcion(e.target.value)}
                        required
                      />
                    </div>

                    <div className="geo-confirm-actions">
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => setTimelineActionMode('none')}
                      >
                        Cancelar
                      </button>
                      <button type="submit" className="btn btn-primary" disabled={savingTimeline}>
                        {savingTimeline ? 'Guardando…' : 'Guardar en bitácora'}
                      </button>
                    </div>
                  </form>
                )}

                {/* Inline Form 2: ERP Funds Requisition OR Expense Verification */}
                {timelineActionMode === 'money' && (
                  <form className="asset-inline-form" onSubmit={(e) => void handleSaveTimelineMoney(e)}>
                    <div className="asset-inline-form-title">
                      Requisición de fondos / Comprobación de gasto
                    </div>
                    <div className="preset-group" style={{ marginBottom: 10 }}>
                      <button
                        type="button"
                        className={`preset-tab ${moneyTipo === 'PETICION_DINERO' ? 'active' : ''}`}
                        onClick={() => setMoneyTipo('PETICION_DINERO')}
                      >
                        Requisición de fondos
                      </button>
                      <button
                        type="button"
                        className={`preset-tab ${moneyTipo === 'TICKET_COMPRA' ? 'active' : ''}`}
                        onClick={() => setMoneyTipo('TICKET_COMPRA')}
                      >
                        Comprobación de gasto
                      </button>
                    </div>

                    <div className="form-row-2">
                      <div className="form-group">
                        <label htmlFor="mon-conc">Refacción / Concepto</label>
                        <input
                          id="mon-conc"
                          className="input"
                          placeholder='Ej. Disco diamante 14" nuevo'
                          value={moneyConcepto}
                          onChange={(e) => setMoneyConcepto(e.target.value)}
                          required
                        />
                      </div>
                      <div className="form-group">
                        <label htmlFor="mon-monto">Importe (MXN)</label>
                        <input
                          id="mon-monto"
                          type="number"
                          min={1}
                          step="0.01"
                          className="input num"
                          placeholder="0.00"
                          value={moneyMonto}
                          onChange={(e) => setMoneyMonto(e.target.value)}
                          required
                        />
                      </div>
                    </div>

                    <div className="form-group">
                      <label htmlFor="mon-foto">
                        {moneyTipo === 'TICKET_COMPRA'
                          ? 'Comprobante / factura de compra'
                          : 'Cotización o evidencia (opcional)'}
                      </label>
                      <input
                        id="mon-foto"
                        type="file"
                        accept="image/jpeg,image/png"
                        className="input"
                        onChange={(e) => void handleUploadMoneyPhoto(e)}
                      />
                    </div>

                    <div className="geo-confirm-actions">
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => setTimelineActionMode('none')}
                      >
                        Cancelar
                      </button>
                      <button type="submit" className="btn btn-primary" disabled={savingTimeline}>
                        {savingTimeline
                          ? 'Enviando…'
                          : moneyTipo === 'PETICION_DINERO'
                            ? 'Enviar requisición'
                            : 'Registrar comprobante'}
                      </button>
                    </div>
                  </form>
                )}

                {/* Unified Chronological Timeline Feed */}
                <div className="asset-timeline-section-head">
                  <Clock size={14} aria-hidden="true" />
                  <span>Historial y continuidad ({entries.length})</span>
                </div>

                {entries.length === 0 ? (
                  <div className="alerts-popover-empty cell-muted">
                    Sin movimientos en la bitácora aún. Registra entregas de combustible,
                    cambios de operador, fallas o peticiones de refacciones arriba.
                  </div>
                ) : (
                  <div className="asset-timeline-feed">
                    {entries.map((entry) => (
                      <div
                        key={entry.id}
                        className={`asset-timeline-item kind-${entry.kind}`}
                      >
                        <div className="asset-timeline-item-top">
                          <span
                            className={`badge ${
                              entry.kind === 'anomaly'
                                ? 'badge-red'
                                : entry.kind === 'money'
                                  ? 'badge-amber'
                                  : entry.kind === 'ticket'
                                    ? 'badge-green'
                                    : entry.kind === 'fuel'
                                      ? 'badge-blue'
                                      : 'badge-slate'
                            }`}
                          >
                            {entry.badge}
                          </span>
                          <span className="cell-muted num" style={{ fontSize: 11 }}>
                            {entry.fecha.toLocaleDateString('es-MX')}{' '}
                            {entry.fecha.toLocaleTimeString('es-MX', {
                              hour: '2-digit',
                              minute: '2-digit',
                            })}
                          </span>
                        </div>
                        <div className="asset-timeline-item-title">{entry.title}</div>
                        <div className="asset-timeline-item-detail cell-muted">
                          {entry.detail}
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>
          </div>
        );
      })()}

      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Editor de activo"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{editing ? 'Editar Activo' : 'Nuevo Activo'}</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleSave}>
              <div className="form-group">
                <label htmlFor="ac-foto">Fotografía del activo / maquinaria</label>
                <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                  {toImgSrc(fotoBase64) ? (
                    <img
                      src={toImgSrc(fotoBase64)!}
                      alt={nombre || 'Vista previa'}
                      style={{
                        width: 68,
                        height: 68,
                        borderRadius: 12,
                        objectFit: 'cover',
                        border: '1px solid var(--border-subtle)',
                        background: '#F8F9FA',
                      }}
                    />
                  ) : (
                    <div
                      style={{
                        width: 68,
                        height: 68,
                        borderRadius: 12,
                        display: 'grid',
                        placeItems: 'center',
                        background: 'var(--well-bg)',
                      }}
                    >
                      <Camera size={20} aria-hidden="true" />
                    </div>
                  )}
                  <input
                    id="ac-foto"
                    type="file"
                    accept="image/jpeg,image/png"
                    className="input"
                    onChange={(e) => void handleUploadAssetPhoto(e)}
                  />
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="ac-nom">Nombre del activo</label>
                <input
                  id="ac-nom"
                  className="input"
                  placeholder="Ej. Nissan NP300 Blanca"
                  value={nombre}
                  onChange={(e) => setNombre(e.target.value)}
                  required
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-cat">Categoría</label>
                  <select
                    id="ac-cat"
                    className="input"
                    value={categoria}
                    onChange={(e) => setCategoria(e.target.value)}
                  >
                    {ASSET_CATEGORIES.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="ac-est">Estado</label>
                  <select
                    id="ac-est"
                    className="input"
                    value={estado}
                    onChange={(e) => setEstado(e.target.value)}
                  >
                    {ASSET_STATUSES.map((s) => (
                      <option key={s} value={s}>
                        {s}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-pl">Placas / Serie</label>
                  <input
                    id="ac-pl"
                    className="input"
                    value={placasSerie}
                    onChange={(e) => setPlacasSerie(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="ac-km">Kilometraje / Horas</label>
                  <input
                    id="ac-km"
                    type="number"
                    min={0}
                    className="input"
                    value={km}
                    onChange={(e) => setKm(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-row-3">
                <div className="form-group">
                  <label htmlFor="ac-tank">Tanque (%)</label>
                  <input
                    id="ac-tank"
                    type="number"
                    min={0}
                    max={100}
                    className="input num"
                    value={tankPct}
                    onChange={(e) => setTankPct(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="ac-cap">Capacidad (L)</label>
                  <input
                    id="ac-cap"
                    type="number"
                    min={1}
                    max={5000}
                    className="input num"
                    value={tankCap}
                    onChange={(e) => setTankCap(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="ac-exp">L/100km esp.</label>
                  <input
                    id="ac-exp"
                    type="number"
                    min={1}
                    max={500}
                    step="0.5"
                    className="input num"
                    value={expectedL100}
                    onChange={(e) => setExpectedL100(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-ob">Obra asignada</label>
                  <select
                    id="ac-ob"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="ac-resp">Trabajador asignado</label>
                  <select
                    id="ac-resp"
                    className="input"
                    value={responsableId}
                    onChange={(e) => setResponsableId(e.target.value)}
                  >
                    <option value="">Sin asignar</option>
                    {empleados.map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="ac-fal">Fallas reportadas</label>
                <textarea
                  id="ac-fal"
                  className="input"
                  rows={2}
                  value={fallas}
                  onChange={(e) => setFallas(e.target.value)}
                />
              </div>

              <div className="form-group">
                <label htmlFor="ac-ref">Refacciones pendientes</label>
                <textarea
                  id="ac-ref"
                  className="input"
                  rows={2}
                  value={refacciones}
                  onChange={(e) => setRefacciones(e.target.value)}
                />
              </div>

              <button type="submit" className="btn btn-primary btn-full">
                Guardar Activo
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 4. GASTOS Y TICKETS DE COMPRA ==================== */

const GASTO_CATEGORIES = ['Materiales', 'Combustible', 'Herramienta', 'Viáticos', 'Refacciones', 'Otro'];
const GASTO_STATUSES = ['Pendiente', 'Aprobado', 'Reembolsado', 'Rechazado'];

interface GastosModuleProps {
  user: WebUser;
  gastos: GastoTicket[];
  obras: Obra[];
  empleados: Empleado[];
  missingPermission: boolean;
}

export function GastosModuleView({
  user,
  gastos,
  obras,
  empleados,
  missingPermission,
}: GastosModuleProps) {
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [detailTicket, setDetailTicket] = useState<GastoTicket | null>(null);
  const [notaAdmin, setNotaAdmin] = useState('');
  const [newDrawerOpen, setNewDrawerOpen] = useState(false);
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [seeding, setSeeding] = useState(false);

  const authorizedWorkers = useMemo(
    () => empleados.filter((e) => e.activo && e.puedeRegistrarGastos),
    [empleados],
  );
  const canAddExpense = user.role === 'admin' || authorizedWorkers.length > 0;

  // New ticket fields
  const [empId, setEmpId] = useState('');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [concepto, setConcepto] = useState('');
  const [categoria, setCategoria] = useState(GASTO_CATEGORIES[0]);
  const [monto, setMonto] = useState('');
  const [requiereFactura, setRequiereFactura] = useState(false);
  const [rfc, setRfc] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);

  const filtered = useMemo(
    () => gastos.filter((g) => statusFilter === 'ALL' || g.estado === statusFilter),
    [gastos, statusFilter],
  );

  const totals = useMemo(() => {
    const pendientes = gastos.filter((g) => g.estado === 'Pendiente');
    const aprobados = gastos.filter((g) => g.estado === 'Aprobado' || g.estado === 'Reembolsado');
    return {
      pendCount: pendientes.length,
      pendMonto: pendientes.reduce((a, g) => a + g.monto, 0),
      aprobMonto: aprobados.reduce((a, g) => a + g.monto, 0),
    };
  }, [gastos]);

  const seedDemoGastos = async () => {
    setSeeding(true);
    setFeedback(null);
    try {
      const targetObra = obras[0]?.id ?? 'obra_01';
      let created = 0;
      const nowMs = Date.now();
      for (let i = 0; i < DEMO_GASTOS_SEED.length; i++) {
        const item = DEMO_GASTOS_SEED[i];
        if (gastos.some((g) => g.id === item.id)) continue;
        await setDoc(doc(db, 'gastos_tickets', item.id), {
          empleadoId: item.empleadoId,
          empleadoNombre: item.empleadoNombre,
          obraId: targetObra,
          concepto: item.concepto,
          categoria: item.categoria,
          monto: item.monto,
          requiereFactura: item.requiereFactura,
          rfcFactura: item.rfcFactura,
          estado: item.estado,
          ...(item.notaAdmin ? { notaAdmin: item.notaAdmin } : {}),
          fotoTicketBase64: item.fotoTicketBase64,
          fecha: Timestamp.fromMillis(nowMs - i * 8 * 3600 * 1000),
        });
        created++;
      }
      setFeedback(
        created > 0
          ? `Se cargaron ${created} tickets de obra de prueba con ilustraciones.`
          : 'Los 7 tickets de prueba ya estaban cargados.',
      );
    } catch {
      setFeedback('Error de permisos en Firestore al cargar tickets de prueba.');
    } finally {
      setSeeding(false);
    }
  };

  const updateTicketStatus = async (item: GastoTicket, estado: string, nota?: string) => {
    setOpenMenuId(null);
    try {
      await updateDoc(doc(db, 'gastos_tickets', item.id), {
        estado,
        ...(nota !== undefined ? { notaAdmin: nota.trim() } : {}),
      });
      setFeedback(`Ticket de ${item.empleadoNombre} marcado como ${estado}.`);
      setDetailTicket(null);
    } catch {
      setFeedback('Error de permisos al actualizar ticket.');
    }
  };

  const handleDelete = async (item: GastoTicket) => {
    setOpenMenuId(null);
    if (!window.confirm('¿Eliminar este ticket de gasto?')) return;
    try {
      await deleteDoc(doc(db, 'gastos_tickets', item.id));
      setFeedback('Ticket eliminado.');
    } catch {
      setFeedback('Error al eliminar ticket.');
    }
  };

  const handleUploadTicketPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 800, 0.65);
      setFotoBase64(b64);
    } catch {
      setFeedback('No se pudo cargar la foto del ticket.');
    }
  };

  const handleCreate = async (e: FormEvent) => {
    e.preventDefault();
    const numMonto = Number(monto);
    if (!concepto.trim() || !numMonto || numMonto <= 0) return;
    const emp = authorizedWorkers.find((x) => x.id === empId);
    const resolvedId = emp?.id ?? (empId === 'supervisor' ? 'supervisor' : 'admin');
    const resolvedName =
      emp?.nombre ?? (empId === 'supervisor' ? 'Supervisor de Obra' : 'Administración');
    try {
      await addDoc(collection(db, 'gastos_tickets'), {
        empleadoId: resolvedId,
        empleadoNombre: resolvedName,
        obraId,
        concepto: concepto.trim(),
        categoria,
        monto: numMonto,
        requiereFactura,
        rfcFactura: rfc.trim().toUpperCase(),
        estado: 'Pendiente',
        ...(fotoBase64 ? { fotoTicketBase64: fotoBase64 } : {}),
        fecha: Timestamp.now(),
      });
      setConcepto('');
      setMonto('');
      setRfc('');
      setFotoBase64(undefined);
      setNewDrawerOpen(false);
      setFeedback('Ticket de gasto registrado correctamente.');
    } catch {
      setFeedback('Error de permisos al crear ticket en Firestore.');
    }
  };

  const badgeForEstado = (st: string) => {
    if (st === 'Reembolsado' || st === 'Aprobado') return 'badge-green';
    if (st === 'Rechazado') return 'badge-red';
    return 'badge-orange';
  };

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && (
        <div className="win11-toast" role="status" aria-live="polite">
          <span className="win11-toast-text">{feedback}</span>
          <button
            type="button"
            className="win11-toast-close"
            aria-label="Cerrar aviso"
            onClick={() => setFeedback(null)}
          >
            <X size={12} aria-hidden="true" />
          </button>
        </div>
      )}

      <div className="kpi-grid-3">
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Tickets Pendientes</span>
            <Receipt size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value">{totals.pendCount}</div>
          <div className="kpi-sub">Esperando dictamen de Administración</div>
        </div>
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Monto Por Autorizar</span>
            <Receipt size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value">${totals.pendMonto.toFixed(2)}</div>
          <div className="kpi-sub">MXN en revisión</div>
        </div>
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Aprobado / Reembolsado</span>
            <Check size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value kpi-value-success">${totals.aprobMonto.toFixed(2)}</div>
          <div className="kpi-sub">MXN autorizados</div>
        </div>
      </div>

      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group">
            {['ALL', ...GASTO_STATUSES].map((st) => (
              <button
                key={st}
                type="button"
                className={`preset-tab ${statusFilter === st ? 'active' : ''}`}
                onClick={() => setStatusFilter(st)}
              >
                {st === 'ALL' ? `Todos (${gastos.length})` : st}
              </button>
            ))}
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
            <span className="cell-muted" style={{ fontSize: 12 }}>
              {authorizedWorkers.length} comisionado(s) en RH
            </span>
            {gastos.length < 7 && (
              <button
                type="button"
                className="btn btn-outline"
                disabled={seeding}
                onClick={() => void seedDemoGastos()}
              >
                <Sparkles size={15} aria-hidden="true" />
                {seeding ? 'Cargando…' : 'Cargar 7 ejemplos con tickets'}
              </button>
            )}
            {canAddExpense && (
              <button
                type="button"
                className="btn btn-primary"
                onClick={() => setNewDrawerOpen(true)}
              >
                <Plus size={15} aria-hidden="true" /> Registrar Ticket
              </button>
            )}
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Colaborador y Obra</th>
                <th>Concepto</th>
                <th>Monto</th>
                <th>Factura</th>
                <th>Estado</th>
                <th className="col-actions">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={7} className="cell-empty">
                    Sin tickets de compra registrados.
                  </td>
                </tr>
              ) : (
                filtered.map((g) => (
                  <tr
                    key={g.id}
                    className="row-clickable"
                    onClick={() => {
                      setDetailTicket(g);
                      setNotaAdmin(g.notaAdmin ?? '');
                    }}
                  >
                    <td className="cell-nowrap num">
                      {g.fecha.toLocaleDateString('es-MX')}
                    </td>
                    <td>
                      <div className="cell-strong">{g.empleadoNombre}</div>
                      <div className="cell-muted">{obraNames.get(g.obraId) ?? g.obraId}</div>
                    </td>
                    <td>
                      <div className="cell-strong">{g.concepto}</div>
                      <div
                        className="cell-muted"
                        style={{ display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}
                      >
                        <span>{g.categoria}</span>
                        {g.tipoGasto === 'PETICION_DINERO' && (
                          <span className="badge badge-amber">Requisición</span>
                        )}
                        {g.activoNombre && (
                          <span className="badge badge-blue">{g.activoNombre}</span>
                        )}
                      </div>
                    </td>
                    <td className="cell-nowrap num cell-strong">
                      ${g.monto.toFixed(2)}
                    </td>
                    <td className="cell-nowrap">
                      {g.requiereFactura ? (
                        <span className="badge badge-blue">
                          {g.rfcFactura || 'Factura'}
                        </span>
                      ) : (
                        <span className="cell-muted">Reembolso</span>
                      )}
                    </td>
                    <td className="cell-nowrap">
                      {g.estado === 'Pendiente' || g.estado === 'Rechazado' ? (
                        <span className={`badge ${badgeForEstado(g.estado)}`}>{g.estado}</span>
                      ) : (
                        <span className="cell-muted">{g.estado}</span>
                      )}
                    </td>
                    <td
                      className="cell-nowrap col-actions"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <div className="row-actions">
                        <button
                          type="button"
                          className="icon-btn"
                          data-tooltip="Ver detalle y foto"
                          aria-label="Ver detalle y foto"
                          onClick={() => {
                            setDetailTicket(g);
                            setNotaAdmin(g.notaAdmin ?? '');
                          }}
                        >
                          <Eye size={16} aria-hidden="true" />
                        </button>
                        <button
                          type="button"
                          className="icon-btn"
                          data-tooltip="Aprobar gasto"
                          aria-label="Aprobar gasto"
                          onClick={() => void updateTicketStatus(g, 'Aprobado')}
                        >
                          <Check size={16} aria-hidden="true" />
                        </button>
                        <div className="overflow-wrap">
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Más acciones"
                            aria-label="Más acciones"
                            onClick={() => setOpenMenuId(openMenuId === g.id ? null : g.id)}
                          >
                            <MoreHorizontal size={16} aria-hidden="true" />
                          </button>
                          {openMenuId === g.id && (
                            <div className="overflow-menu" role="menu">
                              <button
                                type="button"
                                className="overflow-item"
                                onClick={() => void updateTicketStatus(g, 'Reembolsado')}
                              >
                                <span>Marcar Reembolsado</span>
                              </button>
                              <button
                                type="button"
                                className="overflow-item"
                                onClick={() => void updateTicketStatus(g, 'Rechazado')}
                              >
                                <span>Rechazar ticket</span>
                              </button>
                              <button
                                type="button"
                                className="overflow-item overflow-item-danger"
                                onClick={() => void handleDelete(g)}
                              >
                                <Trash2 size={15} aria-hidden="true" />
                                <span>Eliminar</span>
                              </button>
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Ticket Detail & Approval Drawer */}
      {detailTicket && (
        <div className="slide-overlay" onClick={() => setDetailTicket(null)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Detalle del ticket"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{detailTicket.concepto}</h3>
                <div className="ticket-meta">
                  <span className={`badge ${badgeForEstado(detailTicket.estado)}`}>
                    {detailTicket.estado}
                  </span>
                  <span className="badge badge-slate">{detailTicket.categoria}</span>
                  <span className="badge badge-blue">${detailTicket.monto.toFixed(2)} MXN</span>
                </div>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDetailTicket(null)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <div className="slide-body">
              <div className="proposal-section">
                <span className="proposal-label">Solicitante y Obra</span>
                <p className="proposal-text">
                  {detailTicket.empleadoNombre} ({obraNames.get(detailTicket.obraId) ?? detailTicket.obraId})
                </p>
              </div>

              {detailTicket.requiereFactura && (
                <div className="proposal-section">
                  <span className="proposal-label">Facturación</span>
                  <p className="proposal-text">
                    RFC: {detailTicket.rfcFactura || 'Solicitada sin RFC especificado'}
                  </p>
                </div>
              )}

              {toImgSrc(detailTicket.fotoTicketBase64) && (
                <img
                  src={toImgSrc(detailTicket.fotoTicketBase64) ?? ''}
                  alt="Comprobante de compra"
                  className="evidence-img"
                />
              )}

              <div className="form-group">
                <label htmlFor="gt-nota">Nota de Administración / Folio</label>
                <textarea
                  id="gt-nota"
                  className="input"
                  rows={2}
                  value={notaAdmin}
                  onChange={(e) => setNotaAdmin(e.target.value)}
                />
              </div>

              <div className="action-group">
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => void updateTicketStatus(detailTicket, 'Aprobado', notaAdmin)}
                >
                  Aprobar
                </button>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => void updateTicketStatus(detailTicket, 'Reembolsado', notaAdmin)}
                >
                  Reembolsado
                </button>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => void updateTicketStatus(detailTicket, 'Rechazado', notaAdmin)}
                >
                  Rechazar
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* New Ticket Drawer */}
      {newDrawerOpen && (
        <div className="slide-overlay" onClick={() => setNewDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Registrar ticket de compra"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Nuevo Ticket</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setNewDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreate}>
              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="nt-emp">Personal autorizado</label>
                  <select
                    id="nt-emp"
                    className="input"
                    value={empId}
                    onChange={(e) => setEmpId(e.target.value)}
                  >
                    <option value="">Administración</option>
                    <option value="supervisor">Supervisor de Obra</option>
                    {authorizedWorkers.map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.nombre} (Comisión)
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="nt-ob">Obra</label>
                  <select
                    id="nt-ob"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="nt-con">Concepto de compra</label>
                <input
                  id="nt-con"
                  className="input"
                  placeholder="Ej. Cemento, diésel, tornillería…"
                  value={concepto}
                  onChange={(e) => setConcepto(e.target.value)}
                  required
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="nt-cat">Categoría</label>
                  <select
                    id="nt-cat"
                    className="input"
                    value={categoria}
                    onChange={(e) => setCategoria(e.target.value)}
                  >
                    {GASTO_CATEGORIES.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="nt-mon">Monto (MXN)</label>
                  <input
                    id="nt-mon"
                    type="number"
                    step="0.01"
                    min="1"
                    className="input"
                    value={monto}
                    onChange={(e) => setMonto(e.target.value)}
                    required
                  />
                </div>
              </div>

              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={requiereFactura}
                  onChange={(e) => setRequiereFactura(e.target.checked)}
                />
                <span>Requiere factura fiscal</span>
              </label>

              {requiereFactura && (
                <div className="form-group">
                  <label htmlFor="nt-rfc">RFC de facturación</label>
                  <input
                    id="nt-rfc"
                    className="input"
                    value={rfc}
                    onChange={(e) => setRfc(e.target.value)}
                  />
                </div>
              )}

              <label className="btn btn-outline file-upload-label">
                <Camera size={15} aria-hidden="true" />
                {fotoBase64 ? 'Foto del ticket lista (cambiar)' : 'Subir foto del ticket'}
                <input
                  type="file"
                  accept="image/jpeg,image/png"
                  className="sr-only"
                  onChange={(e) => void handleUploadTicketPhoto(e)}
                />
              </label>

              <button type="submit" className="btn btn-primary btn-full">
                Guardar Ticket
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 5. AVANCES DE OBRA Y PLANEACIÓN ==================== */

const FASES_OBRA = ['Preliminares', 'Cimentación', 'Estructura', 'Albañilería', 'Instalaciones', 'Acabados'];

interface AvancesModuleProps {
  user: WebUser;
  avances: AvanceObra[];
  obras: Obra[];
  selectedObraId?: string;
  missingPermission: boolean;
  chatDrawerOpen?: boolean;
  onChatDrawerOpenChange?: (open: boolean) => void;
  onChatCountChange?: (count: number) => void;
}

export function AvancesModuleView({
  user,
  avances,
  obras,
  selectedObraId,
  missingPermission,
  chatDrawerOpen: controlledChatOpen,
  onChatDrawerOpenChange,
  onChatCountChange,
}: AvancesModuleProps) {
  const [estadoFilter, setEstadoFilter] = useState<'ALL' | EstadoMetaObra>('ALL');
  const [obraFilter, setObraFilter] = useState(selectedObraId ?? 'ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [localChatOpen, setLocalChatOpen] = useState(false);
  const chatDrawerOpen = controlledChatOpen ?? localChatOpen;
  const setChatDrawerOpen = (open: boolean) => {
    setLocalChatOpen(open);
    onChatDrawerOpenChange?.(open);
  };
  const [isDesktop, setIsDesktop] = useState<boolean>(() =>
    typeof window !== 'undefined' ? window.innerWidth >= 820 : true,
  );
  // Desktop starts EXPANDED (toggledIds tracks collapsed cards); mobile starts COLLAPSED (toggledIds tracks expanded cards)
  const [toggledIds, setToggledIds] = useState<Record<string, boolean>>({});
  const [busySubKey, setBusySubKey] = useState<string | null>(null);
  const [addingLineId, setAddingLineId] = useState<string | null>(null);
  const [lineErrors, setLineErrors] = useState<Record<string, string | null>>({});
  const [newLineDrafts, setNewLineDrafts] = useState<
    Record<string, { titulo: string; fechaLimite: string }>
  >({});
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  useEffect(() => {
    const onResize = () => setIsDesktop(window.innerWidth >= 820);
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, []);

  const defaultDeadlineStr = (offsetDays = 3) => {
    const d = new Date(Date.now() + offsetDays * 86400000);
    return d.toISOString().slice(0, 10);
  };

  const [obraId, setObraId] = useState(selectedObraId ?? obras[0]?.id ?? 'obra_01');
  const [titulo, setTitulo] = useState('');
  const [fase, setFase] = useState(FASES_OBRA[2]);
  const [descripcion, setDescripcion] = useState('');
  const [draftLines, setDraftLines] = useState<Array<{ titulo: string; fechaLimite: string }>>([
    { titulo: '', fechaLimite: defaultDeadlineStr(3) },
  ]);

  // Live Admin <-> Supervisor site chat state (opens in dedicated solid drawer)
  const [mensajesObra, setMensajesObra] = useState<MensajeObra[]>([]);
  const [chatObraId, setChatObraId] = useState(selectedObraId ?? obras[0]?.id ?? 'obra_01');
  const [chatTexto, setChatTexto] = useState('');
  const [chatFoto, setChatFoto] = useState<string | undefined>(undefined);
  const [chatSending, setChatSending] = useState(false);

  // Sync automatically whenever the topbar Obra selector changes
  useEffect(() => {
    if (!selectedObraId) return;
    setObraFilter(selectedObraId);
    setChatObraId(selectedObraId);
    setObraId(selectedObraId);
  }, [selectedObraId]);

  const activeChatObraId = selectedObraId ?? (obraFilter !== 'ALL' ? obraFilter : chatObraId);

  useEffect(() => {
    const q = query(collection(db, 'mensajes_obra'), orderBy('fecha', 'asc'));
    const unsub = onSnapshot(
      q,
      (snap) => {
        const list: MensajeObra[] = snap.docs.map((d) => {
          const data = d.data();
          const rawFecha = data.fecha;
          let fecha = new Date();
          if (rawFecha instanceof Timestamp) {
            fecha = rawFecha.toDate();
          } else if (typeof rawFecha === 'string') {
            const parsed = new Date(rawFecha);
            if (!Number.isNaN(parsed.getTime())) fecha = parsed;
          }
          return {
            id: d.id,
            obraId: String(data.obraId ?? 'obra_01'),
            autorRol: data.autorRol === 'ADMIN' ? 'ADMIN' : 'SUPERVISOR',
            autorNombre: String(
              data.autorNombre ?? (data.autorRol === 'ADMIN' ? 'Administrador' : 'Supervisor'),
            ),
            texto: String(data.texto ?? ''),
            fotoBase64:
              typeof data.fotoBase64 === 'string' && data.fotoBase64.length > 0
                ? data.fotoBase64
                : undefined,
            fecha,
          };
        });
        setMensajesObra(list);
      },
      () => {
        setMensajesObra([]);
      },
    );
    return () => unsub();
  }, []);

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);

  const chatMessagesForObra = useMemo(
    () => mensajesObra.filter((m) => m.obraId === activeChatObraId),
    [mensajesObra, activeChatObraId],
  );

  // Track last-read timestamp per Obra for Admin so ONLY unread Supervisor messages show a badge
  const [chatLastReadMap, setChatLastReadMap] = useState<Record<string, number>>(() => {
    try {
      const raw = localStorage.getItem('cc_web_chat_last_read_admin');
      return raw ? (JSON.parse(raw) as Record<string, number>) : {};
    } catch {
      return {};
    }
  });

  const markObraChatRead = (targetObraId: string, latestMsgMs = 0) => {
    const nextMs = Math.max(Date.now(), latestMsgMs);
    setChatLastReadMap((prev) => {
      if ((prev[targetObraId] ?? 0) >= nextMs) return prev;
      const updated = { ...prev, [targetObraId]: nextMs };
      try {
        localStorage.setItem('cc_web_chat_last_read_admin', JSON.stringify(updated));
      } catch {
        // ignore storage quota
      }
      return updated;
    });
  };

  const unreadChatForObra = useMemo(() => {
    if (chatMessagesForObra.length === 0) return 0;
    let lastReadMs = chatLastReadMap[activeChatObraId] ?? 0;
    // Any message sent by Admin itself means Admin has read everything up to that message
    for (const m of chatMessagesForObra) {
      if (m.autorRol === 'ADMIN' && m.fecha.getTime() > lastReadMs) {
        lastReadMs = m.fecha.getTime();
      }
    }
    return chatMessagesForObra.filter(
      (m) => m.autorRol === 'SUPERVISOR' && m.fecha.getTime() > lastReadMs,
    ).length;
  }, [chatMessagesForObra, chatLastReadMap, activeChatObraId]);

  useEffect(() => {
    if (chatDrawerOpen) {
      const latestMs = chatMessagesForObra.reduce(
        (acc, m) => Math.max(acc, m.fecha.getTime()),
        0,
      );
      markObraChatRead(activeChatObraId, latestMs);
    }
  }, [chatDrawerOpen, activeChatObraId, chatMessagesForObra]);

  useEffect(() => {
    onChatCountChange?.(chatDrawerOpen ? 0 : unreadChatForObra);
  }, [unreadChatForObra, chatDrawerOpen, onChatCountChange]);

  // Auto-dismiss compact Windows 11-style bottom toast after 3.8s
  useEffect(() => {
    if (!feedback) return;
    const t = window.setTimeout(() => setFeedback(null), 3800);
    return () => window.clearTimeout(t);
  }, [feedback]);

  const siteAvances = useMemo(() => {
    const targetObra = selectedObraId ?? obraFilter;
    return avances.filter((a) => targetObra === 'ALL' || a.obraId === targetObra);
  }, [avances, obraFilter, selectedObraId]);

  const filtered = useMemo(
    () =>
      siteAvances.filter((a) => {
        if (estadoFilter === 'ALL') return true;
        const st = a.subtareas?.length
          ? computeAvanceAutoProgress(a.subtareas).estado
          : (a.estado ?? 'pendiente');
        return st === estadoFilter;
      }),
    [siteAvances, estadoFilter],
  );

  const siteAvgProgress = useMemo(() => {
    if (siteAvances.length === 0) return 0;
    const sum = siteAvances.reduce((acc, a) => {
      const pct = a.subtareas?.length
        ? computeAvanceAutoProgress(a.subtareas).porcentajeReal
        : a.porcentajeReal;
      return acc + pct;
    }, 0);
    return Math.round(sum / siteAvances.length);
  }, [siteAvances]);

  const galleryPhotos = useMemo(() => {
    const items: { id: string; src: string; title: string; author: string; date: Date }[] = [];
    for (const a of siteAvances) {
      const src = toImgSrc(a.fotoBase64);
      if (src) {
        items.push({
          id: `av_${a.id}`,
          src,
          title: a.titulo,
          author: a.reportadoPor.toLowerCase().includes('admin') ? 'Admin' : 'Supervisor',
          date: a.fecha,
        });
      }
      for (const s of a.subtareas ?? []) {
        const subSrc = toImgSrc(s.evidenciaFotoBase64);
        if (subSrc) {
          items.push({
            id: `sub_${a.id}_${s.id}`,
            src: subSrc,
            title: s.titulo,
            author: s.enviadoPor || 'Supervisor',
            date: s.fechaEvidencia ?? a.fecha,
          });
        }
      }
    }
    for (const m of chatMessagesForObra) {
      const src = toImgSrc(m.fotoBase64);
      if (src) {
        items.push({
          id: `msg_${m.id}`,
          src,
          title: m.texto || 'Foto de obra',
          author: m.autorRol === 'ADMIN' ? 'Admin' : 'Supervisor',
          date: m.fecha,
        });
      }
    }
    return items.sort((a, b) => b.date.getTime() - a.date.getTime());
  }, [siteAvances, chatMessagesForObra]);

  const handleChatPhotoUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    const validationErr = await validateImageFile(file);
    if (validationErr) {
      setFeedback(validationErr);
      return;
    }
    try {
      const b64 = await compressImageFileToBase64(file, 880, 0.68);
      setChatFoto(b64);
    } catch {
      setFeedback('No se pudo procesar la fotografía para el chat.');
    }
  };

  const handleSendChat = async (e: FormEvent) => {
    e.preventDefault();
    if (chatSending) return;
    const cleanText = sanitizeText(chatTexto, 1500);
    if (!cleanText && !chatFoto) return;
    setChatSending(true);
    try {
      await addDoc(collection(db, 'mensajes_obra'), {
        companyId: DEFAULT_COMPANY_ID,
        obraId: activeChatObraId,
        autorRol: 'ADMIN',
        autorNombre: sanitizeText(user.displayName || 'Administrador', 120),
        texto: cleanText || 'Fotografía enviada desde Administración',
        ...(chatFoto ? { fotoBase64: chatFoto } : {}),
        fecha: Timestamp.now(),
      });
      setChatTexto('');
      setChatFoto(undefined);
      markObraChatRead(activeChatObraId, Date.now() + 1000);
    } catch {
      setFeedback('No se pudo enviar el mensaje al Supervisor. Verifica permisos de Firestore.');
    } finally {
      setChatSending(false);
    }
  };

  const serializeSubtareas = (list: SubtareaAvance[]) =>
    list.map((s) => ({
      id: s.id,
      titulo: s.titulo,
      fechaLimite: s.fechaLimite.toISOString(),
      estado: s.estado,
      ...(s.evidenciaFotoBase64 ? { evidenciaFotoBase64: s.evidenciaFotoBase64 } : {}),
      ...(s.evidenciaNota ? { evidenciaNota: s.evidenciaNota } : {}),
      ...(s.enviadoPor ? { enviadoPor: s.enviadoPor } : {}),
      ...(s.fechaEvidencia ? { fechaEvidencia: s.fechaEvidencia.toISOString() } : {}),
      ...(s.notaAdmin ? { notaAdmin: s.notaAdmin } : {}),
      ...(s.fechaValidacion ? { fechaValidacion: s.fechaValidacion.toISOString() } : {}),
      ...(s.bitacora && s.bitacora.length > 0
        ? {
            bitacora: s.bitacora.map((b) => ({
              id: b.id,
              fecha: b.fecha.toISOString(),
              autorRol: b.autorRol,
              autorNombre: b.autorNombre,
              tipo: b.tipo,
              nota: b.nota,
              ...(b.fotoBase64 ? { fotoBase64: b.fotoBase64 } : {}),
            })),
          }
        : {}),
    }));

  const handleResolveSubtarea = async (
    avance: AvanceObra,
    subtareaId: string,
    aprobar: boolean,
  ) => {
    const key = `${avance.id}_${subtareaId}`;
    if (busySubKey) return;
    const targetSub = (avance.subtareas ?? []).find((s) => s.id === subtareaId);
    if (aprobar && (!targetSub || !subtareaHasEvidence(targetSub))) {
      setFeedback('Se requiere al menos una evidencia del Supervisor antes de completar.');
      return;
    }

    let notaAdmin: string | undefined;
    if (!aprobar) {
      const promptMsg = window.prompt('Indicación de corrección para el Supervisor (opcional):');
      if (promptMsg === null) return;
      notaAdmin = sanitizeText(promptMsg, 400) || undefined;
    }

    setBusySubKey(key);
    try {
      const now = new Date();
      const entry: BitacoraSubtareaItem = {
        id: `bit_${now.getTime()}`,
        fecha: now,
        autorRol: 'ADMIN',
        autorNombre: user.displayName || 'Administrador',
        tipo: aprobar ? 'VALIDACION' : 'CORRECCION',
        nota:
          notaAdmin ||
          (aprobar
            ? 'Línea completada y aprobada por Administrador'
            : 'Se solicitó corrección al Supervisor'),
      };
      const updatedSubs: SubtareaAvance[] = (avance.subtareas ?? []).map((s) =>
        s.id === subtareaId
          ? {
              ...s,
              estado: aprobar ? 'validada' : 'rechazada',
              notaAdmin: notaAdmin ?? s.notaAdmin,
              fechaValidacion: now,
              bitacora: [...(s.bitacora ?? []), entry],
            }
          : s,
      );
      const auto = computeAvanceAutoProgress(updatedSubs);
      await setDoc(
        doc(db, 'avances_obra', avance.id),
        {
          subtareas: serializeSubtareas(updatedSubs),
          porcentajeReal: auto.porcentajeReal,
          estado: auto.estado,
        },
        { merge: true },
      );
      setFeedback(
        aprobar
          ? `Línea completada · Avance actualizado a ${auto.porcentajeReal}%.`
          : 'Se solicitó corrección al Supervisor.',
      );
    } catch {
      setFeedback('No se pudo actualizar la línea en Firestore.');
    } finally {
      setBusySubKey(null);
    }
  };

  const handleUndoSubtarea = async (avance: AvanceObra, subtareaId: string) => {
    const key = `${avance.id}_${subtareaId}`;
    if (busySubKey) return;
    setBusySubKey(key);
    try {
      const now = new Date();
      const entry: BitacoraSubtareaItem = {
        id: `bit_${now.getTime()}`,
        fecha: now,
        autorRol: 'ADMIN',
        autorNombre: user.displayName || 'Administrador',
        tipo: 'COMENTARIO',
        nota: 'Validación revertida (Deshacer) por Administrador',
      };
      const updatedSubs: SubtareaAvance[] = (avance.subtareas ?? []).map((s) =>
        s.id === subtareaId
          ? {
              ...s,
              estado: subtareaHasEvidence(s) ? 'evidencia_enviada' : 'pendiente',
              bitacora: [...(s.bitacora ?? []), entry],
            }
          : s,
      );
      const auto = computeAvanceAutoProgress(updatedSubs);
      await setDoc(
        doc(db, 'avances_obra', avance.id),
        {
          subtareas: serializeSubtareas(updatedSubs),
          porcentajeReal: auto.porcentajeReal,
          estado: auto.estado,
        },
        { merge: true },
      );
      setFeedback(`Acción deshecha · Avance recalculado a ${auto.porcentajeReal}%.`);
    } catch {
      setFeedback('No se pudo revertir la línea en Firestore.');
    } finally {
      setBusySubKey(null);
    }
  };

  const handleAddAdminCommentSubtarea = async (avance: AvanceObra, subtareaId: string) => {
    const promptMsg = window.prompt('Agregar comentario a la bitácora de esta línea:');
    if (!promptMsg || !promptMsg.trim()) return;
    const clean = sanitizeText(promptMsg, 500);
    if (!clean) return;
    const now = new Date();
    const entry: BitacoraSubtareaItem = {
      id: `bit_${now.getTime()}`,
      fecha: now,
      autorRol: 'ADMIN',
      autorNombre: user.displayName || 'Administrador',
      tipo: 'COMENTARIO',
      nota: clean,
    };
    const updatedSubs: SubtareaAvance[] = (avance.subtareas ?? []).map((s) =>
      s.id === subtareaId
        ? { ...s, notaAdmin: clean, bitacora: [...(s.bitacora ?? []), entry] }
        : s,
    );
    try {
      await setDoc(
        doc(db, 'avances_obra', avance.id),
        { subtareas: serializeSubtareas(updatedSubs) },
        { merge: true },
      );
      setFeedback('Comentario guardado en la bitácora.');
    } catch {
      setFeedback('No se pudo guardar el comentario.');
    }
  };

  const handleAddInlineSubtarea = async (avance: AvanceObra, e: FormEvent) => {
    e.preventDefault();
    if (addingLineId === avance.id) return;
    const draft = newLineDrafts[avance.id];
    const cleanTitle = sanitizeText(draft?.titulo ?? '', 140);
    if (!cleanTitle) {
      setLineErrors((prev) => ({
        ...prev,
        [avance.id]: 'Escribe el nombre de la línea de validación antes de enviar.',
      }));
      return;
    }
    setAddingLineId(avance.id);
    setLineErrors((prev) => ({ ...prev, [avance.id]: null }));
    const deadline = draft?.fechaLimite
      ? new Date(`${draft.fechaLimite}T18:00:00`)
      : new Date(Date.now() + 3 * 86400000);
    const nextSubs: SubtareaAvance[] = [
      ...(avance.subtareas ?? []),
      {
        id: `sub_${Date.now()}`,
        titulo: cleanTitle,
        fechaLimite: deadline,
        estado: 'pendiente',
      },
    ];
    const auto = computeAvanceAutoProgress(nextSubs);
    try {
      await setDoc(
        doc(db, 'avances_obra', avance.id),
        {
          subtareas: serializeSubtareas(nextSubs),
          porcentajeReal: auto.porcentajeReal,
          estado: auto.estado,
        },
        { merge: true },
      );
      setNewLineDrafts((prev) => ({
        ...prev,
        [avance.id]: { titulo: '', fechaLimite: defaultDeadlineStr(3) },
      }));
      setFeedback(`Línea "${cleanTitle}" agregada a ${avance.titulo}.`);
    } catch (err) {
      const msg =
        err instanceof Error && err.message.toLowerCase().includes('permission')
          ? 'Permiso denegado en Firestore. Verifica que las reglas estén actualizadas.'
          : 'No se pudo guardar la línea de validación. Intenta de nuevo.';
      setLineErrors((prev) => ({ ...prev, [avance.id]: msg }));
      setFeedback(msg);
    } finally {
      setAddingLineId(null);
    }
  };

  const handleCreate = async (e: FormEvent) => {
    e.preventDefault();
    const cleanTitle = sanitizeText(titulo, 200);
    if (!cleanTitle) return;

    const nowTs = Date.now();
    const validLines: SubtareaAvance[] = draftLines
      .map((l, idx) => ({
        id: `sub_${nowTs}_${idx}`,
        titulo: sanitizeText(l.titulo, 140),
        fechaLimite: l.fechaLimite
          ? new Date(`${l.fechaLimite}T18:00:00`)
          : new Date(nowTs + (3 + idx * 2) * 86400000),
        estado: 'pendiente' as const,
      }))
      .filter((l) => l.titulo.length > 0);

    if (validLines.length === 0) {
      validLines.push({
        id: `sub_${nowTs}_0`,
        titulo: cleanTitle,
        fechaLimite: new Date(`${draftLines[0]?.fechaLimite || defaultDeadlineStr(3)}T18:00:00`),
        estado: 'pendiente',
      });
    }

    const maxDeadline = validLines.reduce(
      (max, cur) => (cur.fechaLimite > max ? cur.fechaLimite : max),
      validLines[0].fechaLimite,
    );

    try {
      await addDoc(collection(db, 'avances_obra'), {
        companyId: DEFAULT_COMPANY_ID,
        obraId,
        titulo: cleanTitle,
        fasePlaneacion: fase,
        periodo: 'Semanal',
        porcentajeReal: 0,
        porcentajePlaneado: 100,
        descripcion: sanitizeText(descripcion, 1500),
        reportadoPor: sanitizeText(user.displayName || 'Administrador', 120),
        estado: 'pendiente',
        fecha: Timestamp.now(),
        fechaLimite: maxDeadline.toISOString(),
        subtareas: serializeSubtareas(validLines),
      });
      setTitulo('');
      setDescripcion('');
      setDraftLines([{ titulo: '', fechaLimite: defaultDeadlineStr(3) }]);
      setDrawerOpen(false);
      setFeedback('Tarea creada en 0% con sus líneas de validación.');
    } catch {
      setFeedback('Error de permisos al guardar tarea en Firestore.');
    }
  };

  const handleDelete = async (item: AvanceObra) => {
    if (!window.confirm(`¿Eliminar la tarea "${item.titulo}"?`)) return;
    try {
      await deleteDoc(doc(db, 'avances_obra', item.id));
      setFeedback('Tarea eliminada.');
    } catch {
      setFeedback('Error al eliminar tarea.');
    }
  };

  const toggleExpand = (id: string) => {
    setToggledIds((prev) => ({ ...prev, [id]: !prev[id] }));
  };

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && (
        <div className="win11-toast" role="status" aria-live="polite">
          <span className="win11-toast-text">{feedback}</span>
          <button
            type="button"
            className="win11-toast-close"
            aria-label="Cerrar aviso"
            onClick={() => setFeedback(null)}
          >
            <X size={12} aria-hidden="true" />
          </button>
        </div>
      )}

      {/* Compact Toolbar: Status Filters + Automatic Obra % + Chat Button + New Task Button */}
      <div className="card filter-panel">
        <div className="preset-row">
          <div className="action-group">
            <div className="preset-group">
              {(
                [
                  ['ALL', 'Todas'],
                  ['pendiente', 'Pendientes'],
                  ['en_curso', 'En curso'],
                  ['completado', 'Completadas'],
                ] as const
              ).map(([key, label]) => (
                <button
                  key={key}
                  type="button"
                  className={`preset-tab ${estadoFilter === key ? 'active' : ''}`}
                  onClick={() => setEstadoFilter(key)}
                >
                  {label}
                </button>
              ))}
            </div>

            {!selectedObraId && (
              <select
                className="input input-auto"
                value={obraFilter}
                onChange={(e) => setObraFilter(e.target.value)}
                aria-label="Filtrar obra"
              >
                <option value="ALL">Todas las obras</option>
                {obras.map((o) => (
                  <option key={o.id} value={o.id}>
                    {o.nombre}
                  </option>
                ))}
              </select>
            )}

            <span className="badge badge-blue num">Avance obra: {siteAvgProgress}%</span>
          </div>

          <div className="action-group">
            {onChatDrawerOpenChange === undefined && (
              <button
                type="button"
                className="btn btn-outline"
                onClick={() => setChatDrawerOpen(true)}
              >
                <MessageSquare size={15} aria-hidden="true" />
                Chat ({chatMessagesForObra.length})
              </button>
            )}
            <button type="button" className="btn btn-primary" onClick={() => setDrawerOpen(true)}>
              <Plus size={15} aria-hidden="true" /> Nueva Tarea
            </button>
          </div>
        </div>
      </div>

      {/* Collapsed-by-default Validation Tasks List */}
      {filtered.length === 0 ? (
        <div className="card ui-empty-state" style={{ marginBottom: 16 }}>
          <div className="ui-empty-title">Sin tareas registradas en esta vista</div>
          <div className="ui-empty-sub">
            Crea una tarea con líneas de validación y fechas límite. El porcentaje se calculará automáticamente al validar evidencias del Supervisor.
          </div>
          <button type="button" className="btn btn-primary" onClick={() => setDrawerOpen(true)}>
            <Plus size={15} aria-hidden="true" /> Nueva Tarea
          </button>
        </div>
      ) : (
        <div className="avance-accordion-list">
          {filtered.map((a) => {
            const subs = a.subtareas ?? [];
            const auto = subs.length > 0 ? computeAvanceAutoProgress(subs) : null;
            const pct = auto ? auto.porcentajeReal : Math.round(a.porcentajeReal);
            const estado = auto ? auto.estado : (a.estado ?? 'pendiente');
            const inReviewCount = subs.filter((s) => s.estado === 'evidencia_enviada').length;
            const validatedCount = subs.filter((s) => s.estado === 'validada').length;
            const isExpanded = isDesktop
              ? !toggledIds[a.id]
              : Boolean(toggledIds[a.id]);
            const draftLine = newLineDrafts[a.id] ?? {
              titulo: '',
              fechaLimite: defaultDeadlineStr(3),
            };
            const pctBadgeClass =
              estado === 'completado'
                ? 'badge-green'
                : estado === 'en_curso'
                  ? 'badge-blue'
                  : 'badge-slate';

            return (
              <div
                key={a.id}
                className={`avance-collapsible-card ${inReviewCount > 0 ? 'has-review' : ''}`}
              >
                {/* COLLAPSED ROW: ONLY Task Name + Auto % + Expand Button */}
                <button
                  type="button"
                  className="avance-collapsible-head"
                  aria-expanded={isExpanded}
                  onClick={() => toggleExpand(a.id)}
                >
                  <div className="avance-head-left">
                    {inReviewCount > 0 && (
                      <span
                        className="avance-review-dot"
                        title={`${inReviewCount} evidencia(s) por validar`}
                      />
                    )}
                    <span className="avance-head-title">{a.titulo}</span>
                  </div>
                  <div className="avance-head-right">
                    <span className={`badge ${pctBadgeClass} num`}>{pct}%</span>
                    {isExpanded ? (
                      <ChevronUp size={18} className="cell-muted" aria-hidden="true" />
                    ) : (
                      <ChevronDown size={18} className="cell-muted" aria-hidden="true" />
                    )}
                  </div>
                </button>

                {/* EXPANDED DETAILS: Subtasks, Countdowns, Supervisor Evidence & Admin Validation */}
                {isExpanded && (
                  <div className="avance-collapsible-body">
                    <div className="avance-meta-strip">
                      <span className="badge badge-slate">{a.fasePlaneacion}</span>
                      <span className="badge badge-slate">
                        {obraNames.get(a.obraId) ?? a.obraId}
                      </span>
                      <span className="cell-muted num" style={{ fontSize: 12 }}>
                        {subs.length > 0
                          ? `${validatedCount}/${subs.length} líneas validadas`
                          : 'Sin líneas de validación'}
                      </span>
                      <button
                        type="button"
                        className="icon-btn"
                        style={{ marginLeft: 'auto' }}
                        data-tooltip="Eliminar tarea"
                        aria-label="Eliminar tarea"
                        onClick={() => void handleDelete(a)}
                      >
                        <Trash2 size={15} aria-hidden="true" />
                      </button>
                    </div>

                    {a.descripcion && <p className="proposal-text">{a.descripcion}</p>}

                    <div className="sdlc-progress-track">
                      <div
                        className="sdlc-progress-fill"
                        style={{ width: `${Math.min(100, Math.max(0, pct))}%` }}
                      />
                    </div>

                    {subs.length === 0 ? (
                      <div className="cell-muted" style={{ fontSize: 12.5, padding: '6px 0' }}>
                        Agrega líneas de validación abajo para que el Supervisor suba evidencias y el avance se calcule automáticamente.
                      </div>
                    ) : (
                      <div className="subtarea-lines-list">
                        {subs.map((sub) => {
                          const cd = formatSubtareaCountdown(sub.fechaLimite, sub.estado);
                          const evImg = toImgSrc(sub.evidenciaFotoBase64);
                          const subKey = `${a.id}_${sub.id}`;
                          const isBusy = busySubKey === subKey;
                          const hasEv = subtareaHasEvidence(sub);
                          const bitacora = sub.bitacora ?? [];
                          const stBadge =
                            sub.estado === 'validada'
                              ? { cls: 'badge-green', txt: 'Completada' }
                              : sub.estado === 'evidencia_enviada'
                                ? { cls: 'badge-orange', txt: 'Por aprobar' }
                                : sub.estado === 'en_curso'
                                  ? { cls: 'badge-blue', txt: 'En avance' }
                                  : sub.estado === 'rechazada'
                                    ? { cls: 'badge-red', txt: 'Corregir' }
                                    : { cls: 'badge-slate', txt: 'Pendiente' };

                          return (
                            <div
                              key={sub.id}
                              className={`subtarea-line-row ${sub.estado === 'evidencia_enviada' ? 'is-review' : ''}`}
                            >
                              <div className="subtarea-line-main">
                                <div className="subtarea-line-top">
                                  <span
                                    className={`subtarea-line-title ${sub.estado === 'validada' ? 'is-done' : ''}`}
                                  >
                                    {sub.titulo}
                                  </span>
                                  <span className={`badge ${stBadge.cls}`}>{stBadge.txt}</span>
                                </div>
                                <div className="subtarea-line-meta">
                                  <span
                                    className={`num ${cd.overdue ? 'text-danger-strong' : 'cell-muted'}`}
                                  >
                                    <Clock size={12} aria-hidden="true" /> {cd.label} · Límite{' '}
                                    {sub.fechaLimite.toLocaleDateString('es-MX', {
                                      day: '2-digit',
                                      month: 'short',
                                    })}
                                  </span>
                                </div>

                                {bitacora.length > 0 ? (
                                  <div className="subtarea-timeline">
                                    {bitacora.slice(-4).reverse().map((b) => {
                                      const bImg = toImgSrc(b.fotoBase64);
                                      return (
                                        <div key={b.id} className="subtarea-timeline-item">
                                          <div className="subtarea-timeline-body">
                                            <span
                                              className={`subtarea-timeline-author ${b.autorRol === 'ADMIN' ? 'is-admin' : ''}`}
                                            >
                                              {b.autorNombre} ·{' '}
                                              {b.fecha.toLocaleString('es-MX', {
                                                day: '2-digit',
                                                month: 'short',
                                                hour: '2-digit',
                                                minute: '2-digit',
                                              })}
                                            </span>
                                            {b.nota && <span className="subtarea-timeline-note">{b.nota}</span>}
                                          </div>
                                          {bImg && (
                                            <button
                                              type="button"
                                              className="subtarea-thumb-btn"
                                              onClick={() => setPhotoPreview(bImg)}
                                              title="Ver evidencia"
                                            >
                                              <img src={bImg} alt={sub.titulo} />
                                            </button>
                                          )}
                                        </div>
                                      );
                                    })}
                                  </div>
                                ) : (
                                  <>
                                    {sub.evidenciaNota && (
                                      <div className="subtarea-note">
                                        <strong>Supervisor:</strong> {sub.evidenciaNota}
                                      </div>
                                    )}
                                    {sub.notaAdmin && (
                                      <div className="subtarea-note is-admin">
                                        <strong>Admin:</strong> {sub.notaAdmin}
                                      </div>
                                    )}
                                  </>
                                )}
                              </div>

                              <div className="subtarea-line-actions">
                                {bitacora.length === 0 && evImg && (
                                  <button
                                    type="button"
                                    className="subtarea-thumb-btn"
                                    onClick={() => setPhotoPreview(evImg)}
                                    title="Ver evidencia"
                                  >
                                    <img src={evImg} alt={sub.titulo} />
                                  </button>
                                )}
                                {sub.estado === 'validada' ? (
                                  <button
                                    type="button"
                                    className="btn btn-outline"
                                    disabled={isBusy}
                                    onClick={() => void handleUndoSubtarea(a, sub.id)}
                                    title="Revertir validación"
                                  >
                                    <RotateCcw size={14} aria-hidden="true" /> Deshacer
                                  </button>
                                ) : (
                                  <div className="subtarea-btn-pair">
                                    <button
                                      type="button"
                                      className="icon-btn"
                                      disabled={isBusy}
                                      title="Agregar comentario a la bitácora"
                                      aria-label="Comentar en bitácora"
                                      onClick={() => void handleAddAdminCommentSubtarea(a, sub.id)}
                                    >
                                      <MessageSquare size={14} aria-hidden="true" />
                                    </button>
                                    {hasEv && (
                                      <button
                                        type="button"
                                        className="btn btn-outline"
                                        disabled={isBusy}
                                        onClick={() => void handleResolveSubtarea(a, sub.id, false)}
                                      >
                                        Corregir
                                      </button>
                                    )}
                                    <button
                                      type="button"
                                      className="btn btn-primary"
                                      disabled={isBusy || !hasEv}
                                      title={
                                        hasEv
                                          ? 'Marcar línea como completada'
                                          : 'Esperando evidencia del Supervisor'
                                      }
                                      onClick={() => void handleResolveSubtarea(a, sub.id, true)}
                                    >
                                      <Check size={14} aria-hidden="true" />{' '}
                                      {hasEv ? 'Completar' : 'Sin evidencia'}
                                    </button>
                                  </div>
                                )}
                              </div>
                            </div>
                          );
                        })}
                      </div>
                    )}

                    {/* Quick Add Line Form for Admin with explicit Send/Enter button */}
                    <form
                      className="subtarea-add-inline"
                      onSubmit={(e) => void handleAddInlineSubtarea(a, e)}
                    >
                      <input
                        className="input"
                        placeholder="Escribir nueva línea de validación..."
                        value={draftLine.titulo}
                        disabled={addingLineId === a.id}
                        onChange={(e) => {
                          setLineErrors((prev) => ({ ...prev, [a.id]: null }));
                          setNewLineDrafts((prev) => ({
                            ...prev,
                            [a.id]: { ...draftLine, titulo: e.target.value },
                          }));
                        }}
                      />
                      <input
                        type="date"
                        className="input input-auto"
                        aria-label="Fecha límite de la línea"
                        disabled={addingLineId === a.id}
                        value={draftLine.fechaLimite}
                        onChange={(e) =>
                          setNewLineDrafts((prev) => ({
                            ...prev,
                            [a.id]: { ...draftLine, fechaLimite: e.target.value },
                          }))
                        }
                      />
                      <button
                        type="submit"
                        className="btn btn-primary"
                        disabled={!draftLine.titulo.trim() || addingLineId === a.id}
                        title="Guardar nueva línea (Enter)"
                      >
                        <Save size={14} aria-hidden="true" />
                        {addingLineId === a.id ? 'Guardando…' : 'Guardar'}
                      </button>
                    </form>
                    {lineErrors[a.id] && (
                      <div className="field-error-hint" role="alert">
                        {lineErrors[a.id]}
                      </div>
                    )}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}

      {/* Site Photo Carousel (Admin + Supervisor + Subtask Evidences) */}
      {galleryPhotos.length > 0 && (
        <div className="card" style={{ marginTop: 16, padding: 14 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 10 }}>
            <Camera size={16} aria-hidden="true" />
            <strong style={{ fontSize: 13.5 }}>Galería de evidencias</strong>
            <span className="badge badge-slate">{galleryPhotos.length}</span>
          </div>
          <div style={{ display: 'flex', gap: 10, overflowX: 'auto', paddingBottom: 4 }}>
            {galleryPhotos.map((ph) => (
              <button
                key={ph.id}
                type="button"
                onClick={() => setPhotoPreview(ph.src)}
                style={{
                  flex: '0 0 164px',
                  height: 120,
                  borderRadius: 12,
                  overflow: 'hidden',
                  position: 'relative',
                  border: '1px solid var(--border-subtle)',
                  padding: 0,
                  cursor: 'pointer',
                  background: 'var(--bg-muted)',
                }}
              >
                <img
                  src={ph.src}
                  alt={ph.title}
                  style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                />
                <span
                  style={{
                    position: 'absolute',
                    top: 6,
                    left: 6,
                    padding: '2px 7px',
                    borderRadius: 999,
                    fontSize: 10,
                    fontWeight: 700,
                    background: 'rgba(15,23,42,0.82)',
                    color: '#fff',
                  }}
                >
                  {ph.author}
                </span>
              </button>
            ))}
          </div>
        </div>
      )}

      {/* Dedicated Solid Slide-Drawer for Admin <-> Supervisor Chat */}
      {chatDrawerOpen && (
        <div className="slide-overlay" onClick={() => setChatDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Chat con Supervisor"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Chat con Supervisor</h3>
                <p className="cell-muted" style={{ margin: 0, fontSize: 12 }}>
                  {obraNames.get(activeChatObraId) ?? activeChatObraId}
                </p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar chat"
                onClick={() => setChatDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <div className="slide-body chat-drawer-body">
              <div className="chat-drawer-messages">
                {chatMessagesForObra.length === 0 ? (
                  <div className="ui-empty-state">
                    <div className="ui-empty-title">Sin mensajes en esta obra</div>
                    <div className="ui-empty-sub">
                      Envía instrucciones o fotos al Supervisor; se sincronizan al instante.
                    </div>
                  </div>
                ) : (
                  chatMessagesForObra.map((m) => {
                    const isAdminMsg = m.autorRol === 'ADMIN';
                    const imgSrc = toImgSrc(m.fotoBase64);
                    return (
                      <div
                        key={m.id}
                        className={`chat-drawer-bubble ${isAdminMsg ? 'is-mine' : ''}`}
                      >
                        <div className="chat-drawer-meta">
                          {isAdminMsg ? 'Administrador' : 'Supervisor'} ·{' '}
                          {m.fecha.toLocaleString('es-MX', {
                            day: '2-digit',
                            month: 'short',
                            hour: '2-digit',
                            minute: '2-digit',
                          })}
                        </div>
                        {imgSrc && (
                          <button
                            type="button"
                            className="photo-thumb-btn"
                            style={{ marginBottom: 6, maxWidth: 220 }}
                            onClick={() => setPhotoPreview(imgSrc)}
                          >
                            <img
                              src={imgSrc}
                              alt={m.texto || 'Foto compartida en obra'}
                              style={{
                                width: '100%',
                                maxHeight: 130,
                                objectFit: 'cover',
                                borderRadius: 8,
                              }}
                            />
                          </button>
                        )}
                        {m.texto && <div style={{ fontSize: 13, lineHeight: 1.4 }}>{m.texto}</div>}
                      </div>
                    );
                  })
                )}
              </div>

              <form onSubmit={handleSendChat} className="chat-drawer-form">
                <label className="btn btn-outline file-upload-label" style={{ margin: 0 }}>
                  <Camera size={15} aria-hidden="true" />
                  {chatFoto ? 'Lista' : 'Foto'}
                  <input
                    type="file"
                    accept="image/jpeg,image/png"
                    className="sr-only"
                    onChange={(e) => void handleChatPhotoUpload(e)}
                  />
                </label>
                <input
                  className="input"
                  style={{ flex: 1, minWidth: 160 }}
                  placeholder="Mensaje al Supervisor..."
                  value={chatTexto}
                  onChange={(e) => setChatTexto(e.target.value)}
                />
                <button
                  type="submit"
                  className="btn btn-primary"
                  disabled={chatSending || (!chatTexto.trim() && !chatFoto)}
                >
                  <Send size={14} aria-hidden="true" />
                </button>
              </form>
            </div>
          </div>
        </div>
      )}

      {/* New Validation Task Drawer (Always starts at 0%, NO manual sliders) */}
      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Nueva tarea de validación de obra"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Nueva Tarea de Obra</h3>
                <p className="cell-muted" style={{ margin: 0, fontSize: 12 }}>
                  Inicia en 0% y calcula el avance al validar cada línea.
                </p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreate}>
              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="av-ob">Obra</label>
                  <select
                    id="av-ob"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="av-fas">Fase</label>
                  <select
                    id="av-fas"
                    className="input"
                    value={fase}
                    onChange={(e) => setFase(e.target.value)}
                  >
                    {FASES_OBRA.map((f) => (
                      <option key={f} value={f}>
                        {f}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="av-tit">Nombre de la tarea / meta</label>
                <input
                  id="av-tit"
                  className="input"
                  placeholder="Ej. Estructura de losa nivel 2"
                  value={titulo}
                  onChange={(e) => setTitulo(e.target.value)}
                  required
                />
              </div>

              <div className="form-group">
                <label htmlFor="av-desc">Instrucciones para el Supervisor (opcional)</label>
                <textarea
                  id="av-desc"
                  className="input"
                  rows={2}
                  value={descripcion}
                  onChange={(e) => setDescripcion(e.target.value)}
                />
              </div>

              <div className="form-group">
                <div className="preset-row" style={{ marginBottom: 8 }}>
                  <label style={{ margin: 0 }}>Líneas de validación ({draftLines.length})</label>
                  <button
                    type="button"
                    className="btn-link-subtle"
                    onClick={() =>
                      setDraftLines((prev) => [
                        ...prev,
                        { titulo: '', fechaLimite: defaultDeadlineStr(3 + prev.length * 2) },
                      ])
                    }
                  >
                    + Añadir línea
                  </button>
                </div>
                <div className="draft-lines-stack">
                  {draftLines.map((line, idx) => (
                    <div key={idx} className="draft-line-item">
                      <input
                        className="input"
                        placeholder={`Línea ${idx + 1} (ej. Armado de varilla)`}
                        value={line.titulo}
                        onChange={(e) =>
                          setDraftLines((prev) =>
                            prev.map((item, i) =>
                              i === idx ? { ...item, titulo: e.target.value } : item,
                            ),
                          )
                        }
                      />
                      <input
                        type="date"
                        className="input input-auto"
                        aria-label={`Fecha límite línea ${idx + 1}`}
                        value={line.fechaLimite}
                        onChange={(e) =>
                          setDraftLines((prev) =>
                            prev.map((item, i) =>
                              i === idx ? { ...item, fechaLimite: e.target.value } : item,
                            ),
                          )
                        }
                      />
                      {draftLines.length > 1 && (
                        <button
                          type="button"
                          className="icon-btn"
                          aria-label="Quitar línea"
                          onClick={() =>
                            setDraftLines((prev) => prev.filter((_, i) => i !== idx))
                          }
                        >
                          <X size={15} aria-hidden="true" />
                        </button>
                      )}
                    </div>
                  ))}
                </div>
              </div>

              <button type="submit" className="btn btn-primary btn-full">
                Crear tarea (inicia en 0%)
              </button>
            </form>
          </div>
        </div>
      )}

      {photoPreview && (
        <div className="slide-overlay" onClick={() => setPhotoPreview(null)}>
          <div className="photo-modal" onClick={(e) => e.stopPropagation()}>
            <img src={photoPreview} alt="Evidencia fotográfica de obra" className="photo-modal-img" />
            <button
              type="button"
              className="btn btn-outline btn-full"
              onClick={() => setPhotoPreview(null)}
            >
              Cerrar vista
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
