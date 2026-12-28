import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import {
  collection,
  doc,
  onSnapshot,
  setDoc,
} from 'firebase/firestore';
import {
  ArrowRightCircle,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  ClipboardCopy,
  Database,
  Download,
  FolderKanban,
  GitCommitHorizontal,
  Lightbulb,
  MoreHorizontal,
  Plus,
  RefreshCw,
  Rocket,
  SlidersHorizontal,
  Sparkles,
  Trash2,
  Wand2,
  X,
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
  aiDigest: {
    resumenEjecutivo: string;
    eficiencia: string;
    siguientePaso: string;
    alertas: string[];
  };
  autoSprints: DevSprint[];
}

interface AiSprintAudit {
  sprintId: string;
  score: number;
  verdict: string;
  bullets: string[];
  appliedChanges: number;
}

const LOCAL_STORAGE_KEY = 'constructcheck_dev_sprints_v2';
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

function mergeAutoSprints(current: DevSprint[], autoSprints: DevSprint[]): DevSprint[] {
  const autoIds = new Set(autoSprints.map((s) => s.id));
  const legacyIds = new Set(INITIAL_SPRINTS.map((s) => s.id));

  // Keep user-created custom sprints; replace legacy seed sprints with auto-synced sprints
  const customSprints = current.filter((sp) => !autoIds.has(sp.id) && !legacyIds.has(sp.id));

  const mergedAuto = autoSprints.map((autoSp) => {
    const existing = current.find((s) => s.id === autoSp.id);
    if (!existing) return autoSp;

    // Preserve any custom stories the user manually added into an auto-synced sprint
    const autoItemIds = new Set(autoSp.items.map((it) => it.id));
    const userAddedItems = existing.items.filter((it) => !autoItemIds.has(it.id));

    return {
      ...autoSp,
      items: [...autoSp.items, ...userAddedItems],
    };
  });

  return [...mergedAuto, ...customSprints].sort((a, b) => a.creadoEn.localeCompare(b.creadoEn));
}

export function SprintsStudio({ user }: SprintsStudioProps) {
  const [sprints, setSprints] = useState<DevSprint[]>(() => loadLocalSprints());
  const [syncMode, setSyncMode] = useState<'firestore' | 'local'>('firestore');
  const [selectedSprintId, setSelectedSprintId] = useState<string>(
    () => loadLocalSprints().find((s) => s.estado === 'Activo')?.id ?? INITIAL_SPRINTS[1].id,
  );
  const [subView, setSubView] = useState<'board' | 'proposals'>('board');

  // Auto-sync manifest & AI audit state
  const [syncManifest, setSyncManifest] = useState<SprintSyncManifest | null>(null);
  const [syncLoading, setSyncLoading] = useState(false);
  const [showTechRadar, setShowTechRadar] = useState(false);
  const [aiAudit, setAiAudit] = useState<AiSprintAudit | null>(null);
  const autoSyncedOnceRef = useRef(false);
  const firestoreLoadedRef = useRef(false);

  // Slide-over drawers (keeps main view spacious and uncluttered)
  const [drawerItemId, setDrawerItemId] = useState<string | null>(null);
  const [activeStageKey, setActiveStageKey] = useState<SdlcStageKey>('requisitos');
  const [stageNoteDraft, setStageNoteDraft] = useState('');
  const [showNewReqDrawer, setShowNewReqDrawer] = useState(false);
  const [showNewSprintDrawer, setShowNewSprintDrawer] = useState(false);

  // Row overflow menu state
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);

  // New Requirement Drawer fields
  const [reqTitle, setReqTitle] = useState('');
  const [reqModule, setReqModule] = useState(DEV_MODULES[0]);
  const [reqPriority, setReqPriority] = useState<TicketPriority>('Alta');
  const [reqPoints, setReqPoints] = useState<number>(5);
  const [reqSummary, setReqSummary] = useState('');
  const [reqAcceptance, setReqAcceptance] = useState('');

  // New Sprint Drawer fields
  const [newSprintName, setNewSprintName] = useState('');
  const [newSprintGoal, setNewSprintGoal] = useState('');
  const [newSprintVersion, setNewSprintVersion] = useState('v3.0.0');

  // Feedback / clipboard indicators
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const notify = useCallback((msg: string) => {
    setFeedback(msg);
    window.setTimeout(() => {
      setFeedback((curr) => (curr === msg ? null : curr));
    }, 4000);
  }, []);

  const persistManySprints = useCallback(
    async (nextList: DevSprint[]) => {
      setSprints(nextList);
      saveLocalSprints(nextList);
      if (syncMode === 'firestore') {
        try {
          await Promise.all(
            nextList.map((sp) => setDoc(doc(db, 'dev_sprints', sp.id), sp)),
          );
        } catch {
          setSyncMode('local');
        }
      }
    },
    [syncMode],
  );

  const fetchSprintSync = useCallback(async (): Promise<SprintSyncManifest | null> => {
    setSyncLoading(true);
    try {
      const resp = await fetch(`/sprint-sync.json?t=${Date.now()}`, {
        cache: 'no-store',
      });
      if (!resp.ok) return null;
      const data = (await resp.json()) as SprintSyncManifest;
      if (data && Array.isArray(data.autoSprints)) {
        setSyncManifest(data);
        return data;
      }
    } catch {
      // Optional static manifest; ignore if not yet built
    } finally {
      setSyncLoading(false);
    }
    return null;
  }, []);

  useEffect(() => {
    if (user.role !== 'dev') return;
    void fetchSprintSync();
  }, [user.role, fetchSprintSync]);

  useEffect(() => {
    if (user.role !== 'dev') return;

    const unsub = onSnapshot(
      collection(db, 'dev_sprints'),
      (snap) => {
        setSyncMode('firestore');
        firestoreLoadedRef.current = true;
        if (snap.empty) {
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
        firestoreLoadedRef.current = true;
        setSprints(loadLocalSprints());
      },
    );

    return () => unsub();
  }, [user.role]);

  // Auto-sync once per session when the repository has newer autoSprints than what is currently loaded
  useEffect(() => {
    if (!syncManifest || autoSyncedOnceRef.current || !firestoreLoadedRef.current) return;
    const latestActive = syncManifest.autoSprints.find((s) => s.estado === 'Activo');
    const hasLatest = latestActive
      ? sprints.some(
          (s) => s.id === latestActive.id && s.versionMeta === latestActive.versionMeta,
        )
      : true;
    const hasLegacyOnly = sprints.every((s) =>
      INITIAL_SPRINTS.some((seed) => seed.id === s.id),
    );

    autoSyncedOnceRef.current = true;
    if (!hasLatest || hasLegacyOnly) {
      const merged = mergeAutoSprints(sprints, syncManifest.autoSprints);
      void persistManySprints(merged);
      if (latestActive) {
        setSelectedSprintId(latestActive.id);
      }
      notify(`Sprints auto-actualizados con ${syncManifest.shortVersion} (App + Web).`);
    }
  }, [syncManifest, sprints, persistManySprints, notify]);

  const activeSprint = useMemo(() => {
    return sprints.find((s) => s.id === selectedSprintId) ?? sprints[sprints.length - 1] ?? null;
  }, [sprints, selectedSprintId]);

  const drawerItem = useMemo(() => {
    if (!activeSprint || !drawerItemId) return null;
    return activeSprint.items.find((i) => i.id === drawerItemId) ?? null;
  }, [activeSprint, drawerItemId]);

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

  const handleManualAutoSync = async () => {
    const latest = (await fetchSprintSync()) ?? syncManifest;
    if (!latest) {
      notify('No se encontró sprint-sync.json. Ejecuta npm run build para generarlo.');
      return;
    }
    const merged = mergeAutoSprints(sprints, latest.autoSprints);
    await persistManySprints(merged);
    const activeTarget = latest.autoSprints.find((s) => s.estado === 'Activo') ?? merged[merged.length - 1];
    if (activeTarget) setSelectedSprintId(activeTarget.id);
    notify(`Sprints sincronizados con ${latest.appVersion} (${latest.commit}).`);
  };

  const handleAiOptimizeSprint = async () => {
    if (!activeSprint) return;
    const now = new Date().toISOString();
    let appliedChanges = 0;

    // 1. Sort items by priority & progress so the sprint reads top-down cleanly
    const priorityRank: Record<TicketPriority, number> = {
      Crítica: 0,
      Alta: 1,
      Media: 2,
      Baja: 3,
    };

    const optimizedItems = [...activeSprint.items]
      .map((item) => {
        // Ensure stages have consistent progression (if desarrollo is done, requisitos/arquitectura/diseno are done)
        const devDone = item.etapas.find((e) => e.key === 'desarrollo')?.estado === 'Completado';
        if (devDone) {
          let changedItem = false;
          const fixedStages = item.etapas.map((st) => {
            if (
              (st.key === 'requisitos' || st.key === 'arquitectura' || st.key === 'diseno') &&
              st.estado !== 'Completado'
            ) {
              changedItem = true;
              return { ...st, estado: 'Completado' as StageStatus, actualizadoEn: now };
            }
            return st;
          });
          if (changedItem) {
            appliedChanges++;
            return { ...item, etapas: fixedStages, actualizadoEn: now };
          }
        }
        return item;
      })
      .sort((a, b) => {
        const pDiff = priorityRank[a.prioridad] - priorityRank[b.prioridad];
        if (pDiff !== 0) return pDiff;
        return computeItemProgress(a.etapas) - computeItemProgress(b.etapas);
      });

    // 2. Align sprint status automatically with actual completion
    const tempSprint: DevSprint = { ...activeSprint, items: optimizedItems };
    const progress = computeSprintProgress(tempSprint);
    let nextEstado: SprintStatus = activeSprint.estado;
    if (progress === 100 && activeSprint.items.length > 0 && activeSprint.estado !== 'Completado') {
      nextEstado = 'Completado';
      appliedChanges++;
    } else if (progress > 0 && progress < 100 && activeSprint.estado === 'Planificado') {
      nextEstado = 'Activo';
      appliedChanges++;
    }

    // Check if order changed
    const orderChanged = optimizedItems.some((it, idx) => it.id !== activeSprint.items[idx]?.id);
    if (orderChanged) appliedChanges++;

    if (appliedChanges > 0) {
      await persistSprint({
        ...tempSprint,
        estado: nextEstado,
        actualizadoEn: now,
      });
    }

    // 3. Build digestible AI efficiency findings
    const totalPoints = optimizedItems.reduce((acc, i) => acc + i.puntos, 0);
    const heavyItems = optimizedItems.filter((i) => i.puntos > 8);
    const blockedCount = optimizedItems.reduce(
      (acc, i) => acc + i.etapas.filter((s) => s.estado === 'Bloqueado').length,
      0,
    );
    const pendingItems = optimizedItems.filter((i) => computeItemProgress(i.etapas) < 100);

    let score = 100;
    const bullets: string[] = [];

    if (heavyItems.length > 0) {
      score -= heavyItems.length * 12;
      bullets.push(
        `Divide ${heavyItems.map((i) => i.codigo).join(', ')} (> 8 pts) en entregas más cortas de 3-5 pts.`,
      );
    } else {
      bullets.push('Tamaño óptimo: todas las historias están en 8 pts o menos para entregas ágiles.');
    }

    if (blockedCount > 0) {
      score -= blockedCount * 15;
      bullets.push(`Hay ${blockedCount} etapa(s) bloqueada(s) que frenan el cierre del sprint.`);
    } else {
      bullets.push('Flujo limpio sin bloqueos activos en las 6 fases SDLC.');
    }

    if (totalPoints > 24) {
      score -= 10;
      bullets.push(`Carga alta (${totalPoints} pts): mueve historias de prioridad Baja al siguiente sprint.`);
    } else {
      bullets.push(`Carga digerible (${totalPoints} pts en ${optimizedItems.length} historias).`);
    }

    if (pendingItems.length > 0) {
      bullets.push(`Foco inmediato recomendado: cerrar ${pendingItems[0].codigo} (${pendingItems[0].titulo}).`);
    } else if (optimizedItems.length > 0) {
      bullets.push('Sprint al 100%: listo para marcar release y pasar al siguiente bloque.');
    }

    score = Math.max(40, Math.min(100, score));
    const verdict =
      score >= 90
        ? 'Excelente eficiencia'
        : score >= 75
          ? 'Buen ritmo con ajustes menores'
          : 'Requiere simplificar carga';

    setAiAudit({
      sprintId: activeSprint.id,
      score,
      verdict,
      bullets,
      appliedChanges,
    });

    notify(
      appliedChanges > 0
        ? `IA optimizó el sprint (${appliedChanges} ajuste(s) aplicados · Salud ${score}%).`
        : `Análisis IA completado · Eficiencia ${score}%.`,
    );
  };

  const sprintStats = useMemo(() => {
    if (!activeSprint) {
      return {
        progress: 0,
        totalItems: 0,
        completedItems: 0,
        totalPoints: 0,
        completedPoints: 0,
        pendingAiStages: 0,
      };
    }

    const totalItems = activeSprint.items.length;
    let completedItems = 0;
    let totalPoints = 0;
    let completedPoints = 0;
    let pendingAiStages = 0;

    for (const item of activeSprint.items) {
      totalPoints += item.puntos;
      if (computeItemProgress(item.etapas) === 100) {
        completedItems++;
        completedPoints += item.puntos;
      }
      for (const st of item.etapas) {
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

  const openSdlcDrawer = (item: SprintItem, preferredStage?: SdlcStageKey) => {
    const targetKey =
      preferredStage ??
      item.etapas.find((st) => st.estado !== 'Completado')?.key ??
      'requisitos';
    const targetStage = item.etapas.find((st) => st.key === targetKey) ?? item.etapas[0];
    setDrawerItemId(item.id);
    setActiveStageKey(targetStage.key);
    setStageNoteDraft(targetStage.notas);
    setOpenMenuId(null);
  };

  const selectDrawerStage = (stageKey: SdlcStageKey) => {
    if (!drawerItem) return;
    const found = drawerItem.etapas.find((st) => st.key === stageKey);
    setActiveStageKey(stageKey);
    setStageNoteDraft(found?.notas ?? '');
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
    setShowNewReqDrawer(false);
    openSdlcDrawer(newItem, 'arquitectura');
    notify(`Requisito ${newItem.codigo} agregado al sprint.`);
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
      versionMeta: newSprintVersion.trim() || 'v3.0.0',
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
    setShowNewSprintDrawer(false);
    notify(`Sprint ${created.nombre} creado.`);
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

  const handleAdvanceNextStage = async (item: SprintItem) => {
    const nextPending = item.etapas.find((st) => st.estado !== 'Completado');
    if (!nextPending) {
      notify(`${item.codigo} ya completó las 6 etapas SDLC.`);
      setOpenMenuId(null);
      return;
    }
    const nextStatus: StageStatus =
      nextPending.estado === 'Pendiente' ? 'En Progreso' : 'Completado';
    await handleStageUpdate(item.id, nextPending.key, { estado: nextStatus });
    setOpenMenuId(null);
    notify(`${item.codigo}: ${nextPending.label} marcada como ${nextStatus}.`);
  };

  const handleDeleteItem = async (itemId: string) => {
    if (!activeSprint) return;
    setOpenMenuId(null);
    const ok = window.confirm('¿Eliminar esta historia del sprint?');
    if (!ok) return;
    await persistSprint({
      ...activeSprint,
      items: activeSprint.items.filter((i) => i.id !== itemId),
      actualizadoEn: new Date().toISOString(),
    });
    if (drawerItemId === itemId) setDrawerItemId(null);
    notify('Historia eliminada del sprint.');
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
    openSdlcDrawer(newItem, 'arquitectura');
    notify(`Propuesta agregada como ${newItem.codigo}.`);
  };

  const buildAntigravityBrief = (item: SprintItem): string => {
    const pendingStages = item.etapas
      .filter((s) => s.estado !== 'Completado')
      .map((s) => `- ${s.label} (${s.estado})`)
      .join('\n');

    return [
      `Desarrolla la historia **${item.codigo}: ${item.titulo}** del **${activeSprint?.nombre ?? 'Sprint activo'}** (meta ${item.versionObjetivo}).`,
      '',
      `**Módulo:** ${item.modulo} | **Prioridad:** ${item.prioridad} (${item.puntos} pts)`,
      '',
      '**Levantamiento de Requisitos:**',
      item.requisitosResumen,
      '',
      '**Criterios de Aceptación:**',
      item.criteriosAceptacion,
      '',
      '**Etapas SDLC pendientes:**',
      pendingStages || '- Revisión final y despliegue',
    ].join('\n');
  };

  const handleExportSprintMarkdown = () => {
    if (!activeSprint) return;
    const lines: string[] = [
      `# ${activeSprint.nombre} (${activeSprint.versionMeta})`,
      `Estado: ${activeSprint.estado} | Avance: ${sprintStats.progress}% | Fechas: ${activeSprint.fechaInicio} a ${activeSprint.fechaFin}`,
      `Objetivo: ${activeSprint.objetivo}`,
      '',
    ];

    for (const item of activeSprint.items) {
      lines.push(`## ${item.codigo}: ${item.titulo} (${computeItemProgress(item.etapas)}%)`);
      lines.push(`Módulo: ${item.modulo} | Prioridad: ${item.prioridad} | Puntos: ${item.puntos}`);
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

  const getCurrentStageLabel = (item: SprintItem): { label: string; badge: string } => {
    const blocked = item.etapas.find((st) => st.estado === 'Bloqueado');
    if (blocked) return { label: blocked.label, badge: 'badge-red' };
    const inProgress = item.etapas.find((st) => st.estado === 'En Progreso');
    if (inProgress) return { label: inProgress.label, badge: 'badge-blue' };
    const pending = item.etapas.find((st) => st.estado === 'Pendiente');
    if (pending) return { label: pending.label, badge: 'badge-slate' };
    return { label: 'Completado (6/6)', badge: 'badge-green' };
  };

  if (user.role !== 'dev') {
    return (
      <div className="alert-error">
        Acceso restringido: el estudio de Sprints y SDLC es exclusivo del perfil Desarrollador.
      </div>
    );
  }

  const activeStageObj = drawerItem?.etapas.find((st) => st.key === activeStageKey) ?? null;
  const activeStageMeta = SDLC_STAGE_META.find((m) => m.key === activeStageKey);

  return (
    <div>
      {syncMode === 'local' && (
        <div className="sdlc-sync-banner">
          <div className="sdlc-sync-info">
            <Database size={16} aria-hidden="true" />
            <span>
              Guardando en modo local del navegador. Agrega la regla de <code>dev_sprints</code> en Firebase Console para sincronizar entre PC y celular.
            </span>
          </div>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() =>
              void copyText(
                'firestore_rule',
                DEV_SPRINTS_FIRESTORE_RULE,
                'Regla de Firestore para dev_sprints copiada.',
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

      {/* AI Executive Digest & Auto-Sync App + Web */}
      <div className="card ai-sprint-panel">
        <div className="ai-sprint-head">
          <div className="ai-sprint-title-wrap">
            <div className="ai-sprint-icon">
              <Sparkles size={18} aria-hidden="true" />
            </div>
            <div>
              <div className="ai-sprint-heading-row">
                <h3>Resumen IA · Auto-Sync App + Web</h3>
                {syncManifest && (
                  <span className="badge badge-blue">
                    {syncManifest.appVersion} · {syncManifest.commit}
                  </span>
                )}
                {syncManifest && (
                  <span className="badge badge-green">
                    Salud {syncManifest.healthScore}%
                  </span>
                )}
              </div>
              <p className="cell-muted">
                {syncManifest
                  ? syncManifest.aiDigest.resumenEjecutivo
                  : 'Conecta el manifiesto automático para sincronizar avances reales de la App Móvil y Dashboard Web.'}
              </p>
            </div>
          </div>

          <div className="action-group">
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => void handleManualAutoSync()}
              disabled={syncLoading}
            >
              <RefreshCw
                size={15}
                aria-hidden="true"
                className={syncLoading ? 'spin-icon' : ''}
              />
              {syncLoading ? 'Sincronizando…' : 'Sincronizar App + Web'}
            </button>
            <button
              type="button"
              className="btn btn-primary"
              onClick={() => void handleAiOptimizeSprint()}
              disabled={!activeSprint}
            >
              <Wand2 size={15} aria-hidden="true" /> Optimizar con IA
            </button>
          </div>
        </div>

        {syncManifest && (
          <div className="ai-digest-grid">
            <div className="ai-digest-tile">
              <span className="ai-digest-label">Eficiencia del flujo</span>
              <p>{syncManifest.aiDigest.eficiencia}</p>
            </div>
            <div className="ai-digest-tile">
              <span className="ai-digest-label">Siguiente paso recomendado</span>
              <p>{syncManifest.aiDigest.siguientePaso}</p>
            </div>
          </div>
        )}

        {aiAudit && activeSprint && aiAudit.sprintId === activeSprint.id && (
          <div className="ai-audit-box">
            <div className="ai-audit-head">
              <strong>
                Diagnóstico IA de {activeSprint.nombre}: {aiAudit.verdict} ({aiAudit.score}%)
              </strong>
              {aiAudit.appliedChanges > 0 && (
                <span className="badge badge-green">
                  {aiAudit.appliedChanges} ajuste(s) aplicados
                </span>
              )}
            </div>
            <ul className="ai-audit-list">
              {aiAudit.bullets.map((line, i) => (
                <li key={i}>{line}</li>
              ))}
            </ul>
          </div>
        )}

        {syncManifest && (
          <div className="ai-radar-footer">
            <button
              type="button"
              className="btn-link-subtle"
              onClick={() => setShowTechRadar((prev) => !prev)}
            >
              {showTechRadar ? (
                <>
                  <ChevronUp size={15} aria-hidden="true" /> Ocultar radar técnico (capacidades y commits)
                </>
              ) : (
                <>
                  <ChevronDown size={15} aria-hidden="true" /> Ver radar técnico ({syncManifest.detectedFeatures.length} capacidades · {syncManifest.recentCommits.length} commits)
                </>
              )}
            </button>

            {showTechRadar && (
              <div className="ai-radar-grid">
                <div className="ai-radar-col">
                  <span className="ai-digest-label">Capacidades detectadas en código</span>
                  <div className="ai-feature-list">
                    {syncManifest.detectedFeatures.map((feat) => (
                      <div key={feat.id} className="ai-feature-row">
                        <CheckCircle2
                          size={14}
                          aria-hidden="true"
                          className={feat.done ? 'text-success' : 'text-muted'}
                        />
                        <span>{feat.label}</span>
                        <span className="badge badge-slate">{feat.module}</span>
                      </div>
                    ))}
                  </div>
                </div>

                <div className="ai-radar-col">
                  <span className="ai-digest-label">Actividad reciente (App + Web)</span>
                  <div className="ai-commit-list">
                    {syncManifest.recentCommits.slice(0, 6).map((c) => (
                      <div key={c.hash} className="ai-commit-row">
                        <GitCommitHorizontal size={14} aria-hidden="true" />
                        <span className="mono-code">{c.hash}</span>
                        <span className="ai-commit-msg">{c.message}</span>
                        <span className="badge badge-slate">{c.scope}</span>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Clean Spacious Toolbar */}
      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group" role="tablist" aria-label="Vistas de sprints">
            <button
              type="button"
              role="tab"
              aria-selected={subView === 'board'}
              className={`preset-tab ${subView === 'board' ? 'active' : ''}`}
              onClick={() => setSubView('board')}
            >
              Tablero SDLC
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
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setShowNewSprintDrawer(true)}
            >
              <Plus size={15} aria-hidden="true" /> Sprint
            </button>
            <button
              type="button"
              className="btn btn-outline"
              onClick={handleExportSprintMarkdown}
              disabled={!activeSprint}
            >
              <Download size={15} aria-hidden="true" /> Exportar MD
            </button>
            <button
              type="button"
              className="btn btn-primary"
              onClick={() => setShowNewReqDrawer(true)}
              disabled={!activeSprint}
            >
              <Plus size={15} aria-hidden="true" /> Nuevo Requisito
            </button>
          </div>
        </div>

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
              <span>{sp.nombre}</span>
              <span className="sprint-chip-meta num">
                {sp.versionMeta} ({computeSprintProgress(sp)}%)
              </span>
            </button>
          ))}
        </div>
      </div>

      {/* Spacious 3-Tile KPI Strip */}
      {activeSprint && (
        <div className="kpi-grid-3">
          <div className="kpi-card">
            <div className="kpi-header">
              <span>Avance del Sprint</span>
              <FolderKanban size={16} aria-hidden="true" />
            </div>
            <div className="kpi-value kpi-value-success">{sprintStats.progress}%</div>
            <div className="sdlc-progress-track">
              <div
                className="sdlc-progress-fill"
                style={{ width: `${sprintStats.progress}%` }}
              />
            </div>
            <div className="kpi-sub">
              {sprintStats.completedItems} de {sprintStats.totalItems} historias cerradas ({sprintStats.completedPoints}/{sprintStats.totalPoints} pts)
            </div>
          </div>

          <div className="kpi-card">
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
          </div>

          <div className="kpi-card">
            <div className="kpi-header">
              <span>Etapas AI pendientes</span>
              <Sparkles size={16} aria-hidden="true" />
            </div>
            <div className="kpi-value">{sprintStats.pendingAiStages}</div>
          </div>
        </div>
      )}

      {/* ==================== TAB 1: REUI SPACIOUS DATA TABLE ==================== */}
      {subView === 'board' && activeSprint && (
        <div className="card">
          <div className="chart-card-head">
            <div>
              <h3>{activeSprint.nombre}</h3>
              <p>{activeSprint.objetivo}</p>
            </div>
            <span className="badge badge-slate">
              {activeSprint.items.length} historias
            </span>
          </div>

          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Código</th>
                  <th>Historia y Módulo</th>
                  <th>Etapa Actual (6 fases)</th>
                  <th>Avance</th>
                  <th>Prioridad</th>
                  <th className="col-actions">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {activeSprint.items.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="cell-empty">
                      Este sprint aún no tiene historias. Usa “Nuevo Requisito” o adopta una propuesta de Antigravity AI.
                    </td>
                  </tr>
                ) : (
                  activeSprint.items.map((item) => {
                    const pct = computeItemProgress(item.etapas);
                    const currStage = getCurrentStageLabel(item);
                    const isMenuOpen = openMenuId === item.id;

                    return (
                      <tr
                        key={item.id}
                        className="row-clickable"
                        onClick={() => openSdlcDrawer(item)}
                      >
                        <td className="cell-nowrap">
                          <span className="mono-code">{item.codigo}</span>
                        </td>
                        <td>
                          <div className="cell-strong">{item.titulo}</div>
                          <div className="cell-muted">
                            {item.modulo} ({item.puntos} pts)
                          </div>
                        </td>
                        <td>
                          {currStage.badge === 'badge-red' || currStage.badge === 'badge-blue' ? (
                            <span className={`badge ${currStage.badge}`}>{currStage.label}</span>
                          ) : (
                            <span className="cell-muted">{currStage.label}</span>
                          )}
                          <div className="stage-pips" aria-label="Progreso de 6 etapas SDLC">
                            {item.etapas.map((st) => (
                              <span
                                key={st.key}
                                className={`stage-pip ${
                                  st.estado === 'Completado'
                                    ? 'pip-done'
                                    : st.estado === 'En Progreso'
                                      ? 'pip-active'
                                      : st.estado === 'Bloqueado'
                                        ? 'pip-blocked'
                                        : ''
                                }`}
                                title={`${st.label}: ${st.estado}`}
                              />
                            ))}
                          </div>
                        </td>
                        <td className="cell-nowrap">
                          <div className="inline-progress">
                            <div className="inline-progress-track">
                              <div
                                className="inline-progress-fill"
                                style={{ width: `${pct}%` }}
                              />
                            </div>
                            <span className="num cell-strong">{pct}%</span>
                          </div>
                        </td>
                        <td className="cell-nowrap">
                          {item.prioridad === 'Crítica' || item.prioridad === 'Alta' ? (
                            <span className={`badge ${getPriorityBadge(item.prioridad)}`}>
                              {item.prioridad}
                            </span>
                          ) : (
                            <span className="cell-muted">{item.prioridad}</span>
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
                              data-tooltip="Editar 6 etapas SDLC"
                              aria-label="Editar 6 etapas SDLC"
                              onClick={() => openSdlcDrawer(item)}
                            >
                              <SlidersHorizontal size={16} aria-hidden="true" />
                            </button>

                            <button
                              type="button"
                              className="icon-btn"
                              data-tooltip={copiedKey === item.id ? 'Brief copiado' : 'Copiar Brief AI'}
                              aria-label="Copiar Brief AI"
                              onClick={() =>
                                void copyText(
                                  item.id,
                                  buildAntigravityBrief(item),
                                  `Brief de ${item.codigo} copiado para Antigravity.`,
                                )
                              }
                            >
                              {copiedKey === item.id ? (
                                <Check size={16} aria-hidden="true" />
                              ) : (
                                <ClipboardCopy size={16} aria-hidden="true" />
                              )}
                            </button>

                            <div className="overflow-wrap">
                              <button
                                type="button"
                                className="icon-btn"
                                data-tooltip="Más acciones"
                                aria-label="Más acciones"
                                aria-expanded={isMenuOpen}
                                onClick={() => setOpenMenuId(isMenuOpen ? null : item.id)}
                              >
                                <MoreHorizontal size={16} aria-hidden="true" />
                              </button>

                              {isMenuOpen && (
                                <div className="overflow-menu" role="menu">
                                  <button
                                    type="button"
                                    className="overflow-item"
                                    role="menuitem"
                                    onClick={() => void handleAdvanceNextStage(item)}
                                  >
                                    <ArrowRightCircle size={15} aria-hidden="true" />
                                    <span>Avanzar etapa SDLC</span>
                                  </button>
                                  <button
                                    type="button"
                                    className="overflow-item"
                                    role="menuitem"
                                    onClick={() => openSdlcDrawer(item)}
                                  >
                                    <SlidersHorizontal size={15} aria-hidden="true" />
                                    <span>Abrir panel completo</span>
                                  </button>
                                  <button
                                    type="button"
                                    className="overflow-item overflow-item-danger"
                                    role="menuitem"
                                    onClick={() => void handleDeleteItem(item.id)}
                                  >
                                    <Trash2 size={15} aria-hidden="true" />
                                    <span>Eliminar historia</span>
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
      )}

      {/* ==================== TAB 2: AGENT PROPOSALS ==================== */}
      {subView === 'proposals' && (
        <div className="proposals-grid">
          {AGENT_PROPOSALS.map((prop) => {
            const alreadyAdded = existingTitles.has(prop.titulo.trim().toLowerCase());
            return (
              <div key={prop.id} className="card proposal-card">
                <h3 className="proposal-title">
                  <Lightbulb size={17} aria-hidden="true" />
                  <span>{prop.titulo}</span>
                </h3>

                <div className="ticket-meta">
                  <span className={`badge ${getPriorityBadge(prop.prioridad)}`}>
                    {prop.prioridad}
                  </span>
                  <span className="badge badge-slate">{prop.modulo}</span>
                  <span className="badge badge-blue">{prop.versionSugerida}</span>
                  <span className="badge badge-slate">{prop.puntos} pts</span>
                </div>

                <div className="proposal-section">
                  <span className="proposal-label">Problema detectado</span>
                  <p className="proposal-text">{prop.problema}</p>
                </div>

                <div className="proposal-section">
                  <span className="proposal-label">Solución propuesta</span>
                  <p className="proposal-text">{prop.solucionPropuesta}</p>
                </div>

                <div className="proposal-footer">
                  <button
                    type="button"
                    className={`btn btn-full ${alreadyAdded ? 'btn-outline' : 'btn-primary'}`}
                    disabled={alreadyAdded || !activeSprint}
                    onClick={() => void handleAdoptProposal(prop)}
                  >
                    {alreadyAdded ? (
                      <>
                        <CheckCircle2 size={16} aria-hidden="true" /> En Sprint
                      </>
                    ) : (
                      <>
                        <Plus size={16} aria-hidden="true" /> Adoptar
                      </>
                    )}
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}

      {/* ==================== SLIDE-OVER DRAWER: 6 STAGES SDLC ==================== */}
      {drawerItem && activeStageObj && (
        <div className="slide-overlay" onClick={() => setDrawerItemId(null)}>
          <div
            className="slide-drawer slide-drawer-wide"
            role="dialog"
            aria-modal="true"
            aria-label={`Etapas SDLC de ${drawerItem.codigo}`}
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>
                  {drawerItem.codigo}: {drawerItem.titulo}
                </h3>
                <div className="ticket-meta">
                  <span className={`badge ${getPriorityBadge(drawerItem.prioridad)}`}>
                    {drawerItem.prioridad}
                  </span>
                  <span className="badge badge-slate">{drawerItem.modulo}</span>
                  <span className="badge badge-blue">{drawerItem.versionObjetivo}</span>
                  <span className="badge badge-green">
                    {computeItemProgress(drawerItem.etapas)}% completado
                  </span>
                </div>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar panel"
                onClick={() => setDrawerItemId(null)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <div className="slide-body">
              <div className="proposal-section">
                <span className="proposal-label">Resumen de requisitos</span>
                <p className="proposal-text">{drawerItem.requisitosResumen}</p>
              </div>

              <div className="proposal-section">
                <span className="proposal-label">Selecciona una etapa SDLC para editar</span>
                <div className="sdlc-stage-strip">
                  {drawerItem.etapas.map((st, idx) => {
                    const stClass =
                      st.estado === 'Completado'
                        ? 'stage-done'
                        : st.estado === 'En Progreso'
                          ? 'stage-active'
                          : st.estado === 'Bloqueado'
                            ? 'stage-blocked'
                            : '';
                    return (
                      <button
                        key={st.key}
                        type="button"
                        className={`sdlc-stage-pill ${stClass} ${activeStageKey === st.key ? 'selected' : ''}`}
                        onClick={() => selectDrawerStage(st.key)}
                      >
                        <span className="sdlc-stage-idx">0{idx + 1}</span>
                        <span className="sdlc-stage-name">{st.label.split(' ')[0]}</span>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="sdlc-stage-editor">
                <div className="sdlc-stage-editor-head">
                  <span className="cell-strong">{activeStageObj.label}</span>
                  <span className="cell-muted">Responsable: {activeStageObj.responsable}</span>
                </div>

                <div className="form-row-2">
                  <div className="form-group form-group-compact">
                    <label htmlFor="dr-status">Estado de etapa</label>
                    <select
                      id="dr-status"
                      className="input"
                      value={activeStageObj.estado}
                      onChange={(e) =>
                        void handleStageUpdate(drawerItem.id, activeStageObj.key, {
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
                  </div>

                  <div className="form-group form-group-compact">
                    <label htmlFor="dr-owner">Responsable</label>
                    <select
                      id="dr-owner"
                      className="input"
                      value={activeStageObj.responsable}
                      onChange={(e) =>
                        void handleStageUpdate(drawerItem.id, activeStageObj.key, {
                          responsable: e.target.value as StageOwner,
                        })
                      }
                    >
                      {STAGE_OWNERS.map((own) => (
                        <option key={own} value={own}>
                          {own}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div className="form-group form-group-compact">
                  <label htmlFor="dr-notes">Entregables y notas técnicas</label>
                  <textarea
                    id="dr-notes"
                    className="input"
                    rows={5}
                    placeholder={activeStageMeta?.placeholder}
                    value={stageNoteDraft}
                    onChange={(e) => setStageNoteDraft(e.target.value)}
                  />
                </div>

                <div className="sdlc-stage-editor-actions">
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() =>
                      void copyText(
                        `brief_${drawerItem.id}`,
                        buildAntigravityBrief(drawerItem),
                        `Brief de ${drawerItem.codigo} copiado.`,
                      )
                    }
                  >
                    <ClipboardCopy size={15} aria-hidden="true" /> Copiar Brief AI
                  </button>

                  <button
                    type="button"
                    className="btn btn-primary"
                    onClick={() => {
                      void handleStageUpdate(drawerItem.id, activeStageObj.key, {
                        notas: stageNoteDraft,
                      });
                      notify(`Notas de ${activeStageObj.label} guardadas.`);
                    }}
                  >
                    <Check size={15} aria-hidden="true" /> Guardar etapa
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ==================== SLIDE-OVER DRAWER: NEW REQUIREMENT ==================== */}
      {showNewReqDrawer && (
        <div className="slide-overlay" onClick={() => setShowNewReqDrawer(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Nuevo requisito"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Nuevo Requisito</h3>
                <p className="cell-muted">
                  Captura solo el requerimiento; las 5 etapas técnicas se crean listas para Antigravity.
                </p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setShowNewReqDrawer(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreateRequirement}>
              <div className="form-group">
                <label htmlFor="req-title">Título de la historia</label>
                <input
                  id="req-title"
                  type="text"
                  className="input"
                  placeholder="Ej. Reporte PDF mensual por obra"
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
                  <label htmlFor="req-pts">Puntos</label>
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
                  placeholder="Describe qué problema resuelve y el comportamiento esperado…"
                  value={reqSummary}
                  onChange={(e) => setReqSummary(e.target.value)}
                  required
                />
              </div>

              <div className="form-group">
                <label htmlFor="req-acc">Criterios de aceptación (opcional)</label>
                <textarea
                  id="req-acc"
                  className="input"
                  rows={3}
                  placeholder="Condiciones para considerar terminada la historia…"
                  value={reqAcceptance}
                  onChange={(e) => setReqAcceptance(e.target.value)}
                />
              </div>

              <button type="submit" className="btn btn-primary btn-full">
                <Plus size={16} aria-hidden="true" /> Agregar al Sprint
              </button>
            </form>
          </div>
        </div>
      )}

      {/* ==================== SLIDE-OVER DRAWER: NEW SPRINT ==================== */}
      {showNewSprintDrawer && (
        <div className="slide-overlay" onClick={() => setShowNewSprintDrawer(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Nuevo Sprint"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Crear Nuevo Sprint</h3>
                <p className="cell-muted">Define una nueva iteración de ingeniería.</p>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setShowNewSprintDrawer(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreateSprint}>
              <div className="form-group">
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
              <div className="form-group">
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
              <div className="form-group">
                <label htmlFor="ns-goal">Objetivo principal</label>
                <textarea
                  id="ns-goal"
                  className="input"
                  rows={3}
                  placeholder="Meta de negocio o técnica de esta iteración…"
                  value={newSprintGoal}
                  onChange={(e) => setNewSprintGoal(e.target.value)}
                />
              </div>
              <button type="submit" className="btn btn-primary btn-full">
                Crear Sprint
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
