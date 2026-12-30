import { useEffect, useMemo, useState } from 'react';
import { createPortal } from 'react-dom';
import {
  collection,
  doc,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  ChevronRight,
  Clock,
  DollarSign,
  ExternalLink,
  FileCheck2,
  MapPin,
  MessageSquare,
  Timer,
  X,
  XCircle,
} from 'lucide-react';
import { db } from '../firebase';
import type {
  EnrichedAsistencia,
  EventualidadNota,
  GastoTicket,
  Obra,
  SolicitudCambio,
  SolicitudTiempoExtra,
  WebUser,
} from '../types';
import { GeofenceDiffPreview } from './GeofenceDiffPreview';
import { OvertimeDetailModal } from './OvertimeDetailModal';

interface AprobacionesViewProps {
  user: WebUser;
  obras: Obra[];
  solicitudes: SolicitudCambio[];
  solicitudesTiempoExtra: SolicitudTiempoExtra[];
  gastos: GastoTicket[];
  enrichedAsistencias: EnrichedAsistencia[];
  eventualidadNotas: Record<string, EventualidadNota>;
  missingPermission: boolean;
}

type ApprovalCategory = 'ALL' | 'CAMBIOS' | 'HORAS_EXTRA' | 'PRESUPUESTO' | 'RETARDOS';

const TIPO_LABEL: Record<string, string> = {
  OBRA_CONFIG: 'Geocerca y horario',
  EMPLEADO_CREAR: 'Alta trabajador',
  EMPLEADO_EDITAR: 'Edición trabajador',
  EMPLEADO_BIOMETRIA: 'Biometría facial',
};

interface DiffRow {
  label: string;
  before: string;
  after: string;
  changed: boolean;
}

function fmtNum(v: unknown, decimals = 6): string {
  const n = typeof v === 'number' ? v : Number(v);
  return Number.isFinite(n) ? n.toFixed(decimals) : '—';
}

function fmtVal(v: unknown): string {
  if (v === undefined || v === null || v === '') return '—';
  if (typeof v === 'boolean') return v ? 'Sí' : 'No';
  return String(v);
}

function toImgSrc(raw?: unknown): string | null {
  if (typeof raw !== 'string' || !raw.trim()) return null;
  return raw.startsWith('data:image') ? raw : `data:image/jpeg;base64,${raw}`;
}

interface GeofenceDiffData {
  oldLat: number;
  oldLng: number;
  oldRadius: number;
  newLat: number;
  newLng: number;
  newRadius: number;
}

function buildCambioDiffRows(
  item: SolicitudCambio,
  obraMap: Map<string, Obra>,
): {
  rows: DiffRow[];
  mapLink?: string;
  previewImg?: string | null;
  geofenceDiff?: GeofenceDiffData;
} {
  const prev = item.datosAnteriores ?? {};
  const next = item.datosPropuestos ?? {};

  if (item.tipo === 'OBRA_CONFIG') {
    const liveObra = obraMap.get(item.targetId || item.obraId);
    const oldLat = prev.latitud ?? liveObra?.latitud;
    const oldLng = prev.longitud ?? liveObra?.longitud;
    const oldRadio = prev.radioMetros ?? liveObra?.radioMetros;
    const oldIn = prev.horaEntrada ?? liveObra?.horaEntrada;
    const oldOut = prev.horaSalida ?? liveObra?.horaSalida;

    const newLat = next.latitud ?? oldLat;
    const newLng = next.longitud ?? oldLng;
    const newRadio = next.radioMetros ?? oldRadio;
    const newIn = next.horaEntrada ?? oldIn;
    const newOut = next.horaSalida ?? oldOut;

    const oldLatNum = Number(oldLat);
    const oldLngNum = Number(oldLng);
    const oldRadNum = Number(oldRadio);
    const newLatNum = Number(newLat);
    const newLngNum = Number(newLng);
    const newRadNum = Number(newRadio);

    const latChanged = Math.abs(oldLatNum - newLatNum) > 0.000001;
    const lngChanged = Math.abs(oldLngNum - newLngNum) > 0.000001;
    const radioChanged = Math.round(oldRadNum) !== Math.round(newRadNum);
    const inChanged = String(oldIn ?? '') !== String(newIn ?? '');
    const outChanged = String(oldOut ?? '') !== String(newOut ?? '');

    const mapLink =
      Number.isFinite(newLatNum) && Number.isFinite(newLngNum)
        ? `https://www.google.com/maps/search/?api=1&query=${newLatNum.toFixed(6)},${newLngNum.toFixed(6)}`
        : undefined;

    const geofenceDiff =
      Number.isFinite(oldLatNum) &&
      Number.isFinite(oldLngNum) &&
      Number.isFinite(oldRadNum) &&
      Number.isFinite(newLatNum) &&
      Number.isFinite(newLngNum) &&
      Number.isFinite(newRadNum)
        ? {
            oldLat: oldLatNum,
            oldLng: oldLngNum,
            oldRadius: oldRadNum,
            newLat: newLatNum,
            newLng: newLngNum,
            newRadius: newRadNum,
          }
        : undefined;

    return {
      mapLink,
      geofenceDiff,
      rows: [
        {
          label: 'Latitud',
          before: fmtNum(oldLat, 5),
          after: fmtNum(newLat, 5),
          changed: latChanged,
        },
        {
          label: 'Longitud',
          before: fmtNum(oldLng, 5),
          after: fmtNum(newLng, 5),
          changed: lngChanged,
        },
        {
          label: 'Radio geocerca',
          before: Number.isFinite(Number(oldRadio)) ? `${Math.round(Number(oldRadio))} m` : '—',
          after: Number.isFinite(Number(newRadio)) ? `${Math.round(Number(newRadio))} m` : '—',
          changed: radioChanged,
        },
        {
          label: 'Hora entrada',
          before: fmtVal(oldIn),
          after: fmtVal(newIn),
          changed: inChanged,
        },
        {
          label: 'Hora salida',
          before: fmtVal(oldOut),
          after: fmtVal(newOut),
          changed: outChanged,
        },
      ],
    };
  }

  if (item.tipo === 'EMPLEADO_CREAR') {
    const targetObra = obraMap.get(String(next.obraId ?? item.obraId))?.nombre ?? fmtVal(next.obraId);
    const hasFace = Boolean(next.perfilFacialRegistrado || next.faceDescriptor);
    return {
      previewImg: toImgSrc(next.fotoBase64),
      rows: [
        { label: 'Nombre', before: 'Nuevo', after: fmtVal(next.nombre), changed: true },
        { label: 'Puesto', before: '—', after: fmtVal(next.puesto), changed: true },
        { label: 'Cuadrilla', before: '—', after: fmtVal(next.cuadrilla), changed: true },
        { label: 'Obra', before: '—', after: targetObra, changed: true },
        ...(next.jornada
          ? [{ label: 'Jornada', before: '—', after: fmtVal(next.jornada), changed: true }]
          : []),
        {
          label: 'Biometría facial',
          before: 'Sin registro',
          after: hasFace ? 'Capturada (5 ángulos)' : 'Pendiente',
          changed: hasFace,
        },
      ],
    };
  }

  if (item.tipo === 'EMPLEADO_EDITAR') {
    const fields: Array<[string, string]> = [
      ['nombre', 'Nombre'],
      ['puesto', 'Puesto'],
      ['cuadrilla', 'Cuadrilla'],
      ['jornada', 'Jornada'],
    ];
    const rows: DiffRow[] = [];
    for (const [k, label] of fields) {
      if (k in prev || k in next) {
        const b = fmtVal(prev[k]);
        const a = fmtVal(next[k] ?? prev[k]);
        rows.push({ label, before: b, after: a, changed: b !== a });
      }
    }
    return { rows };
  }

  // EMPLEADO_BIOMETRIA or fallback
  const templatesCount =
    next.faceTemplatesMap && typeof next.faceTemplatesMap === 'object'
      ? Object.keys(next.faceTemplatesMap as Record<string, unknown>).length
      : 0;
  return {
    previewImg: toImgSrc(next.fotoBase64),
    rows: [
      {
        label: 'Colaborador',
        before: fmtVal(prev.nombre),
        after: fmtVal(prev.nombre || item.resumen),
        changed: false,
      },
      {
        label: 'Perfil facial',
        before: prev.perfilFacialRegistrado ? 'Registrado anterior' : 'Sin rostro',
        after: templatesCount > 0 ? `Actualizado (${templatesCount} ángulos)` : 'Actualizado',
        changed: true,
      },
    ],
  };
}

export function AprobacionesView({
  user,
  obras,
  solicitudes,
  solicitudesTiempoExtra,
  gastos,
  enrichedAsistencias,
  eventualidadNotas,
  missingPermission,
}: AprobacionesViewProps) {
  const [statusTab, setStatusTab] = useState<'PENDIENTE' | 'HISTORIAL'>('PENDIENTE');
  const [category, setCategory] = useState<ApprovalCategory>('ALL');
  const [obraFilter, setObraFilter] = useState<string>('ALL');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  // Active detail modals (centered smooth blur overlays)
  const [selectedOt, setSelectedOt] = useState<SolicitudTiempoExtra | null>(null);
  const [selectedCambio, setSelectedCambio] = useState<SolicitudCambio | null>(null);
  const [selectedGasto, setSelectedGasto] = useState<GastoTicket | null>(null);
  const [selectedRetardo, setSelectedRetardo] = useState<EnrichedAsistencia | null>(null);
  const [modalComment, setModalComment] = useState('');

  const isAdmin = user.role === 'admin';
  const obraMap = useMemo(() => new Map(obras.map((o) => [o.id, o])), [obras]);

  useEffect(() => {
    const hasModal = Boolean(selectedCambio || selectedGasto || selectedRetardo);
    if (!hasModal) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !busyId) {
        setSelectedCambio(null);
        setSelectedGasto(null);
        setSelectedRetardo(null);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [selectedCambio, selectedGasto, selectedRetardo, busyId]);

  // 1. Supervisor Change Requests (Obra / RH)
  const filteredCambios = useMemo(() => {
    return solicitudes.filter((s) => {
      if (obraFilter !== 'ALL' && s.obraId !== obraFilter) return false;
      return statusTab === 'PENDIENTE' ? s.estado === 'PENDIENTE' : s.estado !== 'PENDIENTE';
    });
  }, [solicitudes, statusTab, obraFilter]);

  // 2. Overtime Requests (Horas Extra)
  const filteredHorasExtra = useMemo(() => {
    return solicitudesTiempoExtra.filter((s) => {
      if (obraFilter !== 'ALL' && s.obraId !== obraFilter) return false;
      const isPending =
        s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN';
      return statusTab === 'PENDIENTE' ? isPending : !isPending;
    });
  }, [solicitudesTiempoExtra, statusTab, obraFilter]);

  // 3. Budget / Expense Requisitions (Presupuesto y Gastos)
  const filteredGastos = useMemo(() => {
    return gastos.filter((g) => {
      if (obraFilter !== 'ALL' && g.obraId !== obraFilter) return false;
      const isPending = g.estado === 'Pendiente';
      return statusTab === 'PENDIENTE' ? isPending : !isPending;
    });
  }, [gastos, statusTab, obraFilter]);

  // 4. Late Arrivals (Retardos) & 60s Contingency Audits
  const filteredRetardos = useMemo(() => {
    return enrichedAsistencias.filter((a) => {
      if (obraFilter !== 'ALL' && a.obraId !== obraFilter) return false;
      const isAudit = Boolean(a.requiereAuditoria);
      const isLate = a.esRetardo && a.tipo === 'ENTRADA' && !a.esTiempoExtra;
      if (!isAudit && !isLate) return false;

      const evKey = isAudit ? `audit_${a.id}` : `retardo_${a.id}`;
      const nota = eventualidadNotas[evKey];
      const auditResolved =
        a.estadoAuditoria === 'APROBADO' || a.estadoAuditoria === 'RECHAZADO';
      const isResolved = auditResolved || Boolean(nota?.descartada);

      return statusTab === 'PENDIENTE' ? !isResolved : isResolved;
    });
  }, [enrichedAsistencias, eventualidadNotas, statusTab, obraFilter]);

  // Live pending counts across ALL categories
  const counts = useMemo(() => {
    const cCambios = solicitudes.filter((s) => s.estado === 'PENDIENTE').length;
    const cOt = solicitudesTiempoExtra.filter(
      (s) => s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN',
    ).length;
    const cGastos = gastos.filter((g) => g.estado === 'Pendiente').length;
    const cRetardos = enrichedAsistencias.filter((a) => {
      const isAudit = Boolean(a.requiereAuditoria);
      const isLate = a.esRetardo && a.tipo === 'ENTRADA' && !a.esTiempoExtra;
      if (!isAudit && !isLate) return false;
      const evKey = isAudit ? `audit_${a.id}` : `retardo_${a.id}`;
      const nota = eventualidadNotas[evKey];
      const auditResolved =
        a.estadoAuditoria === 'APROBADO' || a.estadoAuditoria === 'RECHAZADO';
      return !auditResolved && !nota?.descartada;
    }).length;
    return {
      cambios: cCambios,
      horasExtra: cOt,
      presupuesto: cGastos,
      retardos: cRetardos,
      total: cCambios + cOt + cGastos + cRetardos,
    };
  }, [solicitudes, solicitudesTiempoExtra, gastos, enrichedAsistencias, eventualidadNotas]);

  const resolveCambio = async (item: SolicitudCambio, aprobar: boolean, nota: string) => {
    setBusyId(item.id);
    setFeedback(null);
    try {
      const batch = writeBatch(db);
      const now = Timestamp.now();

      if (aprobar) {
        const proposed = { ...item.datosPropuestos };
        if (item.tipo === 'OBRA_CONFIG') {
          const obraId = item.targetId || item.obraId;
          batch.set(doc(db, 'obras', obraId), proposed, { merge: true });
        } else if (item.tipo === 'EMPLEADO_CREAR') {
          const newEmpRef = doc(collection(db, 'empleados'));
          batch.set(newEmpRef, {
            ...proposed,
            activo: proposed.activo ?? true,
            fechaAlta: now,
          });
        } else if (
          (item.tipo === 'EMPLEADO_EDITAR' || item.tipo === 'EMPLEADO_BIOMETRIA') &&
          item.targetId
        ) {
          batch.set(doc(db, 'empleados', item.targetId), proposed, { merge: true });
        }
      }

      batch.set(
        doc(db, 'solicitudes_cambio', item.id),
        {
          estado: aprobar ? 'APROBADA' : 'RECHAZADA',
          resueltoPor: user.email,
          ...(nota.trim() ? { notaAdmin: nota.trim() } : {}),
          fechaResolucion: now,
        },
        { merge: true },
      );

      await batch.commit();
      setFeedback(
        aprobar
          ? `Cambio aprobado y aplicado: ${item.resumen}`
          : 'Solicitud rechazada. Se mantuvo el último estado vigente.',
      );
      setSelectedCambio(null);
    } catch {
      setFeedback('Error de permisos en Firestore al resolver la solicitud.');
    } finally {
      setBusyId(null);
    }
  };

  const resolveGasto = async (gasto: GastoTicket, aprobar: boolean, nota: string) => {
    setBusyId(gasto.id);
    setFeedback(null);
    try {
      const cleanNota = nota.trim();
      await updateDoc(doc(db, 'gastos_tickets', gasto.id), {
        estado: aprobar ? 'Aprobado' : 'Rechazado',
        notaAdmin: cleanNota || `${aprobar ? 'Aprobado' : 'Rechazado'} por ${user.displayName}`,
      });
      setFeedback(
        `${gasto.tipoGasto === 'PETICION_DINERO' ? 'Requisición' : 'Comprobación'} "${gasto.concepto}" ${aprobar ? 'aprobada' : 'rechazada'}.`,
      );
      setSelectedGasto(null);
    } catch {
      setFeedback('No se pudo actualizar el gasto/requisición.');
    } finally {
      setBusyId(null);
    }
  };

  const resolveRetardoOrAudit = async (a: EnrichedAsistencia, aprobar: boolean, nota: string) => {
    setBusyId(a.id);
    setFeedback(null);
    try {
      const now = Timestamp.now();
      const evKey = a.requiereAuditoria ? `audit_${a.id}` : `retardo_${a.id}`;
      const cleanNota = nota.trim();
      const motivo =
        cleanNota ||
        (aprobar
          ? a.requiereAuditoria
            ? 'Contingencia validada por Admin'
            : `Retardo (+${a.minutosRetardo} min) justificado por Admin`
          : a.requiereAuditoria
            ? 'Contingencia rechazada por Admin'
            : `Retardo (+${a.minutosRetardo} min) registrado sin justificación`);

      await updateDoc(doc(db, 'asistencias', a.id), {
        estadoAuditoria: aprobar ? 'APROBADO' : 'RECHAZADO',
        motivoAuditoria: motivo,
        editadoPor: user.email,
        fechaEdicion: now,
      });

      await setDoc(
        doc(db, 'eventualidades_notas', evKey),
        {
          eventualidadId: evKey,
          empleadoId: a.empleadoId,
          empleadoNombre: a.empleadoNombre,
          obraId: a.obraId,
          tipo: a.requiereAuditoria ? 'Contingencia 60s' : `Retardo +${a.minutosRetardo} min`,
          fechaIso: a.timestamp.toISOString().slice(0, 10),
          comentarioAdmin: motivo,
          descartada: true,
          actualizadoPor: user.displayName,
          actualizadoEn: now,
        },
        { merge: true },
      );

      setFeedback(
        `${a.empleadoNombre}: ${aprobar ? 'aprobado / justificado' : 'rechazado / registrado'}.`,
      );
      setSelectedRetardo(null);
    } catch {
      setFeedback('Solo el Administrador puede resolver retardos y auditorías.');
    } finally {
      setBusyId(null);
    }
  };

  const showCambios = category === 'ALL' || category === 'CAMBIOS';
  const showHorasExtra = category === 'ALL' || category === 'HORAS_EXTRA';
  const showPresupuesto = category === 'ALL' || category === 'PRESUPUESTO';
  const showRetardos = category === 'ALL' || category === 'RETARDOS';

  const totalVisible =
    (showCambios ? filteredCambios.length : 0) +
    (showHorasExtra ? filteredHorasExtra.length : 0) +
    (showPresupuesto ? filteredGastos.length : 0) +
    (showRetardos ? filteredRetardos.length : 0);

  const selectedCambioDiff = useMemo(
    () => (selectedCambio ? buildCambioDiffRows(selectedCambio, obraMap) : null),
    [selectedCambio, obraMap],
  );

  return (
    <div className="module-stack">
      {missingPermission && (
        <div className="sdlc-sync-banner">
          <div className="sdlc-sync-info">
            <span>
              Despliega <code>firestore.rules</code> para habilitar todas las colecciones.
            </span>
          </div>
        </div>
      )}

      {feedback && <div className="inline-notice">{feedback}</div>}

      {/* Unified Approval Toolbar */}
      <div className="card filter-panel">
        <div
          className="preset-row"
          style={{ marginBottom: 10, paddingBottom: 10, borderBottom: '1px solid var(--color-rule-2)' }}
        >
          <div className="preset-group">
            <button
              type="button"
              className={`preset-tab ${statusTab === 'PENDIENTE' ? 'active' : ''}`}
              onClick={() => setStatusTab('PENDIENTE')}
            >
              <Clock size={14} aria-hidden="true" /> Pendientes ({counts.total})
            </button>
            <button
              type="button"
              className={`preset-tab ${statusTab === 'HISTORIAL' ? 'active' : ''}`}
              onClick={() => setStatusTab('HISTORIAL')}
            >
              <CheckCircle2 size={14} aria-hidden="true" /> Historial
            </button>
          </div>

          <select
            className="input input-auto"
            value={obraFilter}
            onChange={(e) => setObraFilter(e.target.value)}
            aria-label="Filtrar aprobaciones por obra"
          >
            <option value="ALL">Todas las obras ({obras.length})</option>
            {obras.map((o) => (
              <option key={o.id} value={o.id}>
                {o.nombre}
              </option>
            ))}
          </select>
        </div>

        <div className="chip-row" style={{ flexWrap: 'wrap' }}>
          <button
            type="button"
            className={`chip-btn ${category === 'ALL' ? 'active' : ''}`}
            onClick={() => setCategory('ALL')}
          >
            Todas ({counts.total})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'CAMBIOS' ? 'active' : ''}`}
            onClick={() => setCategory('CAMBIOS')}
          >
            <FileCheck2 size={13} aria-hidden="true" /> Cambios Obra/RH ({counts.cambios})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'HORAS_EXTRA' ? 'active' : ''}`}
            onClick={() => setCategory('HORAS_EXTRA')}
          >
            <Timer size={13} aria-hidden="true" /> Horas Extra ({counts.horasExtra})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'PRESUPUESTO' ? 'active' : ''}`}
            onClick={() => setCategory('PRESUPUESTO')}
          >
            <DollarSign size={13} aria-hidden="true" /> Presupuesto ({counts.presupuesto})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'RETARDOS' ? 'active' : ''}`}
            onClick={() => setCategory('RETARDOS')}
          >
            <AlertTriangle size={13} aria-hidden="true" /> Retardos y Auditorías ({counts.retardos})
          </button>
        </div>
      </div>

      {totalVisible === 0 ? (
        <div className="panel-card empty-state-card">
          <p>
            {statusTab === 'PENDIENTE'
              ? 'Todo al día: no hay aprobaciones pendientes en esta categoría.'
              : 'Sin registros resueltos en esta categoría.'}
          </p>
        </div>
      ) : (
        <div className="module-stack">
          {/* SECTION A: CAMBIOS DE OBRA / RH (FIRST — Minimalist rows -> Blur Diff Modal) */}
          {showCambios && filteredCambios.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Cambios de Obra y Personal ({filteredCambios.length})</h3>
                  <p>Haz clic para ver el comparativo exacto de los cambios solicitados</p>
                </div>
              </div>
              <div className="ot-slim-list">
                {filteredCambios.map((item) => {
                  const obraName = obraMap.get(item.obraId)?.nombre ?? item.obraId;
                  return (
                    <button
                      key={item.id}
                      type="button"
                      className="ot-slim-row"
                      onClick={() => {
                        setModalComment(item.notaAdmin ?? '');
                        setSelectedCambio(item);
                      }}
                    >
                      <div className="ot-slim-left">
                        <span
                          className={`ot-status-dot ${
                            item.estado === 'APROBADA'
                              ? 'dot-green'
                              : item.estado === 'RECHAZADA'
                                ? 'dot-red'
                                : 'dot-blue'
                          }`}
                        />
                        <span className="ot-slim-name">
                          {item.tipo === 'OBRA_CONFIG'
                            ? obraName
                            : String(item.datosPropuestos?.nombre ?? item.resumen)}
                        </span>
                        <span className="ot-slim-obra">{obraName}</span>
                      </div>
                      <div className="ot-slim-right">
                        <span className="badge badge-blue">
                          {TIPO_LABEL[item.tipo] ?? item.tipo}
                        </span>
                        <ChevronRight size={15} className="cell-muted" aria-hidden="true" />
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>
          )}

          {/* SECTION B: HORAS EXTRA (Minimalist rows -> Smooth Blur Modal) */}
          {showHorasExtra && filteredHorasExtra.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Horas Extra ({filteredHorasExtra.length})</h3>
                  <p>Haz clic en el nombre para ver detalle y aprobar o enviar comentario</p>
                </div>
              </div>
              <div className="ot-slim-list">
                {filteredHorasExtra.slice(0, 40).map((sol) => {
                  const obraName = obraMap.get(sol.obraId)?.nombre ?? sol.obraId;
                  return (
                    <button
                      key={sol.id}
                      type="button"
                      className="ot-slim-row"
                      onClick={() => setSelectedOt(sol)}
                    >
                      <div className="ot-slim-left">
                        <span
                          className={`ot-status-dot ${
                            sol.estado === 'APROBADO'
                              ? 'dot-green'
                              : sol.estado === 'RECHAZADO'
                                ? 'dot-red'
                                : sol.estado === 'PENDIENTE_ADMIN'
                                  ? 'dot-blue'
                                  : 'dot-amber'
                          }`}
                        />
                        <span className="ot-slim-name">{sol.empleadoNombre}</span>
                        <span className="ot-slim-obra">{obraName}</span>
                      </div>
                      <div className="ot-slim-right">
                        <span className="badge badge-blue num">
                          +{sol.horasExtra.toFixed(2)} h
                        </span>
                        <ChevronRight size={15} className="cell-muted" aria-hidden="true" />
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>
          )}

          {/* SECTION C: PRESUPUESTO, REQUISICIONES Y GASTOS (Minimalist rows -> Blur Modal) */}
          {showPresupuesto && filteredGastos.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Presupuesto y Gastos ({filteredGastos.length})</h3>
                  <p>Haz clic para revisar comprobante, monto y resolver</p>
                </div>
              </div>
              <div className="ot-slim-list">
                {filteredGastos.slice(0, 40).map((g) => {
                  const obraName = obraMap.get(g.obraId)?.nombre ?? g.obraId;
                  return (
                    <button
                      key={g.id}
                      type="button"
                      className="ot-slim-row"
                      onClick={() => {
                        setModalComment(g.notaAdmin ?? '');
                        setSelectedGasto(g);
                      }}
                    >
                      <div className="ot-slim-left">
                        <span
                          className={`ot-status-dot ${
                            g.estado === 'Aprobado' || g.estado === 'Reembolsado'
                              ? 'dot-green'
                              : g.estado === 'Rechazado'
                                ? 'dot-red'
                                : 'dot-amber'
                          }`}
                        />
                        <span className="ot-slim-name">{g.concepto}</span>
                        <span className="ot-slim-obra">
                          {obraName} · {g.empleadoNombre}
                        </span>
                      </div>
                      <div className="ot-slim-right">
                        <span className="badge badge-green num">
                          ${g.monto.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
                        </span>
                        <ChevronRight size={15} className="cell-muted" aria-hidden="true" />
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>
          )}

          {/* SECTION D: RETARDOS (LATE) Y CONTINGENCIAS 60s (Minimalist rows -> Blur Modal) */}
          {showRetardos && filteredRetardos.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Retardos y Auditorías ({filteredRetardos.length})</h3>
                  <p>Haz clic para ver horarios, evidencia y resolver</p>
                </div>
              </div>
              <div className="ot-slim-list">
                {filteredRetardos.slice(0, 50).map((a) => (
                  <button
                    key={a.id}
                    type="button"
                    className="ot-slim-row"
                    onClick={() => {
                      const evKey = a.requiereAuditoria ? `audit_${a.id}` : `retardo_${a.id}`;
                      setModalComment(
                        a.motivoAuditoria ?? eventualidadNotas[evKey]?.comentarioAdmin ?? '',
                      );
                      setSelectedRetardo(a);
                    }}
                  >
                    <div className="ot-slim-left">
                      <span
                        className={`ot-status-dot ${
                          a.estadoAuditoria === 'APROBADO'
                            ? 'dot-green'
                            : a.estadoAuditoria === 'RECHAZADO'
                              ? 'dot-red'
                              : a.requiereAuditoria
                                ? 'dot-red'
                                : 'dot-amber'
                        }`}
                      />
                      <span className="ot-slim-name">{a.empleadoNombre}</span>
                      <span className="ot-slim-obra">{a.obraNombre}</span>
                    </div>
                    <div className="ot-slim-right">
                      <span
                        className={`badge ${a.requiereAuditoria ? 'badge-red' : 'badge-orange'} num`}
                      >
                        {a.requiereAuditoria ? 'Contingencia 60s' : `+${a.minutosRetardo} min`}
                      </span>
                      <ChevronRight size={15} className="cell-muted" aria-hidden="true" />
                    </div>
                  </button>
                ))}
              </div>
            </section>
          )}
        </div>
      )}

      {/* MODAL 1: HORAS EXTRA */}
      <OvertimeDetailModal
        solicitud={selectedOt}
        obraNombre={selectedOt ? (obraMap.get(selectedOt.obraId)?.nombre ?? selectedOt.obraId) : ''}
        user={user}
        onClose={() => setSelectedOt(null)}
        onResolved={(msg) => setFeedback(msg)}
      />

      {/* MODAL 2: CAMBIOS DE OBRA / RH (WITH EXPLICIT BEFORE -> AFTER DIFF) */}
      {selectedCambio &&
        selectedCambioDiff &&
        createPortal(
          <div
            className="test-confirm-backdrop"
            role="dialog"
            aria-modal="true"
            aria-label="Detalle de cambio solicitado"
            onClick={() => !busyId && setSelectedCambio(null)}
          >
            <div
              className="test-confirm-modal ot-detail-modal"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="test-confirm-head">
                <div className="test-confirm-title-wrap">
                  <span className="test-confirm-icon">
                    <FileCheck2 size={18} aria-hidden="true" />
                  </span>
                  <div style={{ minWidth: 0 }}>
                    <div className="approval-head-title-row">
                      <h3>
                        {selectedCambio.tipo === 'OBRA_CONFIG'
                          ? (obraMap.get(selectedCambio.obraId)?.nombre ?? selectedCambio.obraId)
                          : String(selectedCambio.datosPropuestos?.nombre ?? selectedCambio.resumen)}
                      </h3>
                      <span className="badge badge-blue">
                        {TIPO_LABEL[selectedCambio.tipo] ?? selectedCambio.tipo}
                      </span>
                      {selectedCambio.estado !== 'PENDIENTE' && (
                        <span
                          className={`badge ${
                            selectedCambio.estado === 'APROBADA' ? 'badge-green' : 'badge-red'
                          }`}
                        >
                          {selectedCambio.estado === 'APROBADA' ? 'Aprobada' : 'Rechazada'}
                        </span>
                      )}
                    </div>
                    <div className="cell-muted" style={{ fontSize: 12 }}>
                      {selectedCambio.solicitadoPor} ·{' '}
                      {selectedCambio.fechaSolicitud.toLocaleString('es-MX', {
                        day: '2-digit',
                        month: 'short',
                        hour: '2-digit',
                        minute: '2-digit',
                      })}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  className="icon-btn"
                  disabled={busyId === selectedCambio.id}
                  onClick={() => setSelectedCambio(null)}
                  aria-label="Cerrar"
                >
                  <X size={16} aria-hidden="true" />
                </button>
              </div>

              <div className="test-confirm-body">
                {selectedCambioDiff.geofenceDiff && (
                  <GeofenceDiffPreview {...selectedCambioDiff.geofenceDiff} />
                )}

                {/* Explicit Field-by-Field Diff Table */}
                <div className="approval-diff-list">
                  <div className="approval-diff-head">
                    <span>Campo</span>
                    <span>Actual</span>
                    <span />
                    <span>Propuesto</span>
                  </div>
                  {selectedCambioDiff.rows.map((r) => (
                    <div
                      key={r.label}
                      className={`approval-diff-row ${r.changed ? 'is-changed' : ''}`}
                    >
                      <span className="approval-diff-label">{r.label}</span>
                      <span className="approval-diff-before num">{r.before}</span>
                      <ArrowRight size={13} className="approval-diff-arrow" aria-hidden="true" />
                      <span className="approval-diff-after num">{r.after}</span>
                    </div>
                  ))}
                </div>

                {selectedCambioDiff.mapLink && (
                  <a
                    href={selectedCambioDiff.mapLink}
                    target="_blank"
                    rel="noreferrer"
                    className="btn btn-outline"
                    style={{ alignSelf: 'flex-start' }}
                  >
                    <MapPin size={14} aria-hidden="true" /> Ver ubicación propuesta en Maps{' '}
                    <ExternalLink size={13} aria-hidden="true" />
                  </a>
                )}

                {selectedCambioDiff.previewImg && (
                  <img
                    src={selectedCambioDiff.previewImg}
                    alt="Vista previa biométrica"
                    className="approval-preview-img"
                  />
                )}

                {selectedCambio.estado === 'PENDIENTE' && isAdmin && (
                  <textarea
                    className="input ot-comment-textarea"
                    rows={2}
                    placeholder="Comentarios"
                    value={modalComment}
                    disabled={busyId === selectedCambio.id}
                    onChange={(e) => setModalComment(e.target.value)}
                  />
                )}

                {selectedCambio.estado !== 'PENDIENTE' && selectedCambio.resueltoPor && (
                  <div className="ot-supervisor-box">
                    <p className="ot-box-text">
                      Resuelto por <strong>{selectedCambio.resueltoPor}</strong>
                      {selectedCambio.notaAdmin ? ` · ${selectedCambio.notaAdmin}` : ''}
                    </p>
                  </div>
                )}
              </div>

              {selectedCambio.estado === 'PENDIENTE' && isAdmin && (
                <div className="test-confirm-actions">
                  <button
                    type="button"
                    className="btn btn-outline ot-btn-reject"
                    disabled={busyId === selectedCambio.id}
                    onClick={() => void resolveCambio(selectedCambio, false, modalComment)}
                  >
                    <XCircle size={15} aria-hidden="true" /> Rechazar
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary"
                    disabled={busyId === selectedCambio.id}
                    onClick={() => void resolveCambio(selectedCambio, true, modalComment)}
                  >
                    <CheckCircle2 size={15} aria-hidden="true" /> Aprobar y aplicar
                  </button>
                </div>
              )}
            </div>
          </div>,
          document.body,
        )}

      {/* MODAL 3: PRESUPUESTO / GASTOS */}
      {selectedGasto &&
        createPortal(
          <div
            className="test-confirm-backdrop"
            role="dialog"
            aria-modal="true"
            aria-label="Detalle de presupuesto o gasto"
            onClick={() => !busyId && setSelectedGasto(null)}
          >
            <div
              className="test-confirm-modal ot-detail-modal"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="test-confirm-head">
                <div className="test-confirm-title-wrap">
                  <span className="test-confirm-icon">
                    <DollarSign size={18} aria-hidden="true" />
                  </span>
                  <div style={{ minWidth: 0 }}>
                    <div className="approval-head-title-row">
                      <h3>{selectedGasto.concepto}</h3>
                      <span
                        className={`badge ${
                          selectedGasto.tipoGasto === 'PETICION_DINERO'
                            ? 'badge-orange'
                            : 'badge-blue'
                        }`}
                      >
                        {selectedGasto.tipoGasto === 'PETICION_DINERO'
                          ? 'Requisición'
                          : 'Comprobación'}
                      </span>
                    </div>
                    <div className="cell-muted" style={{ fontSize: 12 }}>
                      {obraMap.get(selectedGasto.obraId)?.nombre ?? selectedGasto.obraId} ·{' '}
                      {selectedGasto.empleadoNombre}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  className="icon-btn"
                  disabled={busyId === selectedGasto.id}
                  onClick={() => setSelectedGasto(null)}
                  aria-label="Cerrar"
                >
                  <X size={16} aria-hidden="true" />
                </button>
              </div>

              <div className="test-confirm-body">
                <div className="ot-time-grid">
                  <div className="ot-time-box ot-time-box-accent">
                    <span className="ot-time-label">Monto</span>
                    <strong className="ot-time-val num">
                      ${selectedGasto.monto.toLocaleString('es-MX', { maximumFractionDigits: 2 })}
                    </strong>
                  </div>
                  <div className="ot-time-box">
                    <span className="ot-time-label">Categoría</span>
                    <strong className="ot-time-val" style={{ fontSize: 13.5 }}>
                      {selectedGasto.categoria}
                    </strong>
                  </div>
                  <div className="ot-time-box">
                    <span className="ot-time-label">Factura</span>
                    <strong className="ot-time-val" style={{ fontSize: 13 }}>
                      {selectedGasto.requiereFactura
                        ? selectedGasto.rfcFactura || 'Sí'
                        : 'Sin factura'}
                    </strong>
                  </div>
                </div>

                {selectedGasto.activoNombre && (
                  <div className="ot-supervisor-box">
                    <p className="ot-box-text">
                      Activo vinculado: <strong>{selectedGasto.activoNombre}</strong>
                    </p>
                  </div>
                )}

                {toImgSrc(selectedGasto.fotoTicketBase64) && (
                  <img
                    src={toImgSrc(selectedGasto.fotoTicketBase64)!}
                    alt="Comprobante de gasto"
                    className="approval-preview-img"
                  />
                )}

                {selectedGasto.estado === 'Pendiente' && isAdmin && (
                  <textarea
                    className="input ot-comment-textarea"
                    rows={2}
                    placeholder="Comentarios"
                    value={modalComment}
                    disabled={busyId === selectedGasto.id}
                    onChange={(e) => setModalComment(e.target.value)}
                  />
                )}
              </div>

              {selectedGasto.estado === 'Pendiente' && isAdmin && (
                <div className="test-confirm-actions">
                  <button
                    type="button"
                    className="btn btn-outline ot-btn-reject"
                    disabled={busyId === selectedGasto.id}
                    onClick={() => void resolveGasto(selectedGasto, false, modalComment)}
                  >
                    <XCircle size={15} aria-hidden="true" /> Rechazar
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary"
                    disabled={busyId === selectedGasto.id}
                    onClick={() => void resolveGasto(selectedGasto, true, modalComment)}
                  >
                    <CheckCircle2 size={15} aria-hidden="true" /> Aprobar
                  </button>
                </div>
              )}
            </div>
          </div>,
          document.body,
        )}

      {/* MODAL 4: RETARDOS Y CONTINGENCIAS 60s */}
      {selectedRetardo &&
        createPortal(
          <div
            className="test-confirm-backdrop"
            role="dialog"
            aria-modal="true"
            aria-label="Detalle de retardo o auditoría"
            onClick={() => !busyId && setSelectedRetardo(null)}
          >
            {(() => {
              const evKey = selectedRetardo.requiereAuditoria
                ? `audit_${selectedRetardo.id}`
                : `retardo_${selectedRetardo.id}`;
              const nota = eventualidadNotas[evKey];
              const isResolved =
                selectedRetardo.estadoAuditoria === 'APROBADO' ||
                selectedRetardo.estadoAuditoria === 'RECHAZADO' ||
                Boolean(nota?.descartada);

              return (
                <div
                  className="test-confirm-modal ot-detail-modal"
                  onClick={(e) => e.stopPropagation()}
                >
                  <div className="test-confirm-head">
                    <div className="test-confirm-title-wrap">
                      <span className="test-confirm-icon">
                        <AlertTriangle size={18} aria-hidden="true" />
                      </span>
                      <div style={{ minWidth: 0 }}>
                        <div className="approval-head-title-row">
                          <h3>{selectedRetardo.empleadoNombre}</h3>
                          <span
                            className={`badge ${
                              selectedRetardo.requiereAuditoria ? 'badge-red' : 'badge-orange'
                            }`}
                          >
                            {selectedRetardo.requiereAuditoria
                              ? 'Contingencia 60s'
                              : `Retardo +${selectedRetardo.minutosRetardo} min`}
                          </span>
                        </div>
                        <div className="cell-muted" style={{ fontSize: 12 }}>
                          {selectedRetardo.obraNombre} ·{' '}
                          {selectedRetardo.timestamp.toLocaleString('es-MX', {
                            day: '2-digit',
                            month: 'short',
                            hour: '2-digit',
                            minute: '2-digit',
                          })}
                        </div>
                      </div>
                    </div>
                    <button
                      type="button"
                      className="icon-btn"
                      disabled={busyId === selectedRetardo.id}
                      onClick={() => setSelectedRetardo(null)}
                      aria-label="Cerrar"
                    >
                      <X size={16} aria-hidden="true" />
                    </button>
                  </div>

                  <div className="test-confirm-body">
                    <div className="ot-time-grid">
                      <div className="ot-time-box">
                        <span className="ot-time-label">Entrada oficial</span>
                        <strong className="ot-time-val num">
                          {selectedRetardo.horaEntradaEsperada}
                        </strong>
                      </div>
                      <div className="ot-time-box">
                        <span className="ot-time-label">Registro real</span>
                        <strong className="ot-time-val num">
                          {selectedRetardo.timestamp.toLocaleTimeString('es-MX', {
                            hour: '2-digit',
                            minute: '2-digit',
                          })}
                        </strong>
                      </div>
                      <div className="ot-time-box ot-time-box-accent">
                        <span className="ot-time-label">Puesto</span>
                        <strong className="ot-time-val" style={{ fontSize: 13 }}>
                          {selectedRetardo.puesto}
                        </strong>
                      </div>
                    </div>

                    {selectedRetardo.motivoExcepcion && (
                      <div className="ot-supervisor-box">
                        <div className="ot-box-title">
                          <AlertTriangle size={13} aria-hidden="true" />
                          <span>Motivo de contingencia</span>
                        </div>
                        <p className="ot-box-text">{selectedRetardo.motivoExcepcion}</p>
                      </div>
                    )}

                    {nota?.comentarioSupervisor?.trim() && (
                      <div className="ot-supervisor-box">
                        <div className="ot-box-title">
                          <MessageSquare size={13} aria-hidden="true" />
                          <span>Supervisor</span>
                        </div>
                        <p className="ot-box-text">{nota.comentarioSupervisor}</p>
                      </div>
                    )}

                    {toImgSrc(selectedRetardo.fotoEvidenciaBase64) && (
                      <img
                        src={toImgSrc(selectedRetardo.fotoEvidenciaBase64)!}
                        alt="Evidencia de contingencia"
                        className="approval-preview-img"
                      />
                    )}

                    {!isResolved && isAdmin && (
                      <textarea
                        className="input ot-comment-textarea"
                        rows={2}
                        placeholder="Comentarios"
                        value={modalComment}
                        disabled={busyId === selectedRetardo.id}
                        onChange={(e) => setModalComment(e.target.value)}
                      />
                    )}
                  </div>

                  {!isResolved && isAdmin && (
                    <div className="test-confirm-actions">
                      <button
                        type="button"
                        className="btn btn-outline ot-btn-reject"
                        disabled={busyId === selectedRetardo.id}
                        onClick={() =>
                          void resolveRetardoOrAudit(selectedRetardo, false, modalComment)
                        }
                      >
                        <XCircle size={15} aria-hidden="true" />{' '}
                        {selectedRetardo.requiereAuditoria ? 'Rechazar' : 'Sin justificar'}
                      </button>
                      <button
                        type="button"
                        className="btn btn-primary"
                        disabled={busyId === selectedRetardo.id}
                        onClick={() =>
                          void resolveRetardoOrAudit(selectedRetardo, true, modalComment)
                        }
                      >
                        <CheckCircle2 size={15} aria-hidden="true" />{' '}
                        {selectedRetardo.requiereAuditoria ? 'Validar' : 'Justificar'}
                      </button>
                    </div>
                  )}
                </div>
              );
            })()}
          </div>,
          document.body,
        )}
    </div>
  );
}
