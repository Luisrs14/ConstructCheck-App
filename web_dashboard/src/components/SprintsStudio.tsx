import { useEffect, useMemo, useState, type FormEvent } from 'react';
import {
  collection,
  doc,
  onSnapshot,
  setDoc,
} from 'firebase/firestore';
import {
  Check,
  CheckCircle2,
  ClipboardCopy,
  Database,
  Download,
  FolderKanban,
  Layers,
  Lightbulb,
  Plus,
  Rocket,
  Sparkles,
  Trash2,
} from 'lucide-react';
import { db } from '../firebase';
import type {
  AgentProposal,
  DevSprint,
  SdlcStageKey,
  SprintItem,
  SprintStatus,
  StageOwner,
  StageStatus,
  TicketPriority,
  WebUser,
} from '../types';
import {
  AGENT_PROPOSALS,
  buildStagesFromRequirements,
  computeItemProgress,
  computeSprintProgress,
  DEV_MODULES,
  DEV_SPRINTS_FIRESTORE_RULE,
  INITIAL_SPRINTS,
  SDLC_STAGE_META,
} from '../data/sdlcSeed';

interface SprintsStudioProps {
  user: WebUser;
}

const LOCAL_STORAGE_KEY = 'constructcheck_dev_sprints_v1';
const PRIORITIES: TicketPriority[] = ['Crítica', 'Alta', 'Media', 'Baja'];
const STORY_POINTS = [1, 2, 3, 5, 8, 13];
const STAGE_STATUSES: StageStatus[] = ['Pendiente', 'En Progreso', 'Completado', 'Bloqueado'];
const STAGE_OWNERS: StageOwner[] = ['Luis', 'Antigravity AI', 'Ambos'];
const SPRINT_STATUSES: SprintStatus[] = ['Planificado', 'Activo', 'Completado'];

function loadLocalSprints(): DevSprint[] {
  try {
    const raw = localStorage.getItem(LOCAL_STORAGE_KEY);
    if (!raw) return INITIAL_SPRINTS;
    const parsed = JSON.parse(raw) as DevSprint[];
    if (Array.isArray(parsed) && parsed.length > 0) return parsed;
  } catch {
    // Fallback to initial seed
  }
  return INITIAL_SPRINTS;
}

function saveLocalSprints(sprints: DevSprint[]) {
  try {
    localStorage.setItem(LOCAL_STORAGE_KEY, JSON.stringify(sprints));
  } catch {
    // Ignore storage quota errors
  }
}

export function SprintsStudio({ user }: SprintsStudioProps) {
  const [sprints, setSprints] = useState<DevSprint[]>(() => loadLocalSprints());
  const [syncMode, setSyncMode] = useState<'firestore' | 'local'>('firestore');
  const [selectedSprintId, setSelectedSprintId] = useState<string>(
    () => loadLocalSprints().find((s) => s.estado === 'Activo')?.id ?? INITIAL_SPRINTS[1].id,
  );
  const [subView, setSubView] = useState<'board' | 'proposals'>('board');

  // Expanded story + active stage tab per story
  const [expandedItemId, setExpandedItemId] = useState<string | null>(null);
  const [activeStageByItem, setActiveStageByItem] = useState<Record<string, SdlcStageKey>>({});
  const [stageNoteDrafts, setStageNoteDrafts] = useState<Record<string, string>>({});

  // Quick "Solo Requisitos" form
  const [reqTitle, setReqTitle] = useState('');
  const [reqModule, setReqModule] = useState(DEV_MODULES[0]);
  const [reqPriority, setReqPriority] = useState<TicketPriority>('Alta');
  const [reqPoints, setReqPoints] = useState<number>(5);
  const [reqSummary, setReqSummary] = useState('');
  const [reqAcceptance, setReqAcceptance] = useState('');

  // New Sprint modal/inline creator
  const [showNewSprint, setShowNewSprint] = useState(false);
  const [newSprintName, setNewSprintName] = useState('');
  const [newSprintGoal, setNewSprintGoal] = useState('');
  const [newSprintVersion, setNewSprintVersion] = useState('v2.5.0');

  // Feedback / clipboard indicators
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  // Real-time Firestore sync (graceful fallback to localStorage if rules not yet added)
  useEffect(() => {
    if (user.role !== 'dev') return;

    const unsub = onSnapshot(
      collection(db, 'dev_sprints'),
      (snap) => {
        setSyncMode('firestore');
        if (snap.empty) {
          // Seed initial sprints into Firestore once
          const seedList = loadLocalSprints();
          seedList.forEach((sp) => {
            void setDoc(doc(db, 'dev_sprints', sp.id), sp).catch(() => {
              setSyncMode('local');
            });
          });
          return;
        }
        const loaded = snap.docs
          .map((d) => d.data() as DevSprint)
          .sort((a, b) => a.creadoEn.localeCompare(b.creadoEn));
        setSprints(loaded);
        saveLocalSprints(loaded);
      },
      () => {
        setSyncMode('local');
        setSprints(loadLocalSprints());
      },
    );

    return () => unsub();
  }, [user.role]);

  const activeSprint = useMemo(() => {
    return sprints.find((s) => s.id === selectedSprintId) ?? sprints[sprints.length - 1] ?? null;
  }, [sprints, selectedSprintId]);

  // Persist a single modified sprint
  const persistSprint = async (updated: DevSprint) => {
    const nextList = sprints.some((s) => s.id === updated.id)
      ? sprints.map((s) => (s.id === updated.id ? updated : s))
      : [...sprints, updated];
    setSprints(nextList);
    saveLocalSprints(nextList);

    if (syncMode === 'firestore') {
      try {
        await setDoc(doc(db, 'dev_sprints', updated.id), updated);
      } catch {
        setSyncMode('local');
      }
    }
  };

  // Summary metrics for active sprint
  const sprintStats = useMemo(() => {
    if (!activeSprint) {
      return {
        progress: 0,
        totalItems: 0,
        completedItems: 0,
        totalPoints: 0,
        completedPoints: 0,
        pendingAiStages: 0,
        stageCounts: SDLC_STAGE_META.map((m) => ({ key: m.key, label: m.shortLabel, done: 0, total: 0 })),
      };
    }

    const totalItems = activeSprint.items.length;
    let completedItems = 0;
    let totalPoints = 0;
    let completedPoints = 0;
    let pendingAiStages = 0;

    const stageMap: Record<SdlcStageKey, { done: number; total: number }> = {
      requisitos: { done: 0, total: 0 },
      arquitectura: { done: 0, total: 0 },
      diseno: { done: 0, total: 0 },
      desarrollo: { done: 0, total: 0 },
      pruebas: { done: 0, total: 0 },
      despliegue: { done: 0, total: 0 },
    };

    for (const item of activeSprint.items) {
      totalPoints += item.puntos;
      const pct = computeItemProgress(item.etapas);
      if (pct === 100) {
        completedItems++;
        completedPoints += item.puntos;
      }
      for (const st of item.etapas) {
        stageMap[st.key].total++;
        if (st.estado === 'Completado') stageMap[st.key].done++;
        if (st.responsable !== 'Luis' && st.estado !== 'Completado') {
          pendingAiStages++;
        }
      }
    }

    return {
      progress: computeSprintProgress(activeSprint),
      totalItems,
      completedItems,
      totalPoints,
      completedPoints,
      pendingAiStages,
      stageCounts: SDLC_STAGE_META.map((m) => ({
        key: m.key,
        label: m.shortLabel,
        done: stageMap[m.key].done,
        total: stageMap[m.key].total,
      })),
    };
  }, [activeSprint]);

  const existingTitles = useMemo(() => {
    const set = new Set<string>();
    for (const sp of sprints) {
      for (const item of sp.items) {
        set.add(item.titulo.trim().toLowerCase());
      }
    }
    return set;
  }, [sprints]);

  const notify = (msg: string) => {
    setFeedback(msg);
    window.setTimeout(() => {
      setFeedback((curr) => (curr === msg ? null : curr));
    }, 4000);
  };

  const copyText = async (key: string, text: string, successMsg: string) => {
    try {
      await navigator.clipboard.writeText(text);
      setCopiedKey(key);
      notify(successMsg);
      window.setTimeout(() => {
        setCopiedKey((curr) => (curr === key ? null : curr));
      }, 2200);
    } catch {
      notify('No se pudo copiar automáticamente; verifica permisos del navegador.');
    }
  };

  const nextItemCode = (sprint: DevSprint): string => {
    const sprintNum = Math.max(1, sprints.findIndex((s) => s.id === sprint.id) + 1);
    const seq = sprint.items.length + 1;
    return `CC-${sprintNum}${String(seq).padStart(2, '0')}`;
  };

  const handleCreateRequirement = async (e: FormEvent) => {
    e.preventDefault();
    if (!activeSprint || !reqTitle.trim() || !reqSummary.trim()) return;

    const now = new Date().toISOString();
    const newItem: SprintItem = {
      id: `item_${Date.now()}`,
      codigo: nextItemCode(activeSprint),
      titulo: reqTitle.trim(),
      modulo: reqModule,
      prioridad: reqPriority,
      puntos: reqPoints,
      origen: 'Luis',
      versionObjetivo: activeSprint.versionMeta,
      requisitosResumen: reqSummary.trim(),
      criteriosAceptacion: reqAcceptance.trim() || 'Por detallar junto con Antigravity AI.',
      etapas: buildStagesFromRequirements(
        `${reqSummary.trim()}${reqAcceptance.trim() ? `\n\nCriterios de aceptación:\n${reqAcceptance.trim()}` : ''}`,
      ),
      creadoEn: now,
      actualizadoEn: now,
    };

    await persistSprint({
      ...activeSprint,
      items: [newItem, ...activeSprint.items],
      actualizadoEn: now,
    });

    setReqTitle('');
    setReqSummary('');
    setReqAcceptance('');
    setExpandedItemId(newItem.id);
    setActiveStageByItem((prev) => ({ ...prev, [newItem.id]: 'arquitectura' }));
    notify(`Requisito ${newItem.codigo} agregado al sprint. Usa "Copiar brief para Antigravity" para desarrollarlo.`);
  };

  const handleCreateSprint = async (e: FormEvent) => {
    e.preventDefault();
    if (!newSprintName.trim()) return;
    const now = new Date().toISOString();
    const today = now.slice(0, 10);
    const inTwoWeeks = new Date(Date.now() + 14 * 86400000).toISOString().slice(0, 10);

    const created: DevSprint = {
      id: `sprint_${Date.now()}`,
      nombre: newSprintName.trim(),
      objetivo: newSprintGoal.trim() || 'Iteración de mejoras y robustecimiento técnico.',
      versionMeta: newSprintVersion.trim() || 'v2.5.0',
      estado: 'Planificado',
      fechaInicio: today,
      fechaFin: inTwoWeeks,
      items: [],
      creadoEn: now,
      actualizadoEn: now,
    };

    await persistSprint(created);
    setSelectedSprintId(created.id);
    setNewSprintName('');
    setNewSprintGoal('');
    setShowNewSprint(false);
    notify(`Sprint "${created.nombre}" creado.`);
  };

  const handleSprintStatusChange = async (status: SprintStatus) => {
    if (!activeSprint) return;
    await persistSprint({
      ...activeSprint,
      estado: status,
      actualizadoEn: new Date().toISOString(),
    });
  };

  const handleStageUpdate = async (
    itemId: string,
    stageKey: SdlcStageKey,
    patch: { estado?: StageStatus; responsable?: StageOwner; notas?: string },
  ) => {
    if (!activeSprint) return;
    const now = new Date().toISOString();
    const updatedItems = activeSprint.items.map((item) => {
      if (item.id !== itemId) return item;
      return {
        ...item,
        actualizadoEn: now,
        etapas: item.etapas.map((st) =>
          st.key === stageKey
            ? {
                ...st,
                ...patch,
                actualizadoEn: now,
              }
            : st,
        ),
      };
    });

    await persistSprint({
      ...activeSprint,
      items: updatedItems,
      actualizadoEn: now,
    });
  };

  const handleDeleteItem = async (itemId: string) => {
    if (!activeSprint) return;
    const ok = window.confirm('¿Eliminar esta historia del sprint?');
    if (!ok) return;
    await persistSprint({
      ...activeSprint,
      items: activeSprint.items.filter((i) => i.id !== itemId),
      actualizadoEn: new Date().toISOString(),
    });
    if (expandedItemId === itemId) setExpandedItemId(null);
  };

  const handleAdoptProposal = async (proposal: AgentProposal) => {
    if (!activeSprint) return;
    const now = new Date().toISOString();
    const newItem: SprintItem = {
      id: `item_${Date.now()}`,
      codigo: nextItemCode(activeSprint),
      titulo: proposal.titulo,
      modulo: proposal.modulo,
      prioridad: proposal.prioridad,
      puntos: proposal.puntos,
      origen: 'Propuesta AI',
      versionObjetivo: proposal.versionSugerida,
      requisitosResumen: `${proposal.problema}\n\nSolución: ${proposal.solucionPropuesta}`,
      criteriosAceptacion: proposal.criteriosAceptacion,
      etapas: buildStagesFromRequirements(
        `${proposal.problema}\n\nSolución propuesta:\n${proposal.solucionPropuesta}\n\nCriterios de aceptación:\n${proposal.criteriosAceptacion}`,
        {
          arquitectura: {
            estado: 'En Progreso',
            notas: proposal.impactoArquitectura,
          },
        },
      ),
      creadoEn: now,
      actualizadoEn: now,
    };

    await persistSprint({
      ...activeSprint,
      items: [newItem, ...activeSprint.items],
      actualizadoEn: now,
    });

    setSubView('board');
    setExpandedItemId(newItem.id);
    setActiveStageByItem((prev) => ({ ...prev, [newItem.id]: 'arquitectura' }));
    notify(`Propuesta agregada como ${newItem.codigo} en ${activeSprint.nombre}.`);
  };

  const buildAntigravityBrief = (item: SprintItem): string => {
    const pendingStages = item.etapas
      .filter((s) => s.estado !== 'Completado')
      .map((s) => `- ${s.label} (${s.estado})`)
      .join('\n');

    return [
      `Quiero que desarrolles la historia **${item.codigo}: ${item.titulo}** del **${activeSprint?.nombre ?? 'Sprint activo'}** (versión meta ${item.versionObjetivo}).`,
      '',
      `**Módulo:** ${item.modulo}`,
      `**Prioridad:** ${item.prioridad} (${item.puntos} pts)`,
      '',
      '**Levantamiento de Requisitos:**',
      item.requisitosResumen,
      '',
      '**Criterios de Aceptación:**',
      item.criteriosAceptacion,
      '',
      '**Etapas SDLC que necesito que completes:**',
      pendingStages || '- Revisión final y despliegue',
      '',
      'Por favor diseña la arquitectura, aplica Hallmark Ink en UI, implementa el código, ejecuta pruebas/análisis y actualiza el avance de esta historia en el Sprint.',
    ].join('\n');
  };

  const handleExportSprintMarkdown = () => {
    if (!activeSprint) return;
    const lines: string[] = [
      `# ${activeSprint.nombre} (${activeSprint.versionMeta})`,
      `Estado: ${activeSprint.estado} | Avance global: ${sprintStats.progress}% | Fechas: ${activeSprint.fechaInicio} a ${activeSprint.fechaFin}`,
      `Objetivo: ${activeSprint.objetivo}`,
      '',
    ];

    for (const item of activeSprint.items) {
      lines.push(`## ${item.codigo}: ${item.titulo} (${computeItemProgress(item.etapas)}%)`);
      lines.push(`Módulo: ${item.modulo} | Prioridad: ${item.prioridad} | Puntos: ${item.puntos} | Origen: ${item.origen}`);
      lines.push('');
      for (const st of item.etapas) {
        lines.push(`- **${st.label}** [${st.estado} - ${st.responsable}]: ${st.notas || 'Sin notas'}`);
      }
      lines.push('');
    }

    const blob = new Blob([lines.join('\n')], { type: 'text/markdown;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `${activeSprint.id}_sdlc.md`;
    link.click();
    URL.revokeObjectURL(url);
    notify('Reporte Markdown del sprint descargado.');
  };

  const getPriorityBadge = (p: TicketPriority) => {
    if (p === 'Crítica') return 'badge-red';
    if (p === 'Alta') return 'badge-orange';
    if (p === 'Media') return 'badge-blue';
    return 'badge-slate';
  };

  const getStageBadge = (st: StageStatus) => {
    if (st === 'Completado') return 'badge-green';
    if (st === 'En Progreso') return 'badge-blue';
    if (st === 'Bloqueado') return 'badge-red';
    return 'badge-slate';
  };

  if (user.role !== 'dev') {
    return (
      <div className="alert-error">
        Acceso restringido: el estudio de Sprints y SDLC es exclusivo del perfil Desarrollador.
      </div>
    );
  }

  return (
    <div>
      {/* Firestore rule guidance banner only when running in local fallback */}
      {syncMode === 'local' && (
        <div className="sdlc-sync-banner">
          <div className="sdlc-sync-info">
            <Database size={16} aria-hidden="true" />
            <span>
              Guardando en almacenamiento local del navegador. Para sincronizar tus sprints en vivo entre PC y celular, agrega la regla de <code>dev_sprints</code> en Firebase Console.
            </span>
          </div>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() =>
              void copyText(
                'firestore_rule',
                DEV_SPRINTS_FIRESTORE_RULE,
                'Regla de Firestore para dev_sprints copiada al portapapeles.',
              )
            }
          >
            {copiedKey === 'firestore_rule' ? (
              <>
                <Check size={15} aria-hidden="true" /> Copiada
              </>
            ) : (
              <>
                <ClipboardCopy size={15} aria-hidden="true" /> Copiar regla
              </>
            )}
          </button>
        </div>
      )}

      {feedback && <div className="alert-success">{feedback}</div>}

      {/* Top View Switcher & Sprint Selector */}
      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group" role="tablist" aria-label="Vistas de desarrollo">
            <button
              type="button"
              role="tab"
              aria-selected={subView === 'board'}
              className={`preset-tab ${subView === 'board' ? 'active' : ''}`}
              onClick={() => setSubView('board')}
            >
              Tablero Sprints (SDLC)
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={subView === 'proposals'}
              className={`preset-tab ${subView === 'proposals' ? 'active' : ''}`}
              onClick={() => setSubView('proposals')}
            >
              Propuestas AI ({AGENT_PROPOSALS.length})
            </button>
          </div>

          <div className="action-group">
            <span className={`badge ${syncMode === 'firestore' ? 'badge-green' : 'badge-amber'}`}>
              {syncMode === 'firestore' ? 'Firestore Dev Sync' : 'Modo Local'}
            </span>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setShowNewSprint((v) => !v)}
            >
              <Plus size={15} aria-hidden="true" /> Nuevo Sprint
            </button>
            <button
              type="button"
              className="btn btn-primary"
              onClick={handleExportSprintMarkdown}
              disabled={!activeSprint}
            >
              <Download size={15} aria-hidden="true" /> Exportar MD
            </button>
          </div>
        </div>

        {/* Sprint selector pills */}
        <div className="sprint-selector-row">
          {sprints.map((sp) => (
            <button
              key={sp.id}
              type="button"
              className={`sprint-chip ${activeSprint?.id === sp.id ? 'active' : ''}`}
              onClick={() => {
                setSelectedSprintId(sp.id);
                setSubView('board');
              }}
            >
              <span className="sprint-chip-name">{sp.nombre}</span>
              <span className="sprint-chip-meta num">
                {sp.versionMeta} ({computeSprintProgress(sp)}%)
              </span>
            </button>
          ))}
        </div>

        {/* Inline New Sprint Creator */}
        {showNewSprint && (
          <form className="new-sprint-form" onSubmit={handleCreateSprint}>
            <div className="form-group form-group-compact">
              <label htmlFor="ns-name">Nombre del Sprint</label>
              <input
                id="ns-name"
                type="text"
                className="input"
                placeholder="Ej. Sprint 3: Notificaciones y Pre-Nómina"
                value={newSprintName}
                onChange={(e) => setNewSprintName(e.target.value)}
                required
              />
            </div>
            <div className="form-group form-group-compact">
              <label htmlFor="ns-version">Versión Meta</label>
              <input
                id="ns-version"
                type="text"
                className="input"
                placeholder="v2.5.0"
                value={newSprintVersion}
                onChange={(e) => setNewSprintVersion(e.target.value)}
              />
            </div>
            <div className="form-group form-group-compact">
              <label htmlFor="ns-goal">Objetivo principal</label>
              <input
                id="ns-goal"
                type="text"
                className="input"
                placeholder="Meta de negocio o técnica de esta iteración"
                value={newSprintGoal}
                onChange={(e) => setNewSprintGoal(e.target.value)}
              />
            </div>
            <button type="submit" className="btn btn-primary">
              Crear Sprint
            </button>
          </form>
        )}
      </div>

      {/* Asymmetric Bento Overview for Active Sprint */}
      {activeSprint && (
        <div className="sdlc-bento">
          <div className="kpi-card sdlc-bento-progress">
            <div className="kpi-header">
              <span>Avance SDLC del Sprint</span>
              <FolderKanban size={16} aria-hidden="true" />
            </div>
            <div className="kpi-value kpi-value-success">{sprintStats.progress}%</div>
            <div className="sdlc-progress-track" aria-label={`Avance ${sprintStats.progress}%`}>
              <div
                className="sdlc-progress-fill"
                style={{ width: `${sprintStats.progress}%` }}
              />
            </div>
            <div className="kpi-sub">
              {sprintStats.completedItems} de {sprintStats.totalItems} historias terminadas ({sprintStats.completedPoints}/{sprintStats.totalPoints} pts)
            </div>
          </div>

          <div className="kpi-card sdlc-bento-stages">
            <div className="kpi-header">
              <span>Etapas de Ingeniería Completadas</span>
              <Layers size={16} aria-hidden="true" />
            </div>
            <div className="sdlc-mini-grid">
              {sprintStats.stageCounts.map((sc) => (
                <div key={sc.key} className="sdlc-mini-cell">
                  <span className="sdlc-mini-label">{sc.label}</span>
                  <span className="sdlc-mini-val num">
                    {sc.done}/{sc.total}
                  </span>
                </div>
              ))}
            </div>
          </div>

          <div className="kpi-card sdlc-bento-meta">
            <div className="kpi-header">
              <span>Versión y Estado</span>
              <Rocket size={16} aria-hidden="true" />
            </div>
            <div className="kpi-value">{activeSprint.versionMeta}</div>
            <select
              className="input input-auto"
              aria-label="Cambiar estado del sprint"
              value={activeSprint.estado}
              onChange={(e) => void handleSprintStatusChange(e.target.value as SprintStatus)}
            >
              {SPRINT_STATUSES.map((st) => (
                <option key={st} value={st}>
                  Estado: {st}
                </option>
              ))}
            </select>
            <div className="kpi-sub">
              {sprintStats.pendingAiStages} etapa(s) listas para Antigravity AI
            </div>
          </div>

          <div className="insights-box sdlc-bento-workflow">
            <div className="insights-title">
              <Sparkles size={16} aria-hidden="true" /> Flujo Colaborativo Luis y Antigravity
            </div>
            <ul className="insights-list">
              <li>1. Captura solo los requisitos en el formulario o aprueba una propuesta técnica.</li>
              <li>2. Toca “Brief AI” en la historia y pégalo en tu chat (PC o Android).</li>
              <li>3. Yo diseño la arquitectura, implemento código, corro pruebas y cierro las 6 etapas SDLC.</li>
            </ul>
          </div>
        </div>
      )}

      {/* ==================== TAB 1: SDLC SPRINT BOARD ==================== */}
      {subView === 'board' && activeSprint && (
        <div className="dev-grid">
          {/* Left: Quick "Solo Requisitos" Form */}
          <div className="card">
            <div className="chart-card-head">
              <div>
                <h3>
                  <Plus size={17} aria-hidden="true" /> Nueva Mejora (Solo Requisitos)
                </h3>
                <p>
                  Escribe qué necesitas; las etapas de Arquitectura, UI, Código y QA quedan listas para Antigravity.
                </p>
              </div>
            </div>

            <form onSubmit={handleCreateRequirement}>
              <div className="form-group">
                <label htmlFor="req-title">Título de la historia o mejora</label>
                <input
                  id="req-title"
                  type="text"
                  className="input"
                  placeholder="Ej. Exportar recibo individual de trabajador en PDF"
                  value={reqTitle}
                  onChange={(e) => setReqTitle(e.target.value)}
                  required
                />
              </div>

              <div className="form-group">
                <label htmlFor="req-module">Módulo principal</label>
                <select
                  id="req-module"
                  className="input"
                  value={reqModule}
                  onChange={(e) => setReqModule(e.target.value)}
                >
                  {DEV_MODULES.map((m) => (
                    <option key={m} value={m}>
                      {m}
                    </option>
                  ))}
                </select>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="req-prio">Prioridad</label>
                  <select
                    id="req-prio"
                    className="input"
                    value={reqPriority}
                    onChange={(e) => setReqPriority(e.target.value as TicketPriority)}
                  >
                    {PRIORITIES.map((p) => (
                      <option key={p} value={p}>
                        {p}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group">
                  <label htmlFor="req-pts">Puntos (Esfuerzo)</label>
                  <select
                    id="req-pts"
                    className="input"
                    value={reqPoints}
                    onChange={(e) => setReqPoints(Number(e.target.value))}
                  >
                    {STORY_POINTS.map((pt) => (
                      <option key={pt} value={pt}>
                        {pt} pts
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="req-summary">Levantamiento de requisitos</label>
                <textarea
                  id="req-summary"
                  className="input"
                  rows={4}
                  placeholder="Describe con tus palabras qué problema resuelve y cómo debería funcionar…"
                  value={reqSummary}
                  onChange={(e) => setReqSummary(e.target.value)}
                  required
                />
              </div>

              <div className="form-group">
                <label htmlFor="req-ac">Criterios de aceptación (opcional)</label>
                <textarea
                  id="req-ac"
                  className="input"
                  rows={2}
                  placeholder="Ej. Debe funcionar sin internet y validar permisos de Admin…"
                  value={reqAcceptance}
                  onChange={(e) => setReqAcceptance(e.target.value)}
                />
              </div>

              <button type="submit" className="btn btn-primary btn-full">
                Agregar historia
              </button>
            </form>
          </div>

          {/* Right: Stories with Interactive 6-Stage SDLC Pipeline */}
          <div className="ticket-list">
            <div className="card">
              <div className="dev-toolbar-inner">
                <div>
                  <h3 className="dev-toolbar-title">{activeSprint.nombre}</h3>
                  <p className="dev-toolbar-sub">{activeSprint.objetivo}</p>
                </div>
                <span className="badge badge-slate">
                  {activeSprint.fechaInicio} a {activeSprint.fechaFin}
                </span>
              </div>
            </div>

            {activeSprint.items.length === 0 ? (
              <div className="card ticket-empty">
                <p className="cell-strong">Este sprint todavía no tiene historias cargadas.</p>
                <p className="cell-muted">
                  Escribe tus requisitos a la izquierda o adopta una propuesta en “Propuestas AI”.
                </p>
              </div>
            ) : (
              activeSprint.items.map((item) => {
                const progress = computeItemProgress(item.etapas);
                const isExpanded = expandedItemId === item.id;
                const activeStageKey = activeStageByItem[item.id] ?? 'requisitos';
                const currentStage =
                  item.etapas.find((s) => s.key === activeStageKey) ?? item.etapas[0];
                const draftKey = `${item.id}_${currentStage.key}`;
                const draftValue = stageNoteDrafts[draftKey] ?? currentStage.notas;

                return (
                  <div key={item.id} className="ticket-card">
                    <div className="ticket-head">
                      <div>
                        <div className="ticket-meta">
                          <span className="badge badge-slate num">{item.codigo}</span>
                          <span className={`badge ${getPriorityBadge(item.prioridad)}`}>
                            {item.prioridad}
                          </span>
                          <span className="badge badge-blue">{item.modulo}</span>
                          <span className="badge badge-slate num">{item.puntos} pts</span>
                          <span
                            className={`badge ${
                              item.origen === 'Propuesta AI' ? 'badge-green' : 'badge-slate'
                            }`}
                          >
                            {item.origen}
                          </span>
                        </div>
                        <div className="ticket-title">{item.titulo}</div>
                      </div>

                      <div className="action-group">
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() =>
                            void copyText(
                              item.id,
                              buildAntigravityBrief(item),
                              `Brief de ${item.codigo} copiado. Pégalo en el chat para que Antigravity lo desarrolle.`,
                            )
                          }
                        >
                          {copiedKey === item.id ? (
                            <>
                              <Check size={14} aria-hidden="true" /> Copiado
                            </>
                          ) : (
                            <>
                              <ClipboardCopy size={14} aria-hidden="true" /> Brief AI
                            </>
                          )}
                        </button>
                        <button
                          type="button"
                          className="btn btn-outline"
                          aria-label={`Eliminar historia ${item.codigo}`}
                          onClick={() => void handleDeleteItem(item.id)}
                        >
                          <Trash2 size={14} aria-hidden="true" />
                        </button>
                      </div>
                    </div>

                    <p className="ticket-desc">{item.requisitosResumen}</p>

                    {/* 6-Stage SDLC Interactive Pipeline Bar */}
                    <div className="sdlc-pipeline-head">
                      <span className="cell-muted">Etapas SDLC (toca una etapa para editar)</span>
                      <span className="cell-strong num">{progress}%</span>
                    </div>

                    <div className="sdlc-stage-strip">
                      {item.etapas.map((st, idx) => {
                        const isSelected = isExpanded && activeStageKey === st.key;
                        const statusClass =
                          st.estado === 'Completado'
                            ? 'stage-done'
                            : st.estado === 'En Progreso'
                              ? 'stage-active'
                              : st.estado === 'Bloqueado'
                                ? 'stage-blocked'
                                : 'stage-pending';
                        return (
                          <button
                            key={st.key}
                            type="button"
                            className={`sdlc-stage-pill ${statusClass} ${isSelected ? 'selected' : ''}`}
                            onClick={() => {
                              if (isSelected) {
                                setExpandedItemId(null);
                              } else {
                                setExpandedItemId(item.id);
                                setActiveStageByItem((prev) => ({
                                  ...prev,
                                  [item.id]: st.key,
                                }));
                              }
                            }}
                          >
                            <span className="sdlc-stage-idx num">{idx + 1}</span>
                            <span className="sdlc-stage-name">
                              {SDLC_STAGE_META[idx]?.shortLabel.replace(/^\d+\.\s*/, '') ?? st.label}
                            </span>
                          </button>
                        );
                      })}
                    </div>

                    {/* Expanded Stage Detail Editor */}
                    {isExpanded && currentStage && (
                      <div className="sdlc-stage-editor">
                        <div className="sdlc-stage-editor-head">
                          <div>
                            <div className="cell-strong">{currentStage.label}</div>
                            <span className={`badge ${getStageBadge(currentStage.estado)}`}>
                              {currentStage.estado}
                            </span>
                          </div>

                          <div className="action-group">
                            <select
                              className="input input-auto"
                              aria-label="Estado de la etapa"
                              value={currentStage.estado}
                              onChange={(e) =>
                                void handleStageUpdate(item.id, currentStage.key, {
                                  estado: e.target.value as StageStatus,
                                })
                              }
                            >
                              {STAGE_STATUSES.map((st) => (
                                <option key={st} value={st}>
                                  {st}
                                </option>
                              ))}
                            </select>

                            <select
                              className="input input-auto"
                              aria-label="Responsable de la etapa"
                              value={currentStage.responsable}
                              onChange={(e) =>
                                void handleStageUpdate(item.id, currentStage.key, {
                                  responsable: e.target.value as StageOwner,
                                })
                              }
                            >
                              {STAGE_OWNERS.map((ow) => (
                                <option key={ow} value={ow}>
                                  Responsable: {ow}
                                </option>
                              ))}
                            </select>
                          </div>
                        </div>

                        <div className="form-group form-group-compact">
                          <label htmlFor={`note-${draftKey}`}>
                            Entregables y notas técnicas de esta etapa
                          </label>
                          <textarea
                            id={`note-${draftKey}`}
                            className="input"
                            rows={3}
                            placeholder={
                              SDLC_STAGE_META.find((m) => m.key === currentStage.key)?.placeholder
                            }
                            value={draftValue}
                            onChange={(e) =>
                              setStageNoteDrafts((prev) => ({
                                ...prev,
                                [draftKey]: e.target.value,
                              }))
                            }
                          />
                        </div>

                        <div className="sdlc-stage-editor-actions">
                          <span className="cell-muted">
                            Criterios: {item.criteriosAceptacion}
                          </span>
                          <button
                            type="button"
                            className="btn btn-primary"
                            onClick={() => {
                              void handleStageUpdate(item.id, currentStage.key, {
                                notas: draftValue,
                              });
                              notify(`Etapa "${currentStage.label}" actualizada.`);
                            }}
                          >
                            <CheckCircle2 size={15} aria-hidden="true" /> Guardar etapa
                          </button>
                        </div>
                      </div>
                    )}
                  </div>
                );
              })
            )}
          </div>
        </div>
      )}

      {/* ==================== TAB 2: CURATED AGENT PROPOSALS ==================== */}
      {subView === 'proposals' && (
        <div className="proposals-grid">
          {AGENT_PROPOSALS.map((prop) => {
            const alreadyAdopted = existingTitles.has(prop.titulo.trim().toLowerCase());
            return (
              <div key={prop.id} className="card proposal-card">
                <h3 className="proposal-title">
                  <Lightbulb size={17} aria-hidden="true" /> {prop.titulo}
                </h3>

                <div className="ticket-meta">
                  <span className={`badge ${getPriorityBadge(prop.prioridad)}`}>
                    {prop.prioridad}
                  </span>
                  <span className="badge badge-blue">{prop.modulo}</span>
                  <span className="badge badge-slate num">{prop.puntos} pts</span>
                  <span className="badge badge-slate num">{prop.versionSugerida}</span>
                </div>

                <div className="proposal-section">
                  <div className="proposal-label">Brecha detectada</div>
                  <p className="proposal-text">{prop.problema}</p>
                </div>

                <div className="proposal-section">
                  <div className="proposal-label">Propuesta de solución</div>
                  <p className="proposal-text">{prop.solucionPropuesta}</p>
                </div>

                <div className="proposal-section">
                  <div className="proposal-label">Impacto en arquitectura</div>
                  <p className="proposal-text">{prop.impactoArquitectura}</p>
                </div>

                <div className="proposal-footer">
                  <button
                    type="button"
                    className={alreadyAdopted ? 'btn btn-outline btn-full' : 'btn btn-primary btn-full'}
                    disabled={alreadyAdopted || !activeSprint}
                    onClick={() => void handleAdoptProposal(prop)}
                  >
                    {alreadyAdopted ? (
                      <>
                        <CheckCircle2 size={15} aria-hidden="true" /> En Sprint
                      </>
                    ) : (
                      <>
                        <Plus size={15} aria-hidden="true" /> Agregar al Sprint
                      </>
                    )}
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
