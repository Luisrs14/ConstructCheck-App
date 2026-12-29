import { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import { doc, Timestamp, updateDoc } from 'firebase/firestore';
import {
  CheckCircle2,
  MessageSquare,
  Send,
  Timer,
  UserCheck,
  Users,
  X,
  XCircle,
} from 'lucide-react';
import { db } from '../firebase';
import type { EstadoTiempoExtra, SolicitudTiempoExtra, WebUser } from '../types';

interface OvertimeDetailModalProps {
  solicitud: SolicitudTiempoExtra | null;
  obraNombre: string;
  user: WebUser;
  onClose: () => void;
  onResolved: (message: string) => void;
}

export function OvertimeDetailModal({
  solicitud,
  obraNombre,
  user,
  onClose,
  onResolved,
}: OvertimeDetailModalProps) {
  const [comment, setComment] = useState('');
  const [target, setTarget] = useState<'SUPERVISOR' | 'TRABAJADOR'>('SUPERVISOR');
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!solicitud) return;
    setComment(solicitud.comentarioAdmin ?? '');
    setTarget(solicitud.destinatarioComentarioAdmin ?? 'SUPERVISOR');
    setError(null);
  }, [solicitud]);

  useEffect(() => {
    if (!solicitud) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !saving) onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [solicitud, saving, onClose]);

  if (!solicitud) return null;

  const isAdmin = user.role === 'admin';
  const hasSupervisorComment = Boolean(solicitud.comentarioSupervisor?.trim());
  const isResolved = solicitud.estado === 'APROBADO' || solicitud.estado === 'RECHAZADO';

  const submitResolution = async (nuevoEstado: EstadoTiempoExtra, requireComment = false) => {
    if (saving || !isAdmin) return;
    const trimmed = comment.trim();
    if (requireComment && !trimmed) {
      setError('Escribe un comentario antes de enviarlo.');
      return;
    }
    setSaving(true);
    setError(null);
    try {
      await updateDoc(doc(db, 'solicitudes_tiempo_extra', solicitud.id), {
        estado: nuevoEstado,
        resueltoPorAdmin: user.displayName,
        ...(trimmed ? { comentarioAdmin: trimmed, destinatarioComentarioAdmin: target } : {}),
        actualizadoEn: Timestamp.now(),
      });
      const recipientLabel = target === 'TRABAJADOR' ? 'Trabajador' : 'Supervisor';
      const msg =
        nuevoEstado === 'APROBADO'
          ? `Tiempo extra de ${solicitud.empleadoNombre} (+${solicitud.horasExtra.toFixed(2)} h) aprobado.`
          : nuevoEstado === 'RECHAZADO'
            ? `Tiempo extra de ${solicitud.empleadoNombre} (+${solicitud.horasExtra.toFixed(2)} h) rechazado.`
            : `Comentario enviado al ${recipientLabel} sobre ${solicitud.empleadoNombre}.`;
      onResolved(msg);
      onClose();
    } catch {
      setError('Solo el Administrador puede actualizar este registro.');
    } finally {
      setSaving(false);
    }
  };

  return createPortal(
    <div
      className="test-confirm-backdrop"
      role="dialog"
      aria-modal="true"
      aria-label={`Detalle de tiempo extra de ${solicitud.empleadoNombre}`}
      onClick={() => {
        if (!saving) onClose();
      }}
    >
      <div
        className="test-confirm-modal ot-detail-modal"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="test-confirm-head">
          <div className="test-confirm-title-wrap">
            <span className="test-confirm-icon">
              <Timer size={18} aria-hidden="true" />
            </span>
            <div style={{ minWidth: 0 }}>
              <div className="approval-head-title-row">
                <h3>{solicitud.empleadoNombre}</h3>
                <span
                  className={`badge ${
                    solicitud.origen === 'EXPLICITO' ? 'badge-green' : 'badge-amber'
                  }`}
                >
                  {solicitud.origen === 'EXPLICITO' ? 'Tiempo extra' : 'Salida tardía'}
                </span>
                {isResolved && (
                  <span
                    className={`badge ${
                      solicitud.estado === 'APROBADO' ? 'badge-green' : 'badge-red'
                    }`}
                  >
                    {solicitud.estado === 'APROBADO' ? 'Aprobado' : 'Rechazado'}
                  </span>
                )}
              </div>
              <div className="cell-muted" style={{ fontSize: 12 }}>
                {obraNombre} · {solicitud.fechaClave}
              </div>
            </div>
          </div>
          <button
            type="button"
            className="icon-btn"
            disabled={saving}
            onClick={onClose}
            aria-label="Cerrar"
          >
            <X size={16} aria-hidden="true" />
          </button>
        </div>

        <div className="test-confirm-body">
          {/* Time Comparison Grid */}
          <div className="ot-time-grid">
            <div className="ot-time-box">
              <span className="ot-time-label">Salida oficial</span>
              <strong className="ot-time-val num">
                {solicitud.horaSalidaEsperada ?? '—'}
              </strong>
            </div>
            <div className="ot-time-box">
              <span className="ot-time-label">Registro real</span>
              <strong className="ot-time-val num">
                {solicitud.horaSalidaReal ?? '—'}
              </strong>
            </div>
            <div className="ot-time-box ot-time-box-accent">
              <span className="ot-time-label">Tiempo extra</span>
              <strong className="ot-time-val num">
                +{solicitud.horasExtra.toFixed(2)} h
              </strong>
            </div>
          </div>

          {/* Supervisor Comment (only shown when actually present) */}
          {hasSupervisorComment && (
            <div className="ot-supervisor-box">
              <div className="ot-box-title">
                <MessageSquare size={13} aria-hidden="true" />
                <span>Supervisor</span>
              </div>
              <p className="ot-box-text">{solicitud.comentarioSupervisor}</p>
            </div>
          )}

          {/* Admin Comment + Recipient Switch */}
          {isAdmin && (
            <div className="ot-admin-editor">
              <div className="ot-recipient-row">
                <span className="ot-recipient-label">Dirigir comentario a:</span>
                <div className="ot-recipient-switch" role="radiogroup" aria-label="Destinatario">
                  <button
                    type="button"
                    role="radio"
                    aria-checked={target === 'SUPERVISOR'}
                    className={`ot-recipient-btn ${target === 'SUPERVISOR' ? 'active' : ''}`}
                    onClick={() => setTarget('SUPERVISOR')}
                    disabled={saving}
                  >
                    <UserCheck size={13} aria-hidden="true" /> Supervisor
                  </button>
                  <button
                    type="button"
                    role="radio"
                    aria-checked={target === 'TRABAJADOR'}
                    className={`ot-recipient-btn ${target === 'TRABAJADOR' ? 'active' : ''}`}
                    onClick={() => setTarget('TRABAJADOR')}
                    disabled={saving}
                  >
                    <Users size={13} aria-hidden="true" /> Trabajador
                  </button>
                </div>
              </div>

              <textarea
                className="input ot-comment-textarea"
                rows={3}
                placeholder="Comentarios"
                value={comment}
                disabled={saving}
                onChange={(e) => {
                  setComment(e.target.value);
                  if (error) setError(null);
                }}
              />
            </div>
          )}

          {error && <div className="test-confirm-warn">{error}</div>}
        </div>

        {isAdmin && (
          <div className="test-confirm-actions ot-modal-actions">
            <button
              type="button"
              className="btn btn-outline ot-btn-reject"
              disabled={saving}
              onClick={() => void submitResolution('RECHAZADO')}
            >
              <XCircle size={15} aria-hidden="true" /> Rechazar
            </button>
            <button
              type="button"
              className="btn btn-outline"
              disabled={saving}
              onClick={() =>
                void submitResolution(
                  target === 'SUPERVISOR'
                    ? 'PENDIENTE_SUPERVISOR'
                    : (solicitud.estado === 'APROBADO' || solicitud.estado === 'RECHAZADO'
                        ? solicitud.estado
                        : 'PENDIENTE_ADMIN'),
                  true,
                )
              }
            >
              <Send size={14} aria-hidden="true" /> Enviar comentario
            </button>
            <button
              type="button"
              className="btn btn-primary"
              disabled={saving}
              onClick={() => void submitResolution('APROBADO')}
            >
              <CheckCircle2 size={15} aria-hidden="true" /> Aprobar
            </button>
          </div>
        )}
      </div>
    </div>,
    document.body,
  );
}
