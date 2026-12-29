import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import { createPortal } from 'react-dom';
import {
  collection,
  deleteDoc,
  doc,
  onSnapshot,
  setDoc,
} from 'firebase/firestore';
import {
  ArrowDown,
  ArrowLeft,
  ArrowRight,
  ArrowUp,
  BookOpen,
  Check,
  CheckCircle2,
  ClipboardCopy,
  FileText,
  Flag,
  FolderKanban,
  GitCommitHorizontal,
  Layers,
  Plus,
  RefreshCw,
  Rocket,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import { db, DEFAULT_COMPANY_ID } from '../firebase';
import type {
  BacklogColumn,
  BacklogTask,
  DevSprint,
  PrdDocument,
  SdlcStageKey,
  StageStatus,
  WebUser,
} from '../types';
import { computeItemProgress, computeSprintProgress, DEV_MODULES, INITIAL_SPRINTS } from '../data/sdlcSeed';
import { sanitizeText } from '../utils/security';

interface SprintsStudioProps {
  user: WebUser;
}

interface DetectedFeature {
  id: string;
  label: string;
  done: boolean;
  module: string;
}

interface RecentCommit {
  hash: string;
  date: string;
  message: string;
  scope: string;
}

interface SprintSyncManifest {
  appVersion: string;
  shortVersion: string;
  commit: string;
  branch: string;
  generatedAt: string;
  healthScore: number;
  detectedFeatures: DetectedFeature[];
  recentCommits: RecentCommit[];
  prd?: PrdDocument;
  backlog?: BacklogTask[];
  mvpMetrics?: {
    totalMvp: number;
    doneMvp: number;
    remainingMvp: number;
    mvpPercent: number;
  };
  aiDigest: {
    resumenEjecutivo: string;
    eficiencia: string;
    siguientePaso: string;
    alertas: string[];
  };
  autoSprints: DevSprint[];
}

const LOCAL_BACKLOG_KEY = 'cc_dev_backlog_v3';
const LOCAL_SPRINTS_KEY = 'cc_dev_sprints_v3';
const LOCAL_PRD_CHECKS_KEY = 'cc_dev_prd_checks_v3';

const RESUME_SESSION_PROMPT =
  'Lee PRD.md y BACKLOG.md. Dime en qué quedamos, cuántas tareas faltan para el MVP y propón el siguiente sprint. No programes hasta que yo lo apruebe.';

const FULL_METHODOLOGY_PROMPT = `Quiero que trabajes conmigo como un equipo profesional de software, por etapas. No programes nada hasta que yo apruebe el PRD y el backlog.

Etapa 1. Entrevista: preguntas de a una en lenguaje cotidiano (usuarios, casos incómodos, qué queda fuera).
Etapa 2. PRD: actualiza PRD.md (para quién es, qué hace cada rol, casos incómodos, «Por ahora no» y «Cómo sé que está lista»).
Etapa 3. Backlog: actualiza BACKLOG.md con tareas chicas en Por hacer, En curso y Terminado, marcando la LÍNEA DEL MVP.
Etapa 4. Sprints uno a la vez: toma 2-3 tareas de arriba, anota ideas nuevas al backlog sin interrumpir, entrega pasos de prueba y espera mi aprobación antes de abrir el siguiente sprint.`;

const DEFAULT_BACKLOG_SEED: BacklogTask[] = [
  {
    id: 'cc_01',
    code: 'CC-01',
    title: 'Motor facial 3D (5 vistas + 4 direcciones aleatorias + contingencia 60 s)',
    column: 'done',
    isMvp: true,
    module: 'Biometría Facial',
    testSteps: 'Completar Check-In en dispositivo físico y comprobar rechazo de foto plana.',
    priorityOrder: 1,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_02',
    code: 'CC-02',
    title: 'Mapa interactivo embebido para geocerca con pin y ubicación en pantalla completa',
    column: 'done',
    isMvp: true,
    module: 'Geocerca GPS',
    testSteps: 'Mover pin en mapa, guardar y comprobar cálculo de distancia en Kiosco.',
    priorityOrder: 2,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_03',
    code: 'CC-03',
    title: 'RBAC estricto 1:1 (Trabajador, Supervisor, Admin) + cierre automático de sesión',
    column: 'done',
    isMvp: true,
    module: 'Seguridad / Auth',
    testSteps: 'Intentar entrar con Admin en Supervisor y confirmar bloqueo automático.',
    priorityOrder: 3,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_04',
    code: 'CC-04',
    title: 'Flujo Supervisor → Admin con comparativo Actual → Propuesto y tiempo extra',
    column: 'done',
    isMvp: true,
    module: 'Aprobaciones',
    testSteps: 'Enviar cambio desde Supervisor y aprobar desde Admin verificando aplicación.',
    priorityOrder: 4,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_05',
    code: 'CC-05',
    title: 'Panel semáforo de asistencias + Nóminas + exportación Excel 5 hojas',
    column: 'done',
    isMvp: true,
    module: 'Asistencias',
    testSteps: 'Filtrar asistencias y descargar archivo .xlsx sin métricas biométricas técnicas.',
    priorityOrder: 5,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_06',
    code: 'CC-06',
    title: 'Suite operativa: RH, Activos/combustible, Gastos/tickets y Avances de Obra',
    column: 'done',
    isMvp: true,
    module: 'Operación ERP',
    testSteps: 'Registrar medición de combustible anómala y comprobar alerta en Admin.',
    priorityOrder: 6,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_07',
    code: 'CC-07',
    title: 'Seguridad OWASP multi-empresa, XSS, idempotencia UTC y fuentes locales',
    column: 'done',
    isMvp: true,
    module: 'Seguridad OWASP',
    testSteps: 'Ejecutar pruebas unitarias y confirmar 0 source maps y 0 fuentes externas.',
    priorityOrder: 7,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_08',
    code: 'CC-08',
    title: 'Cumplimiento LFPDPPP, consentimiento biométrico, eliminar cuenta y Licencia B2B',
    column: 'done',
    isMvp: true,
    module: 'Cumplimiento Legal',
    testSteps: 'Abrir escáner sin aceptar aviso, confirmar bloqueo y probar Licencia B2B.',
    priorityOrder: 8,
    sprintTag: 'Completado',
  },
  {
    id: 'cc_09',
    code: 'CC-09',
    title: 'Panel Dev Kanban (3 columnas) + PRD + SDLC en Web y App (Modo Prueba)',
    column: 'in_progress',
    isMvp: true,
    module: 'Panel Dev · Web + App',
    testSteps: 'Activar Opciones de Prueba en App, entrar como Dev y mover tarjetas en vivo.',
    priorityOrder: 9,
    sprintTag: 'Sprint Activo',
  },
  {
    id: 'cc_10',
    code: 'CC-10',
    title: 'QA en dispositivo Android físico (4 perfiles + consentimiento + Kanban)',
    column: 'in_progress',
    isMvp: true,
    module: 'QA Campo',
    testSteps: 'Instalar APK release en Android y recorrer los 4 perfiles antes del siguiente sprint.',
    priorityOrder: 10,
    sprintTag: 'Sprint Activo',
  },
  {
    id: 'cc_11',
    code: 'CC-11',
    title: 'Crear proyecto Firebase y repositorio comercial limpios (sin rastro de UVM)',
    column: 'todo',
    isMvp: true,
    module: 'Infraestructura',
    testSteps: 'Verificar applicationId definitivo, dominio propio y cero referencias legadas.',
    priorityOrder: 11,
    sprintTag: 'Backlog',
  },
  {
    id: 'cc_12',
    code: 'CC-12',
    title: 'Activar Play Integrity, reCAPTCHA v3 (App Check) y desplegar storage.rules',
    column: 'todo',
    isMvp: true,
    module: 'Firebase y Seguridad',
    testSteps: 'Validar tráfico en modo Monitor y activar Enforce en Firestore/Storage.',
    priorityOrder: 12,
    sprintTag: 'Backlog',
  },
  {
    id: 'cc_13',
    code: 'CC-13',
    title: 'Completar ficha de Google Play Console (Data Safety, Privacidad y AAB)',
    column: 'todo',
    isMvp: true,
    module: 'Google Play',
    testSteps: 'Subir AAB firmado a prueba interna y aprobar verificación de Play Console.',
    priorityOrder: 13,
    sprintTag: 'Backlog',
  },
  {
    id: 'cc_14',
    code: 'CC-14',
    title: 'Notificaciones push nativas FCM en segundo plano para aprobaciones',
    column: 'todo',
    isMvp: false,
    module: 'Notificaciones',
    testSteps: 'Enviar solicitud desde Supervisor con app cerrada y recibir push en Admin.',
    priorityOrder: 14,
    sprintTag: 'Backlog',
  },
  {
    id: 'cc_15',
    code: 'CC-15',
    title: 'Onboarding autoguiado para nuevas empresas B2B y gestión de sucursales',
    column: 'todo',
    isMvp: false,
    module: 'Licencias B2B',
    testSteps: 'Dar de alta empresa de prueba y comprobar aislamiento estricto multi-empresa.',
    priorityOrder: 15,
    sprintTag: 'Backlog',
  },
  {
    id: 'cc_16',
    code: 'CC-16',
    title: 'Portal de facturación y emisión automática CFDI 4.0 para licencias',
    column: 'todo',
    isMvp: false,
    module: 'Finanzas B2B',
    testSteps: 'Generar factura de prueba en sandbox con desglose Base + IVA 16%.',
    priorityOrder: 16,
    sprintTag: 'Backlog',
  },
];

const DEFAULT_PRD_FALLBACK: PrdDocument = {
  raw: '',
  sections: [
    {
      title: '1. Para quién es',
      bullets: [
        'Trabajador en obra: Check-In / Check-Out facial 3D con geocerca GPS en segundos.',
        'Supervisor de obra: Seguimiento diario en campo y solicitudes enviadas a aprobación.',
        'Administrador: Aprobaciones, asistencias semáforo, RH, Nóminas, Activos, Gastos y Licencia B2B.',
        'Dev (Web + Modo Prueba): Gestión por PRD, Backlog Kanban, Sprints uno a la vez y fases SDLC.',
      ],
    },
    {
      title: '3. Reglas de los casos incómodos',
      bullets: [
        'Sin internet: cola offline con llaves de idempotencia (2 min) para evitar duplicados.',
        'Reloj alterado: marca de tiempo UTC del servidor (serverTimestamp).',
        'Falla de cámara / foto falsa: reto 3D anti-suplantación + contingencia auditada tras 60 s.',
        'Supervisor sin permiso directo: todo cambio espera aprobación del Admin con Actual → Propuesto.',
      ],
    },
    {
      title: '4. Por ahora no (Fuera del MVP)',
      bullets: [
        'Huella dactilar del dispositivo (local_auth) y simuladores biométricos en producción.',
        'Pasarelas o enlaces de compra dentro de la app Android (Google Play Billing).',
        'Chat libre tipo mensajería instantánea y timbrado CFDI automático ante SAT.',
      ],
    },
  ],
  checklist: [
    { id: 'prd_1', done: true, label: 'Check-In/Out facial 3D dentro de geocerca visible en semáforo.' },
    { id: 'prd_2', done: true, label: 'Cambios del Supervisor pasan por aprobación Admin con Actual → Propuesto.' },
    { id: 'prd_3', done: true, label: 'Consentimiento LFPDPPP obligatorio antes de cámara + Eliminar cuenta.' },
    { id: 'prd_4', done: true, label: 'Tablero Kanban + PRD + SDLC sincronizados entre Web y App Dev.' },
    { id: 'prd_5', done: false, label: 'Proyecto comercial limpio (sin UVM) con App Check y publicación en Play Store.' },
  ],
};

const SDLC_PIPELINE = [
  { key: 'requisitos', step: '01', title: 'Entrevista & PRD', desc: 'Qué hace la app, casos incómodos y qué queda en «Por ahora no».' },
  { key: 'arquitectura', step: '02', title: 'Backlog & Arquitectura', desc: 'Tareas chicas priorizadas con la LÍNEA DEL MVP marcada.' },
  { key: 'diseno', step: '03', title: 'Diseño UI', desc: 'Pantallas limpias, Cosmic Light / Dusk y transiciones smooth.' },
  { key: 'desarrollo', step: '04', title: 'Sprint (1 a la vez)', desc: '2–3 tareas de arriba en En curso; ideas nuevas van al Backlog.' },
  { key: 'pruebas', step: '05', title: 'Pruebas (QA)', desc: 'Pruebas paso a paso en celular físico + flutter test + build Web.' },
  { key: 'despliegue', step: '06', title: 'Despliegue & MVP', desc: 'Liberar al usuario real y reordenar el backlog con feedback.' },
] as const;

const COLUMN_META: Array<{
  key: BacklogColumn;
  title: string;
  subtitle: string;
  tone: 'todo' | 'progress' | 'done';
}> = [
  { key: 'todo', title: 'Por hacer', subtitle: 'Priorizado (lo clave arriba)', tone: 'todo' },
  { key: 'in_progress', title: 'En curso', subtitle: 'Sprint activo (2–3 tareas)', tone: 'progress' },
  { key: 'done', title: 'Terminado', subtitle: 'Probado y aprobado', tone: 'done' },
];

function loadLocalBacklog(): BacklogTask[] {
  try {
    const raw = localStorage.getItem(LOCAL_BACKLOG_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as BacklogTask[];
      if (Array.isArray(parsed) && parsed.length > 0) return parsed;
    }
  } catch {
    // fallback
  }
  return DEFAULT_BACKLOG_SEED;
}

function saveLocalBacklog(tasks: BacklogTask[]) {
  try {
    localStorage.setItem(LOCAL_BACKLOG_KEY, JSON.stringify(tasks));
  } catch {
    // ignore
  }
}

function loadLocalSprints(): DevSprint[] {
  try {
    const raw = localStorage.getItem(LOCAL_SPRINTS_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as DevSprint[];
      if (Array.isArray(parsed) && parsed.length > 0) return parsed;
    }
  } catch {
    // fallback
  }
  return INITIAL_SPRINTS;
}

function loadLocalPrdChecks(): Record<string, boolean> {
  try {
    const raw = localStorage.getItem(LOCAL_PRD_CHECKS_KEY);
    if (raw) return JSON.parse(raw) as Record<string, boolean>;
  } catch {
    // ignore
  }
  return {};
}

function nextStageStatus(current: StageStatus): StageStatus {
  if (current === 'Pendiente') return 'En Progreso';
  if (current === 'En Progreso') return 'Completado';
  return 'Pendiente';
}

export function SprintsStudio({ user }: SprintsStudioProps) {
  const [activeTab, setActiveTab] = useState<'kanban' | 'prd' | 'sdlc'>('kanban');
  const [tasks, setTasks] = useState<BacklogTask[]>(() => loadLocalBacklog());
  const [sprints, setSprints] = useState<DevSprint[]>(() => loadLocalSprints());
  const [selectedSprintId, setSelectedSprintId] = useState<string>(
    () => loadLocalSprints().find((s) => s.estado === 'Activo')?.id ?? INITIAL_SPRINTS[0].id,
  );
  const [syncManifest, setSyncManifest] = useState<SprintSyncManifest | null>(null);
  const [syncLoading, setSyncLoading] = useState(false);
  const [syncMode, setSyncMode] = useState<'firestore' | 'local'>('firestore');
  const [prdChecks, setPrdChecks] = useState<Record<string, boolean>>(() => loadLocalPrdChecks());

  // Focused modals (smooth centered blur)
  const [selectedTaskId, setSelectedTaskId] = useState<string | null>(null);
  const [showAddModal, setShowAddModal] = useState(false);
  const [showTestGuide, setShowTestGuide] = useState(false);
  const [scopeFilter, setScopeFilter] = useState<'all' | 'mvp' | 'post'>('all');

  // New backlog task form
  const [newTitle, setNewTitle] = useState('');
  const [newModule, setNewModule] = useState(DEV_MODULES[0]);
  const [newIsMvp, setNewIsMvp] = useState(false);
  const [newTestSteps, setNewTestSteps] = useState('');
  const [newColumn, setNewColumn] = useState<BacklogColumn>('todo');

  // Toast / clipboard
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const seededBacklogRef = useRef(false);

  const notify = useCallback((msg: string) => {
    setFeedback(msg);
    window.setTimeout(() => {
      setFeedback((curr) => (curr === msg ? null : curr));
    }, 3500);
  }, []);

  const copyText = useCallback(
    async (key: string, text: string, label: string) => {
      try {
        await navigator.clipboard.writeText(text);
        setCopiedKey(key);
        notify(`${label} copiado al portapapeles.`);
        window.setTimeout(() => {
          setCopiedKey((curr) => (curr === key ? null : curr));
        }, 2200);
      } catch {
        notify('No se pudo copiar automáticamente.');
      }
    },
    [notify],
  );

  // Fetch auto-sync manifest generated from PRD.md + BACKLOG.md + Git
  const fetchSprintSync = useCallback(async () => {
    setSyncLoading(true);
    try {
      const resp = await fetch(`/sprint-sync.json?t=${Date.now()}`, { cache: 'no-store' });
      if (!resp.ok) return null;
      const data = (await resp.json()) as SprintSyncManifest;
      if (data) {
        setSyncManifest(data);
        if (Array.isArray(data.autoSprints) && data.autoSprints.length > 0) {
          setSprints((prev) => {
            const autoIds = new Set(data.autoSprints.map((s) => s.id));
            const custom = prev.filter((s) => !autoIds.has(s.id) && !INITIAL_SPRINTS.some((i) => i.id === s.id));
            const merged = [...data.autoSprints, ...custom];
            try {
              localStorage.setItem(LOCAL_SPRINTS_KEY, JSON.stringify(merged));
            } catch {
              // ignore
            }
            return merged;
          });
          const activeAuto = data.autoSprints.find((s) => s.estado === 'Activo');
          if (activeAuto) setSelectedSprintId(activeAuto.id);
        }
        return data;
      }
    } catch {
      // Optional static manifest
    } finally {
      setSyncLoading(false);
    }
    return null;
  }, []);

  useEffect(() => {
    if (user.role !== 'dev') return;
    void fetchSprintSync();
  }, [user.role, fetchSprintSync]);

  // Real-time Firestore sync for `dev_backlog` (shared between Web Dev & Mobile Dev!)
  useEffect(() => {
    if (user.role !== 'dev') return;
    const unsub = onSnapshot(
      collection(db, 'dev_backlog'),
      (snap) => {
        setSyncMode('firestore');
        if (snap.empty) {
          if (!seededBacklogRef.current) {
            seededBacklogRef.current = true;
            const seed = syncManifest?.backlog?.length ? syncManifest.backlog : loadLocalBacklog();
            seed.forEach((t) => {
              void setDoc(doc(db, 'dev_backlog', t.id), {
                ...t,
                companyId: DEFAULT_COMPANY_ID,
                updatedAt: new Date().toISOString(),
              }).catch(() => setSyncMode('local'));
            });
          }
          return;
        }
        const loaded: BacklogTask[] = snap.docs
          .map((d) => {
            const data = d.data();
            const rawCol = String(data.column ?? 'todo');
            const column: BacklogColumn =
              rawCol === 'in_progress' || rawCol === 'done' ? rawCol : 'todo';
            return {
              id: d.id,
              code: String(data.code ?? d.id.toUpperCase()),
              title: String(data.title ?? ''),
              column,
              isMvp: Boolean(data.isMvp ?? true),
              module: String(data.module ?? 'General'),
              testSteps: String(data.testSteps ?? ''),
              priorityOrder: Number(data.priorityOrder ?? 99),
              sprintTag: typeof data.sprintTag === 'string' ? data.sprintTag : undefined,
              companyId: String(data.companyId ?? DEFAULT_COMPANY_ID),
              updatedAt: typeof data.updatedAt === 'string' ? data.updatedAt : undefined,
            };
          })
          .filter((t) => t.title.trim().length > 0)
          .sort((a, b) => a.priorityOrder - b.priorityOrder);

        if (loaded.length > 0) {
          setTasks(loaded);
          saveLocalBacklog(loaded);
        }
      },
      () => {
        setSyncMode('local');
      },
    );
    return () => unsub();
  }, [user.role, syncManifest]);

  // Real-time Firestore sync for `dev_prd/checklist`
  useEffect(() => {
    if (user.role !== 'dev') return;
    const unsub = onSnapshot(
      doc(db, 'dev_prd', 'checklist'),
      (snap) => {
        if (snap.exists()) {
          const data = snap.data();
          if (data && typeof data.checks === 'object' && data.checks !== null) {
            const next = data.checks as Record<string, boolean>;
            setPrdChecks(next);
            try {
              localStorage.setItem(LOCAL_PRD_CHECKS_KEY, JSON.stringify(next));
            } catch {
              // ignore
            }
          }
        }
      },
      () => {
        // local fallback
      },
    );
    return () => unsub();
  }, [user.role]);

  // Persist a single task
  const saveTask = useCallback(
    async (task: BacklogTask) => {
      const updatedTask: BacklogTask = {
        ...task,
        companyId: DEFAULT_COMPANY_ID,
        updatedAt: new Date().toISOString(),
      };
      setTasks((prev) => {
        const exists = prev.some((t) => t.id === updatedTask.id);
        const next = exists
          ? prev.map((t) => (t.id === updatedTask.id ? updatedTask : t))
          : [...prev, updatedTask];
        const sorted = [...next].sort((a, b) => a.priorityOrder - b.priorityOrder);
        saveLocalBacklog(sorted);
        return sorted;
      });
      if (syncMode === 'firestore') {
        try {
          await setDoc(doc(db, 'dev_backlog', updatedTask.id), updatedTask);
        } catch {
          setSyncMode('local');
        }
      }
    },
    [syncMode],
  );

  const removeTask = useCallback(
    async (taskId: string) => {
      setTasks((prev) => {
        const next = prev.filter((t) => t.id !== taskId);
        saveLocalBacklog(next);
        return next;
      });
      setSelectedTaskId((curr) => (curr === taskId ? null : curr));
      if (syncMode === 'firestore') {
        try {
          await deleteDoc(doc(db, 'dev_backlog', taskId));
        } catch {
          setSyncMode('local');
        }
      }
      notify('Tarjeta eliminada del backlog.');
    },
    [notify, syncMode],
  );

  const moveTaskColumn = useCallback(
    async (task: BacklogTask, target: BacklogColumn) => {
      if (task.column === target) return;
      const sprintTag =
        target === 'in_progress'
          ? 'Sprint Activo'
          : target === 'done'
            ? 'Completado'
            : 'Backlog';
      await saveTask({ ...task, column: target, sprintTag });
      const label =
        target === 'todo' ? 'Por hacer' : target === 'in_progress' ? 'En curso' : 'Terminado';
      notify(`${task.code} movida a "${label}".`);
    },
    [notify, saveTask],
  );

  const reorderTask = useCallback(
    async (task: BacklogTask, direction: -1 | 1) => {
      const sameCol = tasks
        .filter((t) => t.column === task.column)
        .sort((a, b) => a.priorityOrder - b.priorityOrder);
      const idx = sameCol.findIndex((t) => t.id === task.id);
      const swapIdx = idx + direction;
      if (idx < 0 || swapIdx < 0 || swapIdx >= sameCol.length) return;
      const other = sameCol[swapIdx];
      await Promise.all([
        saveTask({ ...task, priorityOrder: other.priorityOrder }),
        saveTask({ ...other, priorityOrder: task.priorityOrder }),
      ]);
    },
    [saveTask, tasks],
  );

  const handleAddBacklogTask = async (e: FormEvent) => {
    e.preventDefault();
    const cleanTitle = sanitizeText(newTitle, 180);
    if (!cleanTitle) return;
    const maxNum = tasks.reduce((acc, t) => {
      const m = t.code.match(/(\d+)$/);
      return Math.max(acc, m ? Number(m[1]) : 0);
    }, 10);
    const nextCode = `CC-${String(maxNum + 1).padStart(2, '0')}`;
    const minOrder = tasks.reduce((acc, t) => Math.min(acc, t.priorityOrder), 1);
    const maxOrder = tasks.reduce((acc, t) => Math.max(acc, t.priorityOrder), 1);
    const created: BacklogTask = {
      id: `${nextCode.toLowerCase().replace('-', '_')}_${Date.now().toString(36)}`,
      code: nextCode,
      title: cleanTitle,
      column: newColumn,
      isMvp: newIsMvp,
      module: sanitizeText(newModule, 60) || 'App + Web',
      testSteps:
        sanitizeText(newTestSteps, 280) ||
        'Probar el flujo en App y Web y verificar que no haya errores.',
      priorityOrder: newIsMvp ? Math.max(1, minOrder) : maxOrder + 1,
      sprintTag:
        newColumn === 'in_progress'
          ? 'Sprint Activo'
          : newColumn === 'done'
            ? 'Completado'
            : 'Backlog',
    };
    await saveTask(created);
    setNewTitle('');
    setNewTestSteps('');
    setNewIsMvp(false);
    setNewColumn('todo');
    setShowAddModal(false);
    notify(`Idea ${nextCode} anotada en el Backlog.`);
  };

  const handleSyncFromBacklogFile = async () => {
    const manifest = await fetchSprintSync();
    if (!manifest?.backlog?.length) {
      notify('Sprint-sync actualizado con el estado actual.');
      return;
    }
    const existingIds = new Set(tasks.map((t) => t.id));
    const missing = manifest.backlog.filter((t) => !existingIds.has(t.id));
    for (const item of missing) {
      await saveTask(item);
    }
    notify(
      missing.length > 0
        ? `Sincronizadas ${missing.length} tareas nuevas desde BACKLOG.md.`
        : `Sincronizado con BACKLOG.md (${manifest.shortVersion} @ ${manifest.commit}).`,
    );
  };

  const togglePrdCheck = async (id: string, defaultDone: boolean) => {
    const currentVal = prdChecks[id] ?? defaultDone;
    const next = { ...prdChecks, [id]: !currentVal };
    setPrdChecks(next);
    try {
      localStorage.setItem(LOCAL_PRD_CHECKS_KEY, JSON.stringify(next));
    } catch {
      // ignore
    }
    if (syncMode === 'firestore') {
      try {
        await setDoc(
          doc(db, 'dev_prd', 'checklist'),
          {
            companyId: DEFAULT_COMPANY_ID,
            checks: next,
            updatedAt: new Date().toISOString(),
          },
          { merge: true },
        );
      } catch {
        // local fallback ok
      }
    }
  };

  const cycleSprintStage = async (sprintId: string, itemId: string, stageKey: SdlcStageKey) => {
    const updatedSprints = sprints.map((sp) => {
      if (sp.id !== sprintId) return sp;
      return {
        ...sp,
        actualizadoEn: new Date().toISOString(),
        items: sp.items.map((it) => {
          if (it.id !== itemId) return it;
          return {
            ...it,
            actualizadoEn: new Date().toISOString(),
            etapas: it.etapas.map((st) =>
              st.key === stageKey
                ? { ...st, estado: nextStageStatus(st.estado), actualizadoEn: new Date().toISOString() }
                : st,
            ),
          };
        }),
      };
    });
    setSprints(updatedSprints);
    try {
      localStorage.setItem(LOCAL_SPRINTS_KEY, JSON.stringify(updatedSprints));
    } catch {
      // ignore
    }
    const target = updatedSprints.find((s) => s.id === sprintId);
    if (target && syncMode === 'firestore') {
      try {
        await setDoc(doc(db, 'dev_sprints', target.id), {
          ...target,
          companyId: DEFAULT_COMPANY_ID,
        });
      } catch {
        // ignore
      }
    }
  };

  // Live MVP counters (just like the video!)
  const mvpStats = useMemo(() => {
    const mvpList = tasks.filter((t) => t.isMvp);
    const doneMvp = mvpList.filter((t) => t.column === 'done').length;
    const inProgressMvp = mvpList.filter((t) => t.column === 'in_progress').length;
    const remainingMvp = Math.max(0, mvpList.length - doneMvp);
    const pct = mvpList.length > 0 ? Math.round((doneMvp / mvpList.length) * 100) : 100;
    const postMvpCount = tasks.filter((t) => !t.isMvp).length;
    return {
      totalMvp: mvpList.length,
      doneMvp,
      inProgressMvp,
      remainingMvp,
      pct,
      postMvpCount,
    };
  }, [tasks]);

  const filteredTasks = useMemo(() => {
    if (scopeFilter === 'mvp') return tasks.filter((t) => t.isMvp);
    if (scopeFilter === 'post') return tasks.filter((t) => !t.isMvp);
    return tasks;
  }, [scopeFilter, tasks]);

  const inProgressTasks = useMemo(
    () => tasks.filter((t) => t.column === 'in_progress').sort((a, b) => a.priorityOrder - b.priorityOrder),
    [tasks],
  );

  const selectedTask = useMemo(
    () => tasks.find((t) => t.id === selectedTaskId) ?? null,
    [selectedTaskId, tasks],
  );

  const activePrd = syncManifest?.prd && syncManifest.prd.sections.length > 0
    ? syncManifest.prd
    : DEFAULT_PRD_FALLBACK;

  const selectedSprint = useMemo(
    () => sprints.find((s) => s.id === selectedSprintId) ?? sprints[0] ?? null,
    [selectedSprintId, sprints],
  );

  return (
    <section className="dev-agile-studio">
      {/* ==================== HERO: CONTADOR MVP ESTILO VIDEO ==================== */}
      <div className="card dev-mvp-hero">
        <div className="dev-mvp-hero-top">
          <div className="dev-mvp-title-block">
            <div className="dev-mvp-eyebrow">
              <FolderKanban size={15} aria-hidden="true" />
              <span>METODOLOGÍA ÁGIL · PRD → BACKLOG → SPRINT → MVP</span>
              {syncManifest && (
                <span className="dev-meta-chip">
                  {syncManifest.shortVersion} · {syncManifest.commit}
                </span>
              )}
              <span className={`dev-meta-chip ${syncMode === 'firestore' ? 'chip-ok' : ''}`}>
                {syncMode === 'firestore' ? 'Sync en vivo' : 'Local'}
              </span>
            </div>

            <div className="dev-mvp-counter-row">
              <span
                className={`dev-mvp-pill-counter ${
                  mvpStats.remainingMvp === 0 ? 'mvp-complete' : ''
                }`}
              >
                <Flag size={15} aria-hidden="true" />
                {mvpStats.remainingMvp === 0
                  ? '¡MVP COMPLETO! LISTO PARA PILOTO'
                  : mvpStats.remainingMvp === 1
                    ? 'FALTA 1 PARA EL MVP'
                    : `FALTAN ${mvpStats.remainingMvp} PARA EL MVP`}
              </span>
              <span className="dev-mvp-pct-big">{mvpStats.pct}%</span>
              <span className="muted-sm">
                ({mvpStats.doneMvp} de {mvpStats.totalMvp} tareas MVP terminadas ·{' '}
                {mvpStats.postMvpCount} en Post-MVP)
              </span>
            </div>
          </div>

          <div className="dev-mvp-actions">
            <button
              type="button"
              className="btn btn-primary"
              onClick={() => setShowAddModal(true)}
            >
              <Plus size={15} aria-hidden="true" /> Idea al Backlog
            </button>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => void copyText('resume', RESUME_SESSION_PROMPT, 'Prompt de sesión')}
            >
              {copiedKey === 'resume' ? (
                <Check size={15} aria-hidden="true" />
              ) : (
                <ClipboardCopy size={15} aria-hidden="true" />
              )}
              Prompt sesión
            </button>
            <button
              type="button"
              className="btn btn-outline"
              disabled={syncLoading}
              onClick={() => void handleSyncFromBacklogFile()}
              title="Sincronizar con PRD.md, BACKLOG.md y Git"
            >
              <RefreshCw
                size={15}
                className={syncLoading ? 'spin-icon' : ''}
                aria-hidden="true"
              />
            </button>
          </div>
        </div>

        {/* Progress Bar */}
        <div className="dev-mvp-bar-wrap" aria-label={`Avance del MVP ${mvpStats.pct}%`}>
          <div className="dev-mvp-bar-track">
            <div className="dev-mvp-bar-fill" style={{ width: `${mvpStats.pct}%` }} />
          </div>
          <div className="dev-mvp-bar-legend">
            <span>Por hacer: {tasks.filter((t) => t.column === 'todo').length}</span>
            <span>En curso (Sprint activo): {inProgressTasks.length}</span>
            <span>Terminado: {tasks.filter((t) => t.column === 'done').length}</span>
          </div>
        </div>

        {/* 3 Smooth Sub-views */}
        <div className="dev-studio-tabs" role="tablist" aria-label="Secciones del Panel Dev">
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === 'kanban'}
            className={`dev-studio-tab ${activeTab === 'kanban' ? 'active' : ''}`}
            onClick={() => setActiveTab('kanban')}
          >
            <FolderKanban size={15} aria-hidden="true" />
            Tablero Kanban & Backlog
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === 'prd'}
            className={`dev-studio-tab ${activeTab === 'prd' ? 'active' : ''}`}
            onClick={() => setActiveTab('prd')}
          >
            <FileText size={15} aria-hidden="true" />
            PRD (Requisitos)
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === 'sdlc'}
            className={`dev-studio-tab ${activeTab === 'sdlc' ? 'active' : ''}`}
            onClick={() => setActiveTab('sdlc')}
          >
            <Layers size={15} aria-hidden="true" />
            Sprints y Pasos SDLC
          </button>
        </div>
      </div>

      {feedback && <div className="dev-inline-toast">{feedback}</div>}

      {/* ==================== TAB 1: KANBAN 3 COLUMNAS + SPRINT ACTIVO ==================== */}
      {activeTab === 'kanban' && (
        <div className="dev-kanban-shell">
          {/* Active Sprint Focus Banner ("1 sprint a la vez") */}
          <div className="card dev-sprint-focus-strip">
            <div className="dev-sprint-focus-head">
              <div>
                <div className="dev-focus-badge">
                  <Rocket size={13} aria-hidden="true" /> UN SPRINT A LA VEZ
                </div>
                <h3 style={{ margin: '4px 0 2px', fontSize: 15.5 }}>
                  Foco actual: {inProgressTasks.length}{' '}
                  {inProgressTasks.length === 1 ? 'tarea en curso' : 'tareas en curso'}
                </h3>
                <p className="muted-sm" style={{ margin: 0 }}>
                  {inProgressTasks.length === 0
                    ? 'No hay tareas en curso. Mueve 2 o 3 tareas prioritarias de "Por hacer" para iniciar el siguiente sprint.'
                    : 'Trabaja solo en estas tarjetas y pruébalas antes de abrir el siguiente sprint. Las ideas nuevas van a "Por hacer".'}
                </p>
              </div>
              <div className="dev-focus-controls">
                <div className="preset-group" aria-label="Filtrar alcance">
                  <button
                    type="button"
                    className={`preset-tab ${scopeFilter === 'all' ? 'active' : ''}`}
                    onClick={() => setScopeFilter('all')}
                  >
                    Todas
                  </button>
                  <button
                    type="button"
                    className={`preset-tab ${scopeFilter === 'mvp' ? 'active' : ''}`}
                    onClick={() => setScopeFilter('mvp')}
                  >
                    Solo MVP
                  </button>
                  <button
                    type="button"
                    className={`preset-tab ${scopeFilter === 'post' ? 'active' : ''}`}
                    onClick={() => setScopeFilter('post')}
                  >
                    Post-MVP
                  </button>
                </div>
                {inProgressTasks.length > 0 && (
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => setShowTestGuide((v) => !v)}
                  >
                    <CheckCircle2 size={14} aria-hidden="true" />{' '}
                    {showTestGuide ? 'Ocultar pruebas' : 'Cómo probar este sprint'}
                  </button>
                )}
              </div>
            </div>

            {showTestGuide && inProgressTasks.length > 0 && (
              <div className="dev-test-guide-box">
                {inProgressTasks.map((t) => (
                  <div key={t.id} className="dev-test-guide-item">
                    <strong>
                      {t.code} · {t.title}
                    </strong>
                    <span>Prueba: {t.testSteps}</span>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* 3-Column Kanban Board */}
          <div className="kanban-board-grid">
            {COLUMN_META.map((col) => {
              const colTasks = filteredTasks
                .filter((t) => t.column === col.key)
                .sort((a, b) => {
                  if (col.key === 'todo' && a.isMvp !== b.isMvp) return a.isMvp ? -1 : 1;
                  return a.priorityOrder - b.priorityOrder;
                });

              const mvpInTodo = col.key === 'todo' ? colTasks.filter((t) => t.isMvp) : colTasks;
              const postInTodo = col.key === 'todo' ? colTasks.filter((t) => !t.isMvp) : [];

              const renderCard = (task: BacklogTask) => (
                <article
                  key={task.id}
                  className={`kanban-card ${task.isMvp ? 'is-mvp' : 'is-post'}`}
                  onClick={() => setSelectedTaskId(task.id)}
                  role="button"
                  tabIndex={0}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      setSelectedTaskId(task.id);
                    }
                  }}
                >
                  <div className="kanban-card-top">
                    <span className="kanban-code">{task.code}</span>
                    <span className={`kanban-scope-tag ${task.isMvp ? 'tag-mvp' : 'tag-post'}`}>
                      {task.isMvp ? 'MVP' : 'Después'}
                    </span>
                    <span className="kanban-module-tag">{task.module}</span>
                  </div>

                  <h4 className="kanban-card-title">{task.title}</h4>

                  {task.testSteps && (
                    <p className="kanban-card-hint" title={task.testSteps}>
                      Prueba: {task.testSteps}
                    </p>
                  )}

                  <div
                    className="kanban-card-actions"
                    onClick={(e) => e.stopPropagation()}
                  >
                    {col.key !== 'todo' && (
                      <button
                        type="button"
                        className="kanban-move-btn"
                        title="Mover a Por hacer"
                        onClick={() =>
                          void moveTaskColumn(
                            task,
                            col.key === 'done' ? 'in_progress' : 'todo',
                          )
                        }
                      >
                        <ArrowLeft size={13} aria-hidden="true" />
                        {col.key === 'done' ? 'En curso' : 'Por hacer'}
                      </button>
                    )}

                    {col.key !== 'done' && (
                      <button
                        type="button"
                        className="kanban-move-btn primary"
                        title={
                          col.key === 'todo' ? 'Iniciar en Sprint (En curso)' : 'Marcar Terminado'
                        }
                        onClick={() =>
                          void moveTaskColumn(
                            task,
                            col.key === 'todo' ? 'in_progress' : 'done',
                          )
                        }
                      >
                        {col.key === 'todo' ? 'En curso' : 'Terminar'}
                        <ArrowRight size={13} aria-hidden="true" />
                      </button>
                    )}
                  </div>
                </article>
              );

              return (
                <div key={col.key} className={`kanban-column tone-${col.tone}`}>
                  <div className="kanban-col-header">
                    <div>
                      <div className="kanban-col-title-row">
                        <h3>{col.title}</h3>
                        <span className="kanban-col-count">{colTasks.length}</span>
                      </div>
                      <p className="kanban-col-sub">{col.subtitle}</p>
                    </div>
                    {col.key === 'todo' && (
                      <button
                        type="button"
                        className="icon-btn-mini"
                        title="Anotar idea en Por hacer"
                        onClick={() => {
                          setNewColumn('todo');
                          setShowAddModal(true);
                        }}
                      >
                        <Plus size={15} aria-hidden="true" />
                      </button>
                    )}
                  </div>

                  <div className="kanban-col-list">
                    {colTasks.length === 0 ? (
                      <div className="kanban-empty">Sin tarjetas en esta columna.</div>
                    ) : col.key === 'todo' ? (
                      <>
                        {mvpInTodo.map(renderCard)}
                        {postInTodo.length > 0 && (
                          <div className="kanban-mvp-divider" role="separator">
                            <span>LÍNEA DEL MVP · Liberar piloto al terminar arriba</span>
                          </div>
                        )}
                        {postInTodo.map(renderCard)}
                      </>
                    ) : (
                      colTasks.map(renderCard)
                    )}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* ==================== TAB 2: PRD (REQUISITOS DEL PRODUCTO) ==================== */}
      {activeTab === 'prd' && (
        <div className="dev-prd-grid">
          <div className="card dev-concepts-card">
            <div className="dev-concepts-head">
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <BookOpen size={17} aria-hidden="true" />
                <h3 style={{ margin: 0, fontSize: 15.5 }}>Los 4 conceptos clave (en simple)</h3>
              </div>
              <button
                type="button"
                className="btn btn-outline"
                onClick={() =>
                  void copyText('full', FULL_METHODOLOGY_PROMPT, 'Prompt Trabaja por sprints')
                }
              >
                {copiedKey === 'full' ? (
                  <Check size={14} aria-hidden="true" />
                ) : (
                  <ClipboardCopy size={14} aria-hidden="true" />
                )}
                Copiar prompt completo
              </button>
            </div>
            <div className="dev-concepts-list">
              <div className="dev-concept-pill">
                <strong>1. PRD</strong>
                <span>Qué hace la app, para quién y qué queda en «Por ahora no». Manda sobre todo.</span>
              </div>
              <div className="dev-concept-pill">
                <strong>2. Backlog</strong>
                <span>Todas las tareas chicas ordenadas por importancia. Lo esencial arriba.</span>
              </div>
              <div className="dev-concept-pill">
                <strong>3. Sprint</strong>
                <span>Una vuelta corta con 2–3 tareas que terminan en algo que puedes probar.</span>
              </div>
              <div className="dev-concept-pill">
                <strong>4. MVP</strong>
                <span>La versión más chica que ya sirve a una constructora real. Ahí se libera.</span>
              </div>
            </div>
          </div>

          {/* Checklist: Cómo sé que está lista */}
          <div className="card" style={{ padding: 20 }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10, marginBottom: 12 }}>
              <div>
                <h3 style={{ margin: 0, fontSize: 16 }}>Cómo sé que está lista (Criterios MVP)</h3>
                <p className="muted-sm" style={{ margin: '2px 0 0' }}>
                  Marca cada criterio conforme lo pruebas en tu celular y navegador.
                </p>
              </div>
              <span className="dev-meta-chip chip-ok">
                {activePrd.checklist.filter((c) => prdChecks[c.id] ?? c.done).length}/
                {activePrd.checklist.length} verificados
              </span>
            </div>

            <div className="prd-checklist">
              {activePrd.checklist.map((item) => {
                const checked = prdChecks[item.id] ?? item.done;
                return (
                  <label
                    key={item.id}
                    className={`prd-check-row ${checked ? 'is-checked' : ''}`}
                  >
                    <input
                      type="checkbox"
                      checked={checked}
                      onChange={() => void togglePrdCheck(item.id, item.done)}
                    />
                    <span>{item.label}</span>
                  </label>
                );
              })}
            </div>
          </div>

          {/* PRD.md Structured Sections */}
          <div className="prd-sections-grid">
            {activePrd.sections.map((sec) => {
              const isOutOfScope = sec.title.toLowerCase().includes('por ahora no');
              return (
                <article
                  key={sec.title}
                  className={`card prd-section-card ${isOutOfScope ? 'is-guardrail' : ''}`}
                >
                  <h4>{sec.title}</h4>
                  <ul>
                    {sec.bullets.map((b, i) => (
                      <li key={i}>{b.replace(/\*\*/g, '')}</li>
                    ))}
                  </ul>
                </article>
              );
            })}
          </div>
        </div>
      )}

      {/* ==================== TAB 3: SPRINTS Y PASOS SDLC ==================== */}
      {activeTab === 'sdlc' && (
        <div className="dev-sdlc-wrap">
          {/* 6-Step Software Development Lifecycle */}
          <div className="card" style={{ padding: 20 }}>
            <div style={{ marginBottom: 14 }}>
              <h3 style={{ margin: 0, fontSize: 16 }}>Pasos del desarrollo de software (SDLC Ágil)</h3>
              <p className="muted-sm" style={{ margin: '2px 0 0' }}>
                Cada sprint sigue estos 6 pasos en orden para evitar código improvisado.
              </p>
            </div>
            <div className="sdlc-steps-grid">
              {SDLC_PIPELINE.map((st) => (
                <div key={st.key} className="sdlc-step-card">
                  <span className="sdlc-step-num">{st.step}</span>
                  <strong>{st.title}</strong>
                  <p>{st.desc}</p>
                </div>
              ))}
            </div>
          </div>

          {/* AI Digest + Health */}
          {syncManifest?.aiDigest && (
            <div className="card dev-ai-digest-card">
              <div className="dev-ai-digest-head">
                <Sparkles size={16} aria-hidden="true" />
                <strong>Resumen Ejecutivo IA</strong>
                <span className="dev-meta-chip chip-ok">
                  Salud repo: {syncManifest.healthScore}%
                </span>
              </div>
              <p style={{ margin: '6px 0 8px', fontSize: 13.5 }}>
                {syncManifest.aiDigest.resumenEjecutivo}
              </p>
              <p className="muted-sm" style={{ margin: 0 }}>
                <strong>Siguiente paso recomendado:</strong> {syncManifest.aiDigest.siguientePaso}
              </p>
            </div>
          )}

          {/* Sprint Selector & Per-Item 6 SDLC Stages */}
          <div className="card" style={{ padding: 20 }}>
            <div className="dev-sprint-tabs-row">
              {sprints.map((sp) => {
                const prog = computeSprintProgress(sp);
                return (
                  <button
                    key={sp.id}
                    type="button"
                    className={`dev-sprint-chip ${selectedSprint?.id === sp.id ? 'active' : ''}`}
                    onClick={() => setSelectedSprintId(sp.id)}
                  >
                    <span>{sp.nombre}</span>
                    <small>
                      {sp.estado} · {prog}%
                    </small>
                  </button>
                );
              })}
            </div>

            {selectedSprint && (
              <div style={{ marginTop: 16 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 8, marginBottom: 12 }}>
                  <div>
                    <h4 style={{ margin: 0, fontSize: 15.5 }}>{selectedSprint.nombre}</h4>
                    <p className="muted-sm" style={{ margin: '2px 0 0' }}>
                      {selectedSprint.objetivo}
                    </p>
                  </div>
                  <span className="dev-meta-chip">Meta {selectedSprint.versionMeta}</span>
                </div>

                <div className="sdlc-items-list">
                  {selectedSprint.items.map((item) => {
                    const pct = computeItemProgress(item.etapas);
                    return (
                      <div key={item.id} className="sdlc-story-card">
                        <div className="sdlc-story-head">
                          <div>
                            <span className="kanban-code" style={{ marginRight: 8 }}>
                              {item.codigo}
                            </span>
                            <strong>{item.titulo}</strong>
                          </div>
                          <span className="dev-meta-chip">{pct}%</span>
                        </div>
                        <p className="muted-sm" style={{ margin: '4px 0 10px' }}>
                          {item.requisitosResumen}
                        </p>
                        <div className="sdlc-stage-pills">
                          {item.etapas.map((st) => (
                            <button
                              key={st.key}
                              type="button"
                              className={`sdlc-stage-pill st-${st.estado.toLowerCase().replace(/\s+/g, '-')}`}
                              title="Clic para cambiar estado de fase"
                              onClick={() =>
                                void cycleSprintStage(selectedSprint.id, item.id, st.key)
                              }
                            >
                              <span className="sdlc-dot" />
                              <span>{st.label}</span>
                            </button>
                          ))}
                        </div>
                      </div>
                    );
                  })}
                </div>
              </div>
            )}
          </div>

          {/* Recent Commits (Auto-Sync Radar) */}
          {syncManifest && syncManifest.recentCommits.length > 0 && (
            <div className="card" style={{ padding: 18 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 10 }}>
                <GitCommitHorizontal size={16} aria-hidden="true" />
                <h4 style={{ margin: 0, fontSize: 14.5 }}>Actividad reciente en Git (Auto-Sync)</h4>
              </div>
              <div className="dev-commits-list">
                {syncManifest.recentCommits.slice(0, 6).map((c) => (
                  <div key={c.hash} className="dev-commit-row">
                    <code>{c.hash}</code>
                    <span className="dev-commit-msg">{c.message}</span>
                    <span className="muted-sm">{c.date}</span>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      )}

      {/* ==================== MODAL: DETALLE DE TARJETA KANBAN ==================== */}
      {selectedTask &&
        createPortal(
          <div
            className="test-confirm-backdrop"
            role="dialog"
            aria-modal="true"
            aria-label={`Detalle de ${selectedTask.code}`}
            onClick={() => setSelectedTaskId(null)}
          >
            <div
              className="test-confirm-modal ot-detail-modal"
              style={{ maxWidth: 540 }}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="test-confirm-head">
                <div className="test-confirm-title-wrap">
                  <span className="kanban-code">{selectedTask.code}</span>
                  <div>
                    <h3 style={{ margin: 0 }}>{selectedTask.title}</h3>
                    <div className="cell-muted" style={{ fontSize: 12 }}>
                      {selectedTask.module} ·{' '}
                      {selectedTask.isMvp ? 'Incluida en el MVP' : 'Post-MVP (Después del piloto)'}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  className="icon-btn-mini"
                  onClick={() => setSelectedTaskId(null)}
                  aria-label="Cerrar"
                >
                  <X size={16} />
                </button>
              </div>

              <div className="test-confirm-body">
                <div className="kanban-modal-box">
                  <strong>Cómo probar esta tarea paso a paso</strong>
                  <p style={{ margin: '4px 0 0' }}>{selectedTask.testSteps}</p>
                </div>

                <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                  <span className="muted-sm" style={{ fontWeight: 700 }}>
                    Mover columna Kanban
                  </span>
                  <div className="preset-group">
                    {COLUMN_META.map((c) => (
                      <button
                        key={c.key}
                        type="button"
                        className={`preset-tab ${selectedTask.column === c.key ? 'active' : ''}`}
                        onClick={() => void moveTaskColumn(selectedTask, c.key)}
                      >
                        {c.title}
                      </button>
                    ))}
                  </div>
                </div>

                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => void reorderTask(selectedTask, -1)}
                  >
                    <ArrowUp size={14} /> Subir prioridad
                  </button>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => void reorderTask(selectedTask, 1)}
                  >
                    <ArrowDown size={14} /> Bajar prioridad
                  </button>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() =>
                      void saveTask({ ...selectedTask, isMvp: !selectedTask.isMvp })
                    }
                  >
                    <Flag size={14} />{' '}
                    {selectedTask.isMvp ? 'Mover a Post-MVP' : 'Marcar como MVP'}
                  </button>
                </div>
              </div>

              <div className="test-confirm-actions" style={{ justifyContent: 'space-between' }}>
                <button
                  type="button"
                  className="btn btn-outline"
                  style={{ color: 'var(--color-danger)' }}
                  onClick={() => void removeTask(selectedTask.id)}
                >
                  <Trash2 size={14} /> Eliminar
                </button>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => setSelectedTaskId(null)}
                >
                  Listo
                </button>
              </div>
            </div>
          </div>,
          document.body,
        )}

      {/* ==================== MODAL: ANOTAR IDEA AL BACKLOG ==================== */}
      {showAddModal &&
        createPortal(
          <div
            className="test-confirm-backdrop"
            role="dialog"
            aria-modal="true"
            aria-label="Nueva idea al Backlog"
            onClick={() => setShowAddModal(false)}
          >
            <div
              className="test-confirm-modal ot-detail-modal"
              style={{ maxWidth: 500 }}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="test-confirm-head">
                <div className="test-confirm-title-wrap">
                  <span className="test-confirm-icon">
                    <Plus size={18} />
                  </span>
                  <div>
                    <h3 style={{ margin: 0 }}>Anotar idea al Backlog</h3>
                    <div className="cell-muted" style={{ fontSize: 12 }}>
                      Sin interrumpir el sprint activo — prioriza para la siguiente vuelta.
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  className="icon-btn-mini"
                  onClick={() => setShowAddModal(false)}
                  aria-label="Cerrar"
                >
                  <X size={16} />
                </button>
              </div>

              <form onSubmit={(e) => void handleAddBacklogTask(e)}>
                <div className="test-confirm-body">
                  <label className="field">
                    <span>Tarea concreta (chica y verificable)</span>
                    <input
                      className="input"
                      required
                      maxLength={180}
                      placeholder="Ej. Exportar resumen semanal de nómina en PDF"
                      value={newTitle}
                      onChange={(e) => setNewTitle(e.target.value)}
                    />
                  </label>

                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                    <label className="field">
                      <span>Módulo</span>
                      <select
                        className="input"
                        value={newModule}
                        onChange={(e) => setNewModule(e.target.value)}
                      >
                        {DEV_MODULES.map((m) => (
                          <option key={m} value={m}>
                            {m}
                          </option>
                        ))}
                      </select>
                    </label>
                    <label className="field">
                      <span>Columna inicial</span>
                      <select
                        className="input"
                        value={newColumn}
                        onChange={(e) => setNewColumn(e.target.value as BacklogColumn)}
                      >
                        <option value="todo">Por hacer (Backlog)</option>
                        <option value="in_progress">En curso (Sprint activo)</option>
                      </select>
                    </label>
                  </div>

                  <label className="field">
                    <span>Cómo probarla al terminar</span>
                    <textarea
                      className="input"
                      rows={2}
                      maxLength={280}
                      placeholder="Ej. Abrir Nóminas, elegir obra y verificar descarga del resumen."
                      value={newTestSteps}
                      onChange={(e) => setNewTestSteps(e.target.value)}
                    />
                  </label>

                  <label className="legal-checkbox-row">
                    <input
                      type="checkbox"
                      checked={newIsMvp}
                      onChange={(e) => setNewIsMvp(e.target.checked)}
                    />
                    <span>
                      <strong>Es indispensable para el MVP</strong> (déjalo desmarcado si puede ir
                      después del lanzamiento piloto).
                    </span>
                  </label>
                </div>

                <div className="test-confirm-actions">
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => setShowAddModal(false)}
                  >
                    Cancelar
                  </button>
                  <button type="submit" className="btn btn-primary">
                    <Plus size={14} /> Guardar en Backlog
                  </button>
                </div>
              </form>
            </div>
          </div>,
          document.body,
        )}
    </section>
  );
}
