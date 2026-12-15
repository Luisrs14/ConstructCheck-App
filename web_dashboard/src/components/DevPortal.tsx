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
      <div className="kpi-grid" style={{ gridTemplateColumns: 'repeat(4, minmax(0, 1fr))' }}>
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Tickets Activos</span>
            <Wrench size={17} color="#ea580c" />
          </div>
          <div className="kpi-value">{openTicketsCount}</div>
          <div className="kpi-sub">de {tickets.length} históricos en Firestore</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Cobertura Biometría 1:1</span>
            <Activity size={17} color="#16a34a" />
          </div>
          <div className="kpi-value">
            {enrolledCount}/{empleados.length}
          </div>
          <div className="kpi-sub">Perfiles con firma facial (170 rasgos)</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Obras / Registros Live</span>
            <CheckCircle2 size={17} color="#0f2942" />
          </div>
          <div className="kpi-value">
            {obras.length} / {totalAsistencias}
          </div>
          <div className="kpi-sub">Proyecto Firebase: constructcheck-uvm</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Versión App Móvil</span>
            <Code2 size={17} color="#2563eb" />
          </div>
          <div className="kpi-value">v1.1.0</div>
          <div className="kpi-sub">APK v3 · minSdk 29 · R8 Ofuscado</div>
        </div>
      </div>

      {feedback && (
        <div
          className="card"
          style={{
            marginBottom: 14,
            padding: '10px 14px',
            background: feedback.startsWith('Error') ? '#fee2e2' : '#dcfce7',
            borderColor: feedback.startsWith('Error') ? '#fca5a5' : '#86efac',
            color: feedback.startsWith('Error') ? '#dc2626' : '#15803d',
            fontWeight: 700,
            fontSize: '0.84rem',
          }}
        >
          {feedback}
        </div>
      )}

      <div className="dev-grid">
        {/* Left: Create Ticket / Improvement Note */}
        <div className="card">
          <div className="chart-card-head">
            <div>
              <h3>
                <MessageSquarePlus
                  size={18}
                  style={{ verticalAlign: 'middle', marginRight: 6 }}
                />
                {user.role === 'admin'
                  ? 'Nueva Solicitud o Mejora para Dev'
                  : 'Registrar Nota Técnica / Mantenimiento'}
              </h3>
              <p>Comunicación directa Admin ↔ Dev sincronizada en Firestore</p>
            </div>
          </div>

          <form onSubmit={handleCreateTicket}>
            <div className="form-group">
              <label>Título corto</label>
              <input
                type="text"
                className="input"
                placeholder="Ej. Agregar filtro por cuadrilla en reporte semanal"
                value={titulo}
                onChange={(e) => setTitulo(e.target.value)}
                required
              />
            </div>

            <div className="form-group">
              <label>Módulo afectado</label>
              <select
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

            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
              <div className="form-group">
                <label>Categoría</label>
                <select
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
                <label>Prioridad</label>
                <select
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
              <label>Descripción detallada / contexto</label>
              <textarea
                className="input"
                rows={4}
                placeholder="Describe la mejora, incidencia o mantenimiento requerido..."
                value={descripcion}
                onChange={(e) => setDescripcion(e.target.value)}
                required
              />
            </div>

            <button type="submit" className="btn btn-orange btn-full" disabled={submitting}>
              <Send size={16} /> {submitting ? 'Enviando...' : 'Publicar en Canal Dev'}
            </button>
          </form>
        </div>

        {/* Right: Real-time Tickets & Conversation Thread */}
        <div>
          <div className="card" style={{ marginBottom: 14, padding: 14 }}>
            <div
              style={{
                display: 'flex',
                flexWrap: 'wrap',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <div>
                <h3 style={{ fontSize: '1rem', color: '#0f2942', fontWeight: 800 }}>
                  Tablero de Mantenimiento y Mejoras ({filteredTickets.length})
                </h3>
                <p style={{ fontSize: '0.76rem', color: '#475569', fontWeight: 600 }}>
                  Hilo colaborativo en vivo entre Administrador y Desarrollador
                </p>
              </div>

              <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
                <select
                  className="input"
                  style={{ width: 'auto', padding: '7px 10px', fontSize: '0.8rem' }}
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
                  className="input"
                  style={{ width: 'auto', padding: '7px 10px', fontSize: '0.8rem' }}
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
              <div className="card" style={{ textAlign: 'center', padding: 34, color: '#64748b' }}>
                <ShieldAlert size={36} style={{ marginBottom: 8, opacity: 0.5 }} />
                <p style={{ fontWeight: 700 }}>No hay solicitudes o comentarios en esta vista.</p>
                <p style={{ fontSize: '0.82rem' }}>
                  Crea el primer ticket desde el formulario para iniciar seguimiento Admin ↔ Dev.
                </p>
              </div>
            ) : (
              filteredTickets.map((t) => (
                <div key={t.id} className="ticket-card">
                  <div className="ticket-head">
                    <div>
                      <div className="ticket-title">{t.titulo}</div>
                      <div style={{ fontSize: '0.75rem', color: '#64748b', fontWeight: 600 }}>
                        Creado por <strong>{t.creadoPor}</strong> ({t.creadoPorRol.toUpperCase()}) ·{' '}
                        {t.fechaCreacion.toLocaleString('es-MX', {
                          dateStyle: 'short',
                          timeStyle: 'short',
                        })}
                      </div>
                    </div>

                    <select
                      className="input"
                      style={{ width: 'auto', padding: '6px 10px', fontSize: '0.78rem', fontWeight: 700 }}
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
                        <div
                          style={{
                            display: 'flex',
                            justifyContent: 'space-between',
                            gap: 8,
                            marginBottom: 3,
                            fontSize: '0.73rem',
                            fontWeight: 800,
                            color: c.autorRol === 'dev' ? '#1d4ed8' : '#c2410c',
                          }}
                        >
                          <span>
                            {c.autorRol === 'dev' ? 'DEV' : 'ADMIN'} · {c.autorEmail}
                          </span>
                          <span style={{ color: '#64748b', fontWeight: 600 }}>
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
                            ? 'Responder avance técnico o solución al Admin...'
                            : 'Agregar comentario o retroalimentación al Dev...'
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
                        <Send size={15} /> Enviar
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
