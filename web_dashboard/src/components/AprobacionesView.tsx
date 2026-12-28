import { useMemo, useState } from 'react';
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
  Check,
  CheckCircle2,
  ChevronRight,
  Clock,
  DollarSign,
  FileCheck2,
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
  OBRA_CONFIG: 'Obra y horario',
  EMPLEADO_CREAR: 'Alta de trabajador',
  EMPLEADO_EDITAR: 'Edición de trabajador',
  EMPLEADO_BIOMETRIA: 'Biometría facial',
};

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
  const [selectedOt, setSelectedOt] = useState<SolicitudTiempoExtra | null>(null);

  const isAdmin = user.role === 'admin';
  const obraMap = useMemo(() => new Map(obras.map((o) => [o.id, o])), [obras]);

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

  const resolveCambio = async (item: SolicitudCambio, aprobar: boolean) => {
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
          fechaResolucion: now,
        },
        { merge: true },
      );

      await batch.commit();
      setFeedback(
        aprobar
          ? `Solicitud aprobada y aplicada: ${item.resumen}`
          : 'Solicitud rechazada. Se mantuvo el último estado aprobado.',
      );
    } catch {
      setFeedback('Error de permisos en Firestore al resolver la solicitud.');
    } finally {
      setBusyId(null);
    }
  };

  const resolveGasto = async (gasto: GastoTicket, aprobar: boolean) => {
    setBusyId(gasto.id);
    setFeedback(null);
    try {
      await updateDoc(doc(db, 'gastos_tickets', gasto.id), {
        estado: aprobar ? 'Aprobado' : 'Rechazado',
        notaAdmin: `${aprobar ? 'Aprobado' : 'Rechazado'} por ${user.displayName}`,
      });
      setFeedback(
        `${gasto.tipoGasto === 'PETICION_DINERO' ? 'Requisición' : 'Comprobación'} "${gasto.concepto}" ${aprobar ? 'aprobada' : 'rechazada'}.`,
      );
    } catch {
      setFeedback('No se pudo actualizar el gasto/requisición.');
    } finally {
      setBusyId(null);
    }
  };

  const resolveRetardoOrAudit = async (a: EnrichedAsistencia, aprobar: boolean) => {
    setBusyId(a.id);
    setFeedback(null);
    try {
      const now = Timestamp.now();
      const evKey = a.requiereAuditoria ? `audit_${a.id}` : `retardo_${a.id}`;
      const motivo = aprobar
        ? a.requiereAuditoria
          ? 'Contingencia validada por Admin'
          : `Retardo (+${a.minutosRetardo} min) justificado por Admin`
        : a.requiereAuditoria
          ? 'Contingencia rechazada por Admin'
          : `Retardo (+${a.minutosRetardo} min) registrado sin justificación`;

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
            <DollarSign size={13} aria-hidden="true" /> Presupuesto y Gastos ({counts.presupuesto})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'RETARDOS' ? 'active' : ''}`}
            onClick={() => setCategory('RETARDOS')}
          >
            <AlertTriangle size={13} aria-hidden="true" /> Retardos y Auditorías ({counts.retardos})
          </button>
          <button
            type="button"
            className={`chip-btn ${category === 'CAMBIOS' ? 'active' : ''}`}
            onClick={() => setCategory('CAMBIOS')}
          >
            <FileCheck2 size={13} aria-hidden="true" /> Cambios Obra/RH ({counts.cambios})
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
          {/* SECTION A: HORAS EXTRA (Ultra-light rows -> Smooth Blur Modal) */}
          {showHorasExtra && filteredHorasExtra.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Horas Extra ({filteredHorasExtra.length})</h3>
                  <p>Haz clic en el nombre para ver horarios, comentarios y aprobar o pedir respuesta al Supervisor</p>
                </div>
              </div>
              <div className="ot-slim-list">
                {filteredHorasExtra.slice(0, 30).map((sol) => {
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

          {/* SECTION B: PRESUPUESTO, REQUISICIONES Y GASTOS */}
          {showPresupuesto && filteredGastos.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Presupuesto, Requisiciones y Gastos ({filteredGastos.length})</h3>
                  <p>Requisiciones de fondos y comprobaciones de gasto pendientes de autorización</p>
                </div>
              </div>
              <div className="cards-grid">
                {filteredGastos.slice(0, 24).map((g) => {
                  const obraName = obraMap.get(g.obraId)?.nombre ?? g.obraId;
                  const isReq = g.tipoGasto === 'PETICION_DINERO';
                  return (
                    <article key={g.id} className="panel-card">
                      <div className="card-head-row">
                        <span className={`badge ${isReq ? 'badge-amber' : 'badge-blue'}`}>
                          {isReq ? 'Requisición de fondos' : 'Comprobación de gasto'}
                        </span>
                        <strong className="num" style={{ fontSize: 15 }}>
                          ${g.monto.toLocaleString('es-MX', { maximumFractionDigits: 2 })} MXN
                        </strong>
                      </div>
                      <h4 style={{ margin: '8px 0 4px', fontSize: 14.5 }}>{g.concepto}</h4>
                      <p className="muted-sm" style={{ marginBottom: 10 }}>
                        {g.empleadoNombre} · {obraName} · {g.categoria}
                        {g.activoNombre ? ` · ${g.activoNombre}` : ''}
                      </p>
                      {g.estado === 'Pendiente' && isAdmin ? (
                        <div style={{ display: 'flex', gap: 8 }}>
                          <button
                            type="button"
                            className="btn btn-outline"
                            disabled={busyId === g.id}
                            onClick={() => void resolveGasto(g, false)}
                          >
                            <X size={14} aria-hidden="true" /> Rechazar
                          </button>
                          <button
                            type="button"
                            className="btn btn-primary"
                            disabled={busyId === g.id}
                            onClick={() => void resolveGasto(g, true)}
                          >
                            <Check size={14} aria-hidden="true" /> Aprobar
                          </button>
                        </div>
                      ) : (
                        <span
                          className={`badge ${
                            g.estado === 'Aprobado' ? 'badge-green' : 'badge-red'
                          }`}
                        >
                          {g.estado}
                        </span>
                      )}
                    </article>
                  );
                })}
              </div>
            </section>
          )}

          {/* SECTION C: RETARDOS (LATE) Y AUDITORÍAS 60S */}
          {showRetardos && filteredRetardos.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Retardos y Contingencias 60s ({filteredRetardos.length})</h3>
                  <p>Entradas fuera de tolerancia y registros excepcionales por verificar</p>
                </div>
              </div>
              <div className="cards-grid">
                {filteredRetardos.slice(0, 24).map((a) => {
                  const evKey = a.requiereAuditoria ? `audit_${a.id}` : `retardo_${a.id}`;
                  const nota = eventualidadNotas[evKey];
                  const isResolved =
                    a.estadoAuditoria === 'APROBADO' ||
                    a.estadoAuditoria === 'RECHAZADO' ||
                    Boolean(nota?.descartada);

                  return (
                    <article key={a.id} className="panel-card">
                      <div className="card-head-row">
                        <span
                          className={`badge ${
                            a.requiereAuditoria ? 'badge-red' : 'badge-orange'
                          }`}
                        >
                          {a.requiereAuditoria
                            ? 'Contingencia 60s'
                            : `Retardo +${a.minutosRetardo} min`}
                        </span>
                        <span className="muted-sm num">
                          {a.timestamp.toLocaleString('es-MX', {
                            day: '2-digit',
                            month: 'short',
                            hour: '2-digit',
                            minute: '2-digit',
                          })}
                        </span>
                      </div>
                      <h4 style={{ margin: '8px 0 4px', fontSize: 14.5 }}>
                        {a.empleadoNombre}
                      </h4>
                      <p className="muted-sm" style={{ marginBottom: 8 }}>
                        {a.obraNombre} · {a.puesto} · Oficial {a.horaEntradaEsperada}
                      </p>
                      {nota?.comentarioSupervisor && (
                        <div className="event-note-chip" style={{ marginBottom: 8 }}>
                          <strong>Supervisor:</strong> {nota.comentarioSupervisor}
                        </div>
                      )}
                      {!isResolved && isAdmin ? (
                        <div style={{ display: 'flex', gap: 8 }}>
                          <button
                            type="button"
                            className="btn btn-outline"
                            disabled={busyId === a.id}
                            onClick={() => void resolveRetardoOrAudit(a, false)}
                          >
                            <X size={14} aria-hidden="true" />{' '}
                            {a.requiereAuditoria ? 'Rechazar' : 'Sin justificar'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-primary"
                            disabled={busyId === a.id}
                            onClick={() => void resolveRetardoOrAudit(a, true)}
                          >
                            <Check size={14} aria-hidden="true" />{' '}
                            {a.requiereAuditoria ? 'Validar' : 'Justificar'}
                          </button>
                        </div>
                      ) : (
                        <span
                          className={`badge ${
                            a.estadoAuditoria === 'RECHAZADO'
                              ? 'badge-red'
                              : 'badge-green'
                          }`}
                        >
                          {a.estadoAuditoria === 'RECHAZADO' ? 'Rechazado' : 'Validado / Justificado'}
                        </span>
                      )}
                    </article>
                  );
                })}
              </div>
            </section>
          )}

          {/* SECTION D: CAMBIOS DE OBRA / RH (SOLICITUDES DEL SUPERVISOR) */}
          {showCambios && filteredCambios.length > 0 && (
            <section className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Cambios de Obra y Personal ({filteredCambios.length})</h3>
                  <p>Propuestas del Supervisor sobre geocerca, horarios y altas/ediciones de RH</p>
                </div>
              </div>
              <div className="cards-grid">
                {filteredCambios.map((item) => (
                  <article key={item.id} className="panel-card">
                    <div className="card-head-row">
                      <span className="badge badge-blue">
                        {TIPO_LABEL[item.tipo] ?? item.tipo}
                      </span>
                      <span
                        className={`badge ${
                          item.estado === 'PENDIENTE'
                            ? 'badge-orange'
                            : item.estado === 'APROBADA'
                              ? 'badge-green'
                              : 'badge-red'
                        }`}
                      >
                        {item.estado === 'PENDIENTE'
                          ? 'Pendiente'
                          : item.estado === 'APROBADA'
                            ? 'Aprobada'
                            : 'Rechazada'}
                      </span>
                    </div>

                    <h4 style={{ margin: '10px 0 4px', fontSize: 15 }}>{item.resumen}</h4>
                    <p className="muted-sm" style={{ marginBottom: 10 }}>
                      Solicitado por {item.solicitadoPor} ·{' '}
                      {item.fechaSolicitud.toLocaleString('es-MX', {
                        day: '2-digit',
                        month: 'short',
                        hour: '2-digit',
                        minute: '2-digit',
                      })}
                    </p>

                    {item.estado === 'PENDIENTE' && isAdmin && (
                      <div style={{ display: 'flex', gap: 8 }}>
                        <button
                          type="button"
                          className="btn btn-outline"
                          disabled={busyId === item.id}
                          onClick={() => void resolveCambio(item, false)}
                        >
                          <X size={15} aria-hidden="true" /> Rechazar
                        </button>
                        <button
                          type="button"
                          className="btn btn-primary"
                          disabled={busyId === item.id}
                          onClick={() => void resolveCambio(item, true)}
                        >
                          <Check size={15} aria-hidden="true" /> Aprobar y aplicar
                        </button>
                      </div>
                    )}

                    {item.estado !== 'PENDIENTE' && item.resueltoPor && (
                      <p
                        className="muted-sm"
                        style={{ display: 'flex', alignItems: 'center', gap: 6 }}
                      >
                        {item.estado === 'APROBADA' ? (
                          <CheckCircle2 size={14} aria-hidden="true" />
                        ) : (
                          <XCircle size={14} aria-hidden="true" />
                        )}
                        Resuelto por {item.resueltoPor}
                        {item.notaAdmin ? ` · ${item.notaAdmin}` : ''}
                      </p>
                    )}
                  </article>
                ))}
              </div>
            </section>
          )}
        </div>
      )}

      <OvertimeDetailModal
        solicitud={selectedOt}
        obraNombre={selectedOt ? (obraMap.get(selectedOt.obraId)?.nombre ?? selectedOt.obraId) : ''}
        user={user}
        onClose={() => setSelectedOt(null)}
        onResolved={(msg) => setFeedback(msg)}
      />
    </div>
  );
}
