import { useMemo, useState, type FormEvent } from 'react';
import {
  addDoc,
  arrayUnion,
  collection,
  doc,
  serverTimestamp,
  updateDoc,
} from 'firebase/firestore';
import {
  Activity,
  CheckCircle2,
  Code2,
  MessageSquarePlus,
  Send,
  ShieldAlert,
  Wrench,
} from 'lucide-react';
import { db } from '../firebase';
import type {
  DevTicket,
  Empleado,
  Obra,
  TicketCategory,
  TicketPriority,
  TicketStatus,
  WebUser,
} from '../types';

interface DevPortalProps {
  user: WebUser;
  tickets: DevTicket[];
  obras: Obra[];
  empleados: Empleado[];
  totalAsistencias: number;
}

const MODULES = [
  'Quiosco Biométrico',
  'Escáner Facial 1:1',
  'Geocerca GPS',
  'Sincronización Offline',
  'Panel Capataz',
  'Dashboard Admin (App)',
  'Dashboard Web & Excel',
  'Seguridad / Firebase',
];

const STATUSES: TicketStatus[] = ['Abierto', 'En Progreso', 'En Revisión', 'Resuelto'];
const PRIORITIES: TicketPriority[] = ['Baja', 'Media', 'Alta', 'Crítica'];
const CATEGORIES: TicketCategory[] = ['Mejora', 'Bug', 'Mantenimiento', 'Seguridad'];

export function DevPortal({
  user,
  tickets,
  obras,
  empleados,
  totalAsistencias,
}: DevPortalProps) {
  // New ticket form state
  const [titulo, setTitulo] = useState('');
  const [modulo, setModulo] = useState(MODULES[0]);
  const [tipo, setTipo] = useState<TicketCategory>('Mejora');
  const [prioridad, setPrioridad] = useState<TicketPriority>('Media');
  const [descripcion, setDescripcion] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);

  // Filters & comment drafts
  const [statusFilter, setStatusFilter] = useState<'ALL' | TicketStatus>('ALL');
  const [priorityFilter, setPriorityFilter] = useState<'ALL' | TicketPriority>('ALL');
  const [commentDrafts, setCommentDrafts] = useState<Record<string, string>>({});

  const enrolledCount = useMemo(
    () => empleados.filter((e) => e.hasFaceDescriptor).length,
    [empleados],
  );

  const openTicketsCount = useMemo(
    () => tickets.filter((t) => t.estado !== 'Resuelto').length,
    [tickets],
  );

  const filteredTickets = useMemo(() => {
    return tickets.filter((t) => {
      if (statusFilter !== 'ALL' && t.estado !== statusFilter) return false;
      if (priorityFilter !== 'ALL' && t.prioridad !== priorityFilter) return false;
      return true;
    });
  }, [tickets, statusFilter, priorityFilter]);

  const handleCreateTicket = async (e: FormEvent) => {
    e.preventDefault();
    if (!titulo.trim() || !descripcion.trim()) return;
    setSubmitting(true);
    setFeedback(null);

    try {
      await addDoc(collection(db, 'dev_tickets'), {
        titulo: titulo.trim(),
        modulo,
        tipo,
        prioridad,
        estado: 'Abierto',
        descripcion: descripcion.trim(),
        creadoPor: user.email,
        creadoPorRol: user.role,
        fechaCreacion: serverTimestamp(),
        fechaActualizacion: serverTimestamp(),
        comentarios: [],
      });
      setTitulo('');
      setDescripcion('');
      setFeedback('Comentario / solicitud enviada en tiempo real al tablero Dev.');
    } catch (err) {
      setFeedback(
        `Error al guardar en Firestore (verifica reglas para dev_tickets): ${String(err)}`,
      );
    } finally {
      setSubmitting(false);
    }
  };

  const handleStatusChange = async (ticketId: string, newStatus: TicketStatus) => {
    try {
      await updateDoc(doc(db, 'dev_tickets', ticketId), {
        estado: newStatus,
        fechaActualizacion: serverTimestamp(),
      });
    } catch (err) {
      setFeedback(`No se pudo actualizar el estado: ${String(err)}`);
    }
  };

  const handleAddComment = async (ticketId: string) => {
    const text = (commentDrafts[ticketId] ?? '').trim();
    if (!text) return;

    try {
      await updateDoc(doc(db, 'dev_tickets', ticketId), {
        comentarios: arrayUnion({
          id: `${Date.now()}`,
          autorEmail: user.email,
          autorRol: user.role,
          mensaje: text,
          fecha: new Date().toISOString(),
        }),
        fechaActualizacion: serverTimestamp(),
      });
      setCommentDrafts((prev) => ({ ...prev, [ticketId]: '' }));
    } catch (err) {
      setFeedback(`Error al publicar comentario: ${String(err)}`);
    }
  };

  const getPriorityBadgeClass = (p: TicketPriority) => {
    if (p === 'Crítica') return 'badge-red';
    if (p === 'Alta') return 'badge-orange';
    if (p === 'Media') return 'badge-amber';
    return 'badge-slate';
  };

  const getStatusBadgeClass = (s: TicketStatus) => {
    if (s === 'Resuelto') return 'badge-green';
    if (s === 'En Progreso') return 'badge-blue';
    if (s === 'En Revisión') return 'badge-amber';
    return 'badge-orange';
  };

  return (
    <div>
      {/* System Health Strip for Dev & Admin */}
      <div className="kpi-grid kpi-grid-4">
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Tickets Activos</span>
            <Wrench size={17} aria-hidden="true" />
          </div>
          <div className="kpi-value">{openTicketsCount}</div>
          <div className="kpi-sub">de {tickets.length} históricos en Firestore</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Cobertura Biometría 1:1</span>
            <Activity size={17} aria-hidden="true" />
          </div>
          <div className="kpi-value">
            {enrolledCount}/{empleados.length}
          </div>
          <div className="kpi-sub">Perfiles con 5 fotos faciales registradas</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Obras y Registros Live</span>
            <CheckCircle2 size={17} aria-hidden="true" />
          </div>
          <div className="kpi-value">
            {obras.length} / {totalAsistencias}
          </div>
          <div className="kpi-sub">Proyecto Firebase: constructcheck-uvm</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Versión App Móvil</span>
            <Code2 size={17} aria-hidden="true" />
          </div>
          <div className="kpi-value">v2.2.0</div>
          <div className="kpi-sub">APK v3, minSdk 29, R8 Ofuscado</div>
        </div>
      </div>

      {feedback && (
        <div className={feedback.startsWith('Error') ? 'alert-error' : 'alert-success'}>
          {feedback}
        </div>
      )}

      <div className="dev-grid">
        {/* Left: Create Ticket / Improvement Note */}
        <div className="card">
          <div className="chart-card-head">
            <div>
              <h3>
                <MessageSquarePlus size={18} aria-hidden="true" />
                {user.role === 'admin'
                  ? 'Nueva Solicitud o Mejora para Dev'
                  : 'Registrar Nota Técnica o Mantenimiento'}
              </h3>
              <p>Comunicación directa Admin y Dev sincronizada en Firestore</p>
            </div>
          </div>

          <form onSubmit={handleCreateTicket}>
            <div className="form-group">
              <label htmlFor="ticket-titulo">Título corto</label>
              <input
                id="ticket-titulo"
                type="text"
                className="input"
                placeholder="Ej. Agregar filtro por cuadrilla en reporte semanal"
                value={titulo}
                onChange={(e) => setTitulo(e.target.value)}
                required
              />
            </div>

            <div className="form-group">
              <label htmlFor="ticket-modulo">Módulo afectado</label>
              <select
                id="ticket-modulo"
                className="input"
                value={modulo}
                onChange={(e) => setModulo(e.target.value)}
              >
                {MODULES.map((m) => (
                  <option key={m} value={m}>
                    {m}
                  </option>
                ))}
              </select>
            </div>

            <div className="form-row-2">
              <div className="form-group">
                <label htmlFor="ticket-categoria">Categoría</label>
                <select
                  id="ticket-categoria"
                  className="input"
                  value={tipo}
                  onChange={(e) => setTipo(e.target.value as TicketCategory)}
                >
                  {CATEGORIES.map((c) => (
                    <option key={c} value={c}>
                      {c}
                    </option>
                  ))}
                </select>
              </div>

              <div className="form-group">
                <label htmlFor="ticket-prioridad">Prioridad</label>
                <select
                  id="ticket-prioridad"
                  className="input"
                  value={prioridad}
                  onChange={(e) => setPrioridad(e.target.value as TicketPriority)}
                >
                  {PRIORITIES.map((p) => (
                    <option key={p} value={p}>
                      {p}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="form-group">
              <label htmlFor="ticket-desc">Descripción detallada</label>
              <textarea
                id="ticket-desc"
                className="input"
                rows={4}
                placeholder="Describe la mejora, incidencia o mantenimiento requerido…"
                value={descripcion}
                onChange={(e) => setDescripcion(e.target.value)}
                required
              />
            </div>

            <button type="submit" className="btn btn-primary btn-full" disabled={submitting}>
              <Send size={16} aria-hidden="true" /> {submitting ? 'Enviando…' : 'Publicar en Canal Dev'}
            </button>
          </form>
        </div>

        {/* Right: Real-time Tickets & Conversation Thread */}
        <div>
          <div className="card dev-toolbar">
            <div className="dev-toolbar-inner">
              <div>
                <h3 className="dev-toolbar-title">
                  Tablero de Mantenimiento y Mejoras ({filteredTickets.length})
                </h3>
                <p className="dev-toolbar-sub">
                  Hilo colaborativo en vivo entre Administrador y Desarrollador
                </p>
              </div>

              <div className="action-group">
                <select
                  className="input input-auto"
                  aria-label="Filtrar por estado"
                  value={statusFilter}
                  onChange={(e) =>
                    setStatusFilter(e.target.value as 'ALL' | TicketStatus)
                  }
                >
                  <option value="ALL">Todos los estados</option>
                  {STATUSES.map((s) => (
                    <option key={s} value={s}>
                      {s}
                    </option>
                  ))}
                </select>

                <select
                  className="input input-auto"
                  aria-label="Filtrar por prioridad"
                  value={priorityFilter}
                  onChange={(e) =>
                    setPriorityFilter(e.target.value as 'ALL' | TicketPriority)
                  }
                >
                  <option value="ALL">Todas las prioridades</option>
                  {PRIORITIES.map((p) => (
                    <option key={p} value={p}>
                      {p}
                    </option>
                  ))}
                </select>
              </div>
            </div>
          </div>

          <div className="ticket-list">
            {filteredTickets.length === 0 ? (
              <div className="card ticket-empty">
                <ShieldAlert size={36} className="ticket-empty-icon" aria-hidden="true" />
                <p className="cell-strong">No hay solicitudes o comentarios en esta vista.</p>
                <p className="cell-muted">
                  Crea el primer ticket desde el formulario para iniciar seguimiento Admin y Dev.
                </p>
              </div>
            ) : (
              filteredTickets.map((t) => (
                <div key={t.id} className="ticket-card">
                  <div className="ticket-head">
                    <div>
                      <div className="ticket-title">{t.titulo}</div>
                      <div className="ticket-author">
                        Creado por <strong>{t.creadoPor}</strong> ({t.creadoPorRol.toUpperCase()}),{' '}
                        {t.fechaCreacion.toLocaleString('es-MX', {
                          dateStyle: 'short',
                          timeStyle: 'short',
                        })}
                      </div>
                    </div>

                    <select
                      className="input input-auto"
                      value={t.estado}
                      onChange={(e) =>
                        handleStatusChange(t.id, e.target.value as TicketStatus)
                      }
                      aria-label="Cambiar estado del ticket"
                    >
                      {STATUSES.map((s) => (
                        <option key={s} value={s}>
                          Estado: {s}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="ticket-meta">
                    <span className={`badge ${getStatusBadgeClass(t.estado)}`}>{t.estado}</span>
                    <span className={`badge ${getPriorityBadgeClass(t.prioridad)}`}>
                      Prioridad {t.prioridad}
                    </span>
                    <span className="badge badge-blue">{t.modulo}</span>
                    <span className="badge badge-slate">{t.tipo}</span>
                  </div>

                  <p className="ticket-desc">{t.descripcion}</p>

                  <div className="comment-thread">
                    {t.comentarios.map((c) => (
                      <div
                        key={c.id}
                        className={`comment-bubble ${
                          c.autorRol === 'dev' ? 'comment-dev' : 'comment-admin'
                        }`}
                      >
                        <div className="comment-head">
                          <span
                            className={
                              c.autorRol === 'dev'
                                ? 'comment-author-dev'
                                : 'comment-author-admin'
                            }
                          >
                            {c.autorRol === 'dev' ? 'Dev' : 'Admin'}: {c.autorEmail}
                          </span>
                          <span className="comment-date">
                            {new Date(c.fecha).toLocaleString('es-MX', {
                              dateStyle: 'short',
                              timeStyle: 'short',
                            })}
                          </span>
                        </div>
                        <div>{c.mensaje}</div>
                      </div>
                    ))}

                    <div className="comment-form">
                      <input
                        type="text"
                        className="input"
                        placeholder={
                          user.role === 'dev'
                            ? 'Responder avance técnico o solución al Admin…'
                            : 'Agregar comentario o retroalimentación al Dev…'
                        }
                        value={commentDrafts[t.id] ?? ''}
                        onChange={(e) =>
                          setCommentDrafts((prev) => ({
                            ...prev,
                            [t.id]: e.target.value,
                          }))
                        }
                        onKeyDown={(e) => {
                          if (e.key === 'Enter') {
                            e.preventDefault();
                            void handleAddComment(t.id);
                          }
                        }}
                      />
                      <button
                        type="button"
                        className="btn btn-primary"
                        onClick={() => void handleAddComment(t.id)}
                      >
                        <Send size={15} aria-hidden="true" /> Enviar
                      </button>
                    </div>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
