import { useMemo, useState } from 'react';
import {
  collection,
  doc,
  Timestamp,
  writeBatch,
} from 'firebase/firestore';
import { Check, CheckCircle2, Clock, X, XCircle } from 'lucide-react';
import { db } from '../firebase';
import type { SolicitudCambio, WebUser } from '../types';

interface AprobacionesViewProps {
  user: WebUser;
  solicitudes: SolicitudCambio[];
  missingPermission: boolean;
}

const TIPO_LABEL: Record<string, string> = {
  OBRA_CONFIG: 'Obra y horario',
  EMPLEADO_CREAR: 'Alta de trabajador',
  EMPLEADO_EDITAR: 'Edición de trabajador',
  EMPLEADO_BIOMETRIA: 'Biometría facial',
};

export function AprobacionesView({
  user,
  solicitudes,
  missingPermission,
}: AprobacionesViewProps) {
  const [filter, setFilter] = useState<'PENDIENTE' | 'HISTORIAL'>('PENDIENTE');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const items = useMemo(
    () =>
      solicitudes.filter((s) =>
        filter === 'PENDIENTE'
          ? s.estado === 'PENDIENTE'
          : s.estado !== 'PENDIENTE',
      ),
    [solicitudes, filter],
  );

  const pendingCount = useMemo(
    () => solicitudes.filter((s) => s.estado === 'PENDIENTE').length,
    [solicitudes],
  );

  const resolveRequest = async (item: SolicitudCambio, aprobar: boolean) => {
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
          (item.tipo === 'EMPLEADO_EDITAR' ||
            item.tipo === 'EMPLEADO_BIOMETRIA') &&
          item.targetId
        ) {
          batch.set(doc(db, 'empleados', item.targetId), proposed, {
            merge: true,
          });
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
          : `Solicitud rechazada. Se mantuvo el último estado aprobado.`,
      );
    } catch {
      setFeedback(
        'Error de permisos en Firestore al resolver la solicitud. Despliega firestore.rules.',
      );
    } finally {
      setBusyId(null);
    }
  };

  return (
    <div className="module-stack">
      {missingPermission && (
        <div className="sdlc-sync-banner">
          <div className="sdlc-sync-info">
            <span>
              Despliega <code>firestore.rules</code> del repositorio para
              habilitar <code>solicitudes_cambio</code>, <code>activos</code>,{' '}
              <code>gastos_tickets</code> y <code>avances_obra</code>.
            </span>
          </div>
        </div>
      )}

      {feedback && <div className="inline-notice">{feedback}</div>}

      <div className="filter-bar">
        <div className="chip-row">
          <button
            type="button"
            className={`chip-btn ${filter === 'PENDIENTE' ? 'active' : ''}`}
            onClick={() => setFilter('PENDIENTE')}
          >
            <Clock size={14} aria-hidden="true" /> Pendientes ({pendingCount})
          </button>
          <button
            type="button"
            className={`chip-btn ${filter === 'HISTORIAL' ? 'active' : ''}`}
            onClick={() => setFilter('HISTORIAL')}
          >
            <CheckCircle2 size={14} aria-hidden="true" /> Historial
          </button>
        </div>
      </div>

      {items.length === 0 ? (
        <div className="panel-card empty-state-card">
          <p>
            {filter === 'PENDIENTE'
              ? 'No hay solicitudes del Supervisor pendientes de aprobación.'
              : 'Aún no hay solicitudes resueltas.'}
          </p>
        </div>
      ) : (
        <div className="cards-grid">
          {items.map((item) => (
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

              <h3 style={{ margin: '10px 0 4px', fontSize: '15px' }}>
                {item.resumen}
              </h3>
              <p className="muted-sm" style={{ marginBottom: 10 }}>
                Solicitado por {item.solicitadoPor} ·{' '}
                {item.fechaSolicitud.toLocaleString('es-MX', {
                  day: '2-digit',
                  month: 'short',
                  hour: '2-digit',
                  minute: '2-digit',
                })}
              </p>

              <pre
                style={{
                  background: 'var(--well-bg, rgba(128,128,128,0.08))',
                  padding: '8px 10px',
                  borderRadius: '8px',
                  fontSize: '12px',
                  overflowX: 'auto',
                  marginBottom: 12,
                }}
              >
                {JSON.stringify(
                  Object.fromEntries(
                    Object.entries(item.datosPropuestos).filter(
                      ([k]) =>
                        k !== 'fotoBase64' &&
                        k !== 'faceDescriptor' &&
                        k !== 'faceTemplatesMap',
                    ),
                  ),
                  null,
                  2,
                )}
              </pre>

              {item.estado === 'PENDIENTE' && user.role === 'admin' && (
                <div style={{ display: 'flex', gap: 8 }}>
                  <button
                    type="button"
                    className="btn btn-outline"
                    disabled={busyId === item.id}
                    onClick={() => void resolveRequest(item, false)}
                  >
                    <X size={15} aria-hidden="true" /> Rechazar
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary"
                    disabled={busyId === item.id}
                    onClick={() => void resolveRequest(item, true)}
                  >
                    <Check size={15} aria-hidden="true" /> Aprobar y aplicar
                  </button>
                </div>
              )}

              {item.estado !== 'PENDIENTE' && item.resueltoPor && (
                <p className="muted-sm" style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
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
      )}
    </div>
  );
}
