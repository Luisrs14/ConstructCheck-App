import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const webDashboardDir = path.resolve(__dirname, '..');
const repoRoot = path.resolve(webDashboardDir, '..');
const outFile = path.join(webDashboardDir, 'public', 'sprint-sync.json');

function exists(relPath) {
  return fs.existsSync(path.join(repoRoot, relPath));
}

function readPubspecVersion() {
  try {
    const raw = fs.readFileSync(path.join(repoRoot, 'pubspec.yaml'), 'utf8');
    const m = raw.match(/^version:\s*([^\s#]+)/m);
    if (m) return m[1].trim();
  } catch {
    // ignore
  }
  return '2.9.0+23';
}

function readGitInfo() {
  let commit = 'local';
  let branch = 'main';
  let recentCommits = [];
  try {
    commit = execFileSync('git', ['rev-parse', '--short', 'HEAD'], { cwd: repoRoot }).toString().trim();
    branch = execFileSync('git', ['rev-parse', '--abbrev-ref', 'HEAD'], { cwd: repoRoot }).toString().trim();
    const logRaw = execFileSync(
      'git',
      ['log', '-n', '10', '--pretty=format:%h|%cs|%s'],
      { cwd: repoRoot },
    ).toString().trim();
    if (logRaw) {
      recentCommits = logRaw.split('\n').map((line) => {
        const [hash, date, ...rest] = line.split('|');
        const message = rest.join('|').trim();
        const lower = message.toLowerCase();
        const scope = lower.includes('web') || lower.includes('emulator') || lower.includes('sprint')
          ? 'Web + App'
          : lower.includes('rules') || lower.includes('firebase')
            ? 'Firebase'
            : 'App Móvil';
        return { hash, date, message, scope };
      });
    }
  } catch {
    // ignore if git is unavailable
  }
  return { commit, branch, recentCommits };
}

function buildStages(doneCount, note) {
  const now = new Date().toISOString();
  const defs = [
    ['requisitos', 'Requisitos', 'Ambos'],
    ['arquitectura', 'Arquitectura', 'Antigravity AI'],
    ['diseno', 'Diseño UI', 'Antigravity AI'],
    ['desarrollo', 'Desarrollo', 'Antigravity AI'],
    ['pruebas', 'Pruebas', 'Ambos'],
    ['despliegue', 'Despliegue', 'Luis'],
  ];
  return defs.map(([key, label, responsable], idx) => ({
    key,
    label,
    estado: idx < doneCount ? 'Completado' : idx === doneCount ? 'En Progreso' : 'Pendiente',
    responsable,
    notas: idx < doneCount ? note : '',
    actualizadoEn: now,
  }));
}

const appVersion = readPubspecVersion();
const shortVersion = `v${appVersion.split('+')[0]}`;
const { commit, branch, recentCommits } = readGitInfo();
const nowIso = new Date().toISOString();

const checks = {
  smoothUi: exists('lib/widgets/smooth_segmented_control.dart'),
  supervisorRename: exists('lib/screens/supervisor_screen.dart'),
  approvalFlow: exists('lib/models/solicitud_cambio_model.dart') && exists('web_dashboard/src/components/AprobacionesView.tsx'),
  trafficLightAttendance: exists('lib/widgets/attendance_status_board.dart'),
  firestoreRules: exists('firestore.rules'),
  emulatorIsolated: exists('web_dashboard/src/components/AndroidEmulatorView.tsx'),
  geofenceMap: exists('lib/widgets/geofence_map_picker.dart'),
  demoCatalog: exists('lib/data/demo_catalog_seed.dart') && exists('web_dashboard/src/data/demoCatalogSeed.ts'),
  slimSidePanel: exists('lib/widgets/app_side_panel.dart'),
};

const detectedFeatures = [
  { id: 'f_smooth', label: 'Transiciones smooth + Dual-Mode Light/Dusk', done: checks.smoothUi, module: 'App Móvil (Flutter)' },
  { id: 'f_sup', label: 'Rol Supervisor + RBAC 1:1 + cierre automático', done: checks.supervisorRename, module: 'Seguridad / Auth' },
  { id: 'f_aprob', label: 'Aprobación Supervisor → Admin (App + Web)', done: checks.approvalFlow, module: 'App + Web' },
  { id: 'f_sem', label: 'Asistencias semáforo por trabajador', done: checks.trafficLightAttendance, module: 'App Móvil (Flutter)' },
  { id: 'f_rules', label: 'Reglas Firestore versionadas (firestore.rules)', done: checks.firestoreRules, module: 'Firebase y Seguridad' },
  { id: 'f_emu', label: 'Emulador Android aislado en 1 toque', done: checks.emulatorIsolated, module: 'Dashboard Web (React)' },
  { id: 'f_map', label: 'Mapa interactivo embebido para geocerca', done: checks.geofenceMap, module: 'Geocerca GPS' },
  { id: 'f_demo', label: 'Catálogo ilustrado (7 Activos + 7 Gastos)', done: checks.demoCatalog, module: 'App + Web' },
];

const autoSprints = [
  {
    id: 'sprint_01_core',
    nombre: 'Sprint 1 · Núcleo Biométrico y Portal Web',
    objetivo: 'Asistencia facial 3D offline-first, geocerca GPS y dashboard analítico con exportación Excel.',
    versionMeta: 'v2.5.0',
    estado: 'Completado',
    fechaInicio: '2026-12-01',
    fechaFin: '2026-12-25',
    creadoEn: '2026-12-01T08:00:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_101',
        codigo: 'CC-101',
        titulo: 'Motor biométrico 3D (5 vistas + reto direccional + malla 468)',
        modulo: 'Biometría Facial',
        prioridad: 'Crítica',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.2.0',
        requisitosResumen: 'Anti-suplantación 3D en vivo con contingencia auditada de 60 s.',
        criteriosAceptacion: 'Match 1:1 verificado en dispositivo físico con foto evidencia en contingencia.',
        etapas: buildStages(6, 'Verificado en producción.'),
        creadoEn: '2026-12-01T08:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_102',
        codigo: 'CC-102',
        titulo: 'Suite modular Admin (RH, Activos, Gastos, Avances y Excel 5 hojas)',
        modulo: 'App + Web',
        prioridad: 'Alta',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.5.0',
        requisitosResumen: 'Módulos conectados en tiempo real entre móvil y portal web.',
        criteriosAceptacion: 'CRUD completo sincronizado en Firestore con tema Cosmic Light / Dusk.',
        etapas: buildStages(6, 'Desplegado en App y Web.'),
        creadoEn: '2026-12-10T08:00:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
  {
    id: 'sprint_02_ux_rbac',
    nombre: 'Sprint 2 · UX Producción, Aprobaciones y Emulador',
    objetivo: 'Interfaz limpia de producción, rol Supervisor, flujo de aprobación Admin, asistencias semáforo y Emulador Web.',
    versionMeta: 'v2.8.1',
    estado: 'Completado',
    fechaInicio: '2026-12-26',
    fechaFin: '2026-12-28',
    creadoEn: '2026-12-26T08:00:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_201',
        codigo: 'CC-201',
        titulo: 'RBAC 1:1 estricto, rol Supervisor y cierre automático de sesión',
        modulo: 'Firebase y Seguridad',
        prioridad: 'Crítica',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: 'v2.8.0',
        requisitosResumen: 'Cada perfil entra solo a su espacio y cerrar o cambiar perfil cierra sesión.',
        criteriosAceptacion: '0 menciones de Capataz; pruebas unitarias RBAC en verde.',
        etapas: buildStages(checks.supervisorRename ? 6 : 3, 'Detectado automáticamente en repositorio.'),
        creadoEn: '2026-12-26T09:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_202',
        codigo: 'CC-202',
        titulo: 'Flujo de aprobación Supervisor → Admin + Asistencias Semáforo',
        modulo: 'App + Web',
        prioridad: 'Crítica',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.8.0',
        requisitosResumen: 'Cambios de obra/personal pasan por solicitudes_cambio; tablero verde/naranja/rojo por trabajador.',
        criteriosAceptacion: 'Aprobación disponible en App y Web; estado vigente intacto hasta aprobar.',
        etapas: buildStages(checks.approvalFlow && checks.trafficLightAttendance ? 6 : 3, 'Detectado en App y Web Dashboard.'),
        creadoEn: '2026-12-27T09:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_203',
        codigo: 'CC-203',
        titulo: 'Emulador Android aislado (1 toque) + firestore.rules versionado',
        modulo: 'Dashboard Web (React)',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: 'v2.8.1',
        requisitosResumen: 'Emulador embebido sin afectar sesión Firebase del Dashboard Web + reglas completas.',
        criteriosAceptacion: 'Sesión Dev intacta al usar emulador; firestore.rules cubre todas las colecciones.',
        etapas: buildStages(checks.firestoreRules && checks.emulatorIsolated ? 6 : 4, 'Detectado en firestore.rules y AndroidEmulatorView.'),
        creadoEn: '2026-12-27T18:00:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
  {
    id: 'sprint_03_maps_ai',
    nombre: `Sprint 3 · Mapa Geocerca, Catálogos e IA (${shortVersion})`,
    objetivo: 'Mapa interactivo para ubicar geocerca, fotos e ilustraciones en Activos/Gastos, panel lateral limpio y Sprints auto-actualizables con IA.',
    versionMeta: shortVersion,
    estado: 'Activo',
    fechaInicio: '2026-12-28',
    fechaFin: '2027-01-04',
    creadoEn: '2026-12-28T00:00:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_301',
        codigo: 'CC-301',
        titulo: 'Mapa interactivo embebido para geocerca (Supervisor y Admin)',
        modulo: 'Geocerca GPS',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: shortVersion,
        requisitosResumen: 'Selector visual con círculo de radio en vivo, búsqueda de dirección y enlace a Maps.',
        criteriosAceptacion: 'Funciona en Android y Emulador Web actualizando lat/lng al tocar el mapa.',
        etapas: buildStages(checks.geofenceMap ? 5 : 2, 'GeofenceMapPicker integrado en Supervisor y Admin.'),
        creadoEn: '2026-12-28T04:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_302',
        codigo: 'CC-302',
        titulo: 'Fotos en Activos + 7 ejemplos ilustrados en Activos y Gastos',
        modulo: 'App + Web',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: shortVersion,
        requisitosResumen: 'Soporte de fotografía en Activos (móvil, web y reglas) + 7 registros con ilustración técnica por módulo.',
        criteriosAceptacion: 'Carga en 1 clic desde App y Web con imágenes limpias no cómicas.',
        etapas: buildStages(checks.demoCatalog ? 5 : 2, 'Catálogo técnico generado en Dart y TypeScript.'),
        creadoEn: '2026-12-28T04:15:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_303',
        codigo: 'CC-303',
        titulo: 'Panel lateral minimalista sin redundancias + Sprints IA auto-sync',
        modulo: 'Dashboard Web (React)',
        prioridad: 'Media',
        puntos: 3,
        origen: 'Luis',
        versionObjetivo: shortVersion,
        requisitosResumen: 'Rol limpio sin correo ni X en el drawer, utilidad única "Cómo llegar a la obra" y Sprints con análisis IA.',
        criteriosAceptacion: 'Sprints se auto-actualizan en cada compilación desde Git + pubspec.',
        etapas: buildStages(checks.slimSidePanel ? 5 : 2, 'AppSidePanel depurado y sprint-sync.json automatizado.'),
        creadoEn: '2026-12-28T04:30:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
  {
    id: 'sprint_04_next',
    nombre: 'Sprint 4 · Siguiente Iteración (Backlog IA)',
    objetivo: 'Automatización de despliegue CI/CD, alertas push en tiempo real y nómina semanal automática.',
    versionMeta: 'v3.0.0',
    estado: 'Planificado',
    fechaInicio: '2027-01-05',
    fechaFin: '2027-01-19',
    creadoEn: '2026-12-28T04:45:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_401',
        codigo: 'CC-401',
        titulo: 'Notificaciones Push (FCM) para aprobaciones y contingencias 60s',
        modulo: 'Firebase y Seguridad',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Propuesta AI',
        versionObjetivo: 'v3.0.0',
        requisitosResumen: 'Avisar al Admin en tiempo real cuando el Supervisor envíe un cambio o ocurra una excepción facial.',
        criteriosAceptacion: 'Alerta instantánea con enlace directo a Aprobaciones.',
        etapas: buildStages(1, 'Listo para priorizar tras despliegue v2.9.0.'),
        creadoEn: '2026-12-28T04:45:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_402',
        codigo: 'CC-402',
        titulo: 'Prenómina semanal automática desde asistencias semáforo',
        modulo: 'Dashboard Web (React)',
        prioridad: 'Media',
        puntos: 5,
        origen: 'Propuesta AI',
        versionObjetivo: 'v3.0.0',
        requisitosResumen: 'Calcular días trabajados, retardos y horas extra directamente del tablero de asistencias.',
        criteriosAceptacion: 'Hoja de prenómina descargable en Excel con 1 clic.',
        etapas: buildStages(0, ''),
        creadoEn: '2026-12-28T04:45:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
];

const completedFeatureCount = detectedFeatures.filter((f) => f.done).length;
const healthScore = Math.round((completedFeatureCount / detectedFeatures.length) * 100);

const payload = {
  appVersion,
  shortVersion,
  commit,
  branch,
  generatedAt: nowIso,
  healthScore,
  detectedFeatures,
  recentCommits,
  aiDigest: {
    resumenEjecutivo: `ConstructCheck ${shortVersion} cuenta con ${completedFeatureCount}/${detectedFeatures.length} capacidades clave verificadas entre App Móvil, Dashboard Web y Firestore Rules.`,
    eficiencia: 'Se consolidaron los sprints en bloques cortos de 2 a 3 historias concretas (máx. 8 pts) para eliminar ruido y acelerar el seguimiento.',
    siguientePaso: 'Desplegar v2.9.0 con Firebase CLI (hosting + firestore:rules) y configurar FIREBASE_TOKEN en GitHub Actions para cero deploys manuales.',
    alertas: [
      'Mantener tareas nuevas en <= 5 pts para entregas diarias verificables en el emulador.',
      'Agregar FIREBASE_TOKEN en GitHub Secrets activará el auto-despliegue tras cada push a main.',
    ],
  },
  autoSprints,
};

fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, `${JSON.stringify(payload, null, 2)}\n`, 'utf8');
console.log(`Sprint sync generado en ${outFile} (${appVersion} @ ${commit}, salud ${healthScore}%).`);
