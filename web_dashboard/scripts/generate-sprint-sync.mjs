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

function readFileSafe(relPath) {
  try {
    return fs.readFileSync(path.join(repoRoot, relPath), 'utf8');
  } catch {
    return '';
  }
}

function readPubspecVersion() {
  try {
    const raw = fs.readFileSync(path.join(repoRoot, 'pubspec.yaml'), 'utf8');
    const m = raw.match(/^version:\s*([^\s#]+)/m);
    if (m) return m[1].trim();
  } catch {
    // ignore
  }
  return '3.1.0+42';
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
        const scope = lower.includes('web') || lower.includes('emulator') || lower.includes('sprint') || lower.includes('kanban')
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

function parseBacklogMarkdown(md) {
  const tasks = [];
  if (!md) return tasks;
  let currentColumn = 'todo';
  let order = 1;
  for (const rawLine of md.split('\n')) {
    const line = rawLine.trim();
    if (/^##\s+Por hacer/i.test(line)) {
      currentColumn = 'todo';
      continue;
    }
    if (/^##\s+En curso/i.test(line)) {
      currentColumn = 'in_progress';
      continue;
    }
    if (/^##\s+Terminado/i.test(line)) {
      currentColumn = 'done';
      continue;
    }
    const m = line.match(
      /^- \[(x| )\]\s+\*\*([A-Z]+-\d+)\*\*\s+`\[(MVP|POST-MVP)\]`(?:\s+`\[([^\]>]+)>\s*([^\]]+)\]`)?\s+\*\(([^)]+)\)\*\s+(.+)$/i,
    );
    if (!m) continue;
    const [, checked, code, scopeTag, rawUser, rawTab, moduleName, rest] = m;
    const [titlePart, testPart] = rest.split('| Prueba:').map((s) => s.trim());
    const col = checked.toLowerCase() === 'x' ? 'done' : currentColumn;
    const targetUser = (rawUser || 'General').trim();
    const targetTab = (rawTab || 'General').trim();
    tasks.push({
      id: code.toLowerCase().replace(/[^a-z0-9_-]/g, '_'),
      code: code.toUpperCase(),
      title: titlePart,
      column: col,
      isMvp: scopeTag.toUpperCase() === 'MVP',
      module: moduleName,
      targetUser,
      targetTab,
      comments: testPart || '',
      testSteps: testPart || 'Verificar el comportamiento en App y Web antes de aprobar el sprint.',
      priorityOrder: order++,
      sprintTag: col === 'in_progress' ? 'Sprint Activo' : col === 'done' ? 'Completado' : 'Backlog',
    });
  }
  return tasks;
}

function parsePrdMarkdown(md) {
  if (!md) {
    return {
      raw: '',
      sections: [],
      checklist: [],
    };
  }
  const sections = [];
  const checklist = [];
  let current = null;
  for (const rawLine of md.split('\n')) {
    const line = rawLine.trim();
    const h2 = line.match(/^##\s+(.+)$/);
    if (h2) {
      current = { title: h2[1].trim(), bullets: [] };
      sections.push(current);
      continue;
    }
    const checkMatch = line.match(/^- \[(x| )\]\s+(.+)$/i);
    if (checkMatch) {
      checklist.push({
        id: `prd_chk_${checklist.length + 1}`,
        done: checkMatch[1].toLowerCase() === 'x',
        label: checkMatch[2].trim(),
      });
      continue;
    }
    const bulletMatch = line.match(/^(?:-|\d+\.)\s+(.+)$/);
    if (bulletMatch && current) {
      current.bullets.push(bulletMatch[1].trim());
    }
  }
  return { raw: md, sections, checklist };
}

function buildStages(doneCount, note) {
  const now = new Date().toISOString();
  const defs = [
    ['requisitos', 'Requisitos (PRD)', 'Ambos'],
    ['arquitectura', 'Arquitectura', 'Antigravity AI'],
    ['diseno', 'Diseño UI', 'Antigravity AI'],
    ['desarrollo', 'Desarrollo', 'Antigravity AI'],
    ['pruebas', 'Pruebas (QA)', 'Ambos'],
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

const prdMd = readFileSafe('PRD.md');
const backlogMd = readFileSafe('BACKLOG.md');
const prd = parsePrdMarkdown(prdMd);
const backlog = parseBacklogMarkdown(backlogMd);

const mvpTasks = backlog.filter((t) => t.isMvp);
const doneMvp = mvpTasks.filter((t) => t.column === 'done').length;
const totalMvp = mvpTasks.length;
const remainingMvp = Math.max(0, totalMvp - doneMvp);
const mvpPercent = totalMvp > 0 ? Math.round((doneMvp / totalMvp) * 100) : 0;

const checks = {
  smoothUi: exists('lib/widgets/smooth_segmented_control.dart'),
  supervisorRename: exists('lib/screens/supervisor_screen.dart'),
  approvalFlow: exists('lib/models/solicitud_cambio_model.dart') && exists('web_dashboard/src/components/AprobacionesView.tsx'),
  trafficLightAttendance: exists('lib/widgets/attendance_status_board.dart'),
  firestoreRules: exists('firestore.rules') && exists('storage.rules'),
  emulatorIsolated: exists('web_dashboard/src/components/AndroidEmulatorView.tsx'),
  geofenceMap: exists('lib/widgets/geofence_map_picker.dart'),
  legalCompliance: exists('lib/widgets/legal_consent_gate.dart') && exists('web_dashboard/src/components/LegalComplianceModal.tsx'),
  prdBacklog: exists('PRD.md') && exists('BACKLOG.md'),
  mobileDevPanel: exists('lib/screens/dev_panel_screen.dart'),
};

const detectedFeatures = [
  { id: 'f_smooth', label: 'Transiciones smooth + Dual-Mode Light/Dusk', done: checks.smoothUi, module: 'App Móvil (Flutter)' },
  { id: 'f_sup', label: 'Rol Supervisor + RBAC 1:1 + cierre automático', done: checks.supervisorRename, module: 'Seguridad / Auth' },
  { id: 'f_aprob', label: 'Aprobación Supervisor → Admin (App + Web)', done: checks.approvalFlow, module: 'App + Web' },
  { id: 'f_sem', label: 'Asistencias semáforo + Nóminas + Excel 5 hojas', done: checks.trafficLightAttendance, module: 'App + Web' },
  { id: 'f_rules', label: 'Reglas multi-empresa Firestore + Storage', done: checks.firestoreRules, module: 'Firebase y Seguridad' },
  { id: 'f_legal', label: 'LFPDPPP, Consentimiento Biométrico, Eliminar Cuenta y Licencia B2B', done: checks.legalCompliance, module: 'Cumplimiento Legal' },
  { id: 'f_prd', label: 'PRD.md + BACKLOG.md + Kanban MVP auto-sync', done: checks.prdBacklog, module: 'Panel Dev' },
  { id: 'f_dev_mob', label: 'Panel Dev móvil en Modo Prueba (sin Emulador)', done: checks.mobileDevPanel, module: 'App Móvil (Flutter)' },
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
        codigo: 'CC-01',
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
        codigo: 'CC-06',
        titulo: 'Suite modular Admin (RH, Nóminas, Activos, Gastos, Avances y Excel 5 hojas)',
        modulo: 'App + Web',
        prioridad: 'Alta',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.15.0',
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
    nombre: 'Sprint 2 · Aprobaciones, Seguridad OWASP y Cumplimiento Legal',
    objetivo: 'Flujo Supervisor → Admin, multi-empresa, sanitización XSS, LFPDPPP, eliminación de cuenta y Licencias B2B.',
    versionMeta: 'v3.0.0',
    estado: 'Completado',
    fechaInicio: '2026-12-26',
    fechaFin: '2026-12-29',
    creadoEn: '2026-12-26T08:00:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_201',
        codigo: 'CC-04',
        titulo: 'Flujo de aprobación Supervisor → Admin con comparativo Actual → Propuesto',
        modulo: 'App + Web',
        prioridad: 'Crítica',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.15.2',
        requisitosResumen: 'Cambios de obra/personal y horas extra pasan por autorización del Admin.',
        criteriosAceptacion: 'Modales smooth con blur en App y Web; estado vigente intacto hasta aprobar.',
        etapas: buildStages(6, 'Verificado en App y Web.'),
        creadoEn: '2026-12-27T09:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_202',
        codigo: 'CC-07',
        titulo: 'Seguridad multi-empresa, App Check, XSS, idempotencia UTC y fuentes locales',
        modulo: 'Firebase y Seguridad',
        prioridad: 'Crítica',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v3.0.0',
        requisitosResumen: 'Reglas Firestore/Storage con companyId, 0 source maps públicos y fuentes empaquetadas.',
        criteriosAceptacion: '23/23 pruebas unitarias en verde y build web limpio.',
        etapas: buildStages(checks.firestoreRules ? 6 : 4, 'Verificado en Emulador de Reglas y build.'),
        creadoEn: '2026-12-28T18:00:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_203',
        codigo: 'CC-08',
        titulo: 'Cumplimiento LFPDPPP México, Eliminar Cuenta (Play Store) y Licencia B2B',
        modulo: 'Cumplimiento Legal',
        prioridad: 'Crítica',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: 'v3.0.0',
        requisitosResumen: 'Consentimiento obligatorio de primer uso, /privacidad, /terminos y desglose MXN + IVA 16%.',
        criteriosAceptacion: 'Cámara bloqueada hasta aceptar consentimiento; cero enlaces de compra en Android.',
        etapas: buildStages(checks.legalCompliance ? 6 : 3, 'Activo en App y Web.'),
        creadoEn: '2026-12-28T20:00:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
  {
    id: 'sprint_03_kanban_dev',
    nombre: `Sprint 3 · Panel Dev Kanban + PRD + SDLC (${shortVersion})`,
    objetivo: 'Tablero Kanban de 3 columnas con línea del MVP, PRD vivo, metodología por sprints y acceso Dev en Modo Prueba móvil.',
    versionMeta: shortVersion,
    estado: 'Activo',
    fechaInicio: '2026-12-29',
    fechaFin: '2027-01-05',
    creadoEn: '2026-12-29T06:00:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_301',
        codigo: 'CC-09',
        titulo: 'Tablero Kanban 3 columnas (Por hacer / En curso / Terminado) + PRD + SDLC',
        modulo: 'Panel Dev · Web + App',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: shortVersion,
        requisitosResumen: 'Contador vivo "Faltan X para el MVP", corte visual MVP, prompt de sesión y fases SDLC.',
        criteriosAceptacion: 'Tarjetas movibles y sincronizadas en Firestore entre Web y App móvil Dev.',
        etapas: buildStages(checks.prdBacklog && checks.mobileDevPanel ? 5 : 3, 'PRD.md, BACKLOG.md y Kanban integrados.'),
        creadoEn: '2026-12-29T06:30:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_302',
        codigo: 'CC-10',
        titulo: 'QA en dispositivo Android físico (4 perfiles en Modo Prueba + consentimiento)',
        modulo: 'QA Campo',
        prioridad: 'Alta',
        puntos: 3,
        origen: 'Luis',
        versionObjetivo: shortVersion,
        requisitosResumen: 'Validar instalación release, acceso Dev en Opciones de Prueba y sync Kanban.',
        criteriosAceptacion: 'Luis aprueba el sprint antes de abrir el Sprint 4 de lanzamiento limpio.',
        etapas: buildStages(4, 'Listo para prueba en celular Android.'),
        creadoEn: '2026-12-29T06:40:00.000Z',
        actualizadoEn: nowIso,
      },
    ],
  },
  {
    id: 'sprint_04_release',
    nombre: 'Sprint 4 · Lanzamiento Limpio Play Store (Cierre MVP)',
    objetivo: 'Crear proyecto Firebase y repo comercial limpios (sin UVM), activar App Check y publicar AAB en Play Console.',
    versionMeta: 'v3.2.0',
    estado: 'Planificado',
    fechaInicio: '2027-01-06',
    fechaFin: '2027-01-15',
    creadoEn: '2026-12-29T06:50:00.000Z',
    actualizadoEn: nowIso,
    items: [
      {
        id: 'auto_cc_401',
        codigo: 'CC-11',
        titulo: 'Migración a proyecto Firebase y repositorio comercial limpios (sin UVM)',
        modulo: 'Infraestructura',
        prioridad: 'Crítica',
        puntos: 5,
        origen: 'Luis',
        versionObjetivo: 'v3.2.0',
        requisitosResumen: 'Application ID limpio, dominio propio y Firestore vacío listo para producción.',
        criteriosAceptacion: 'Cero referencias legadas; build firmado con keystore definitivo.',
        etapas: buildStages(1, 'En espera de cierre del Sprint 3.'),
        creadoEn: '2026-12-29T06:50:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_402',
        codigo: 'CC-12',
        titulo: 'Activar Play Integrity, reCAPTCHA v3 (App Check) y desplegar storage.rules',
        modulo: 'Firebase y Seguridad',
        prioridad: 'Crítica',
        puntos: 3,
        origen: 'Luis',
        versionObjetivo: 'v3.2.0',
        requisitosResumen: 'Activar protección real contra abuso en el proyecto Firebase definitivo.',
        criteriosAceptacion: 'App Check verificado en modo Monitor y pasado a Enforce.',
        etapas: buildStages(0, ''),
        creadoEn: '2026-12-29T06:52:00.000Z',
        actualizadoEn: nowIso,
      },
      {
        id: 'auto_cc_403',
        codigo: 'CC-13',
        titulo: 'Publicación en Google Play Console (Data Safety + Privacidad + AAB)',
        modulo: 'Google Play',
        prioridad: 'Crítica',
        puntos: 3,
        origen: 'Luis',
        versionObjetivo: 'v3.2.0',
        requisitosResumen: 'Completar formularios obligatorios y liberar prueba interna para primera constructora piloto.',
        criteriosAceptacion: 'Versión aprobada en pista interna de Google Play.',
        etapas: buildStages(0, ''),
        creadoEn: '2026-12-29T06:55:00.000Z',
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
  prd,
  backlog,
  mvpMetrics: {
    totalMvp,
    doneMvp,
    remainingMvp,
    mvpPercent,
  },
  aiDigest: {
    resumenEjecutivo: `ConstructCheck ${shortVersion} tiene ${doneMvp}/${totalMvp} tareas del MVP terminadas (${mvpPercent}%). Faltan ${remainingMvp} tareas concretas para liberar con tu primera constructora piloto.`,
    eficiencia: 'Trabajar 1 sprint a la vez (2–3 tarjetas en En curso) con PRD.md y BACKLOG.md evita agregar funciones al azar y mantiene claro cuándo parar en el MVP.',
    siguientePaso: remainingMvp > 0
      ? 'Termina y prueba el Sprint 3 en tu Android físico; después abre el Sprint 4 (proyecto limpio + App Check + Play Console) para cerrar el MVP.'
      : '¡Llegaste a la línea del MVP! Pon ConstructCheck en manos de una constructora real y ordena el backlog con su retroalimentación.',
    alertas: [
      'Toda idea nueva se anota primero en Por hacer (Backlog) sin interrumpir el sprint activo.',
      'No abras el Sprint 4 hasta probar y marcar como terminadas las tarjetas de En curso.',
    ],
  },
  autoSprints,
};

fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, `${JSON.stringify(payload, null, 2)}\n`, 'utf8');
console.log(
  `Sprint sync generado en ${outFile} (${appVersion} @ ${commit}, MVP ${doneMvp}/${totalMvp} = ${mvpPercent}%, salud ${healthScore}%).`,
);
