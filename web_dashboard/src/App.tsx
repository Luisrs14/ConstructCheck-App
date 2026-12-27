import { useEffect, useMemo, useState } from 'react';
import { onAuthStateChanged, signOut } from 'firebase/auth';
import {
  collection,
  onSnapshot,
  orderBy,
  query,
  Timestamp,
} from 'firebase/firestore';
import {
  BarChart3,
  FolderKanban,
  HardHat,
  LogOut,
  Menu,
  Wrench,
  X,
} from 'lucide-react';
import { auth, db, resolveWebRole } from './firebase';
import type {
  Asistencia,
  DevTicket,
  Empleado,
  Obra,
  TicketComment,
  WebUser,
} from './types';
import { enrichAsistencias } from './utils/analytics';
import { LoginView } from './components/LoginView';
import { AnalyticsDashboard } from './components/AnalyticsDashboard';
import { DevPortal } from './components/DevPortal';
import { SprintsStudio } from './components/SprintsStudio';

function parseFirestoreDate(raw: unknown): Date {
  if (raw instanceof Timestamp) return raw.toDate();
  if (raw instanceof Date) return raw;
  if (typeof raw === 'string' || typeof raw === 'number') {
    const parsed = new Date(raw);
    if (!Number.isNaN(parsed.getTime())) return parsed;
  }
  return new Date();
}

export default function App() {
  const [authReady, setAuthReady] = useState(false);
  const [user, setUser] = useState<WebUser | null>(null);
  const [activeTab, setActiveTab] = useState<'analytics' | 'dev' | 'sprints'>('analytics');
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  const [obras, setObras] = useState<Obra[]>([]);
  const [empleados, setEmpleados] = useState<Empleado[]>([]);
  const [asistencias, setAsistencias] = useState<Asistencia[]>([]);
  const [tickets, setTickets] = useState<DevTicket[]>([]);

  useEffect(() => {
    const unsub = onAuthStateChanged(auth, async (fbUser) => {
      if (!fbUser || fbUser.isAnonymous) {
        setUser(null);
        setAuthReady(true);
        return;
      }
      const role = resolveWebRole(fbUser.email);
      if (!role) {
        await signOut(auth);
        setUser(null);
        setAuthReady(true);
        return;
      }
      setUser({
        uid: fbUser.uid,
        email: fbUser.email ?? '',
        role,
        displayName: role === 'admin' ? 'Administrador' : 'Desarrollador (Dev)',
      });
      setAuthReady(true);
    });
    return () => unsub();
  }, []);

  useEffect(() => {
    if (!user) return;

    const unsubObras = onSnapshot(collection(db, 'obras'), (snap) => {
      const list: Obra[] = snap.docs.map((d) => {
        const data = d.data();
        return {
          id: d.id,
          nombre: String(data.nombre ?? d.id),
          latitud: Number(data.latitud ?? 0),
          longitud: Number(data.longitud ?? 0),
          radioMetros: Number(data.radioMetros ?? 100),
          horaEntrada: String(data.horaEntrada ?? '08:00'),
          horaSalida: String(data.horaSalida ?? '17:00'),
        };
      });
      setObras(list);
    });

    const unsubEmpleados = onSnapshot(collection(db, 'empleados'), (snap) => {
      const list: Empleado[] = snap.docs
        .map((d) => {
          const data = d.data();
          const desc = data.faceDescriptor;
          return {
            id: d.id,
            nombre: String(data.nombre ?? 'Sin nombre'),
            puesto: String(data.puesto ?? 'Operario'),
            cuadrilla: String(data.cuadrilla ?? 'General'),
            obraId: String(data.obraId ?? 'obra_01'),
            activo: Boolean(data.activo ?? true),
            perfilFacialRegistrado: Boolean(data.perfilFacialRegistrado ?? false),
            hasFaceDescriptor: Array.isArray(desc) && desc.length > 0,
            fotoBase64: typeof data.fotoBase64 === 'string' ? data.fotoBase64 : undefined,
          };
        })
        .sort((a, b) => a.nombre.localeCompare(b.nombre));
      setEmpleados(list);
    });

    const unsubAsistencias = onSnapshot(
      query(collection(db, 'asistencias'), orderBy('timestamp', 'desc')),
      (snap) => {
        const list: Asistencia[] = snap.docs.map((d) => {
          const data = d.data();
          const rawTipo = String(data.tipo ?? 'ENTRADA').toUpperCase();
          return {
            id: d.id,
            empleadoId: String(data.empleadoId ?? ''),
            empleadoNombre: String(data.empleadoNombre ?? 'Desconocido'),
            obraId: String(data.obraId ?? 'obra_01'),
            tipo: rawTipo === 'SALIDA' ? 'SALIDA' : 'ENTRADA',
            timestamp: parseFirestoreDate(data.timestamp),
            latitud: Number(data.latitud ?? 0),
            longitud: Number(data.longitud ?? 0),
            distanciaMetros: Number(data.distanciaMetros ?? 0),
            confianzaFacial: Number(data.confianzaFacial ?? 0),
            estadoSync: String(data.estadoSync ?? 'SINCRONIZADO'),
            editadoPor: typeof data.editadoPor === 'string' ? data.editadoPor : undefined,
            motivoAuditoria:
              typeof data.motivoAuditoria === 'string' ? data.motivoAuditoria : undefined,
            fechaEdicion: data.fechaEdicion ? parseFirestoreDate(data.fechaEdicion) : undefined,
            requiereAuditoria: Boolean(data.requiereAuditoria ?? false),
            estadoAuditoria:
              typeof data.estadoAuditoria === 'string' ? data.estadoAuditoria : undefined,
            motivoExcepcion:
              typeof data.motivoExcepcion === 'string' ? data.motivoExcepcion : undefined,
          };
        });
        setAsistencias(list);
      },
    );

    const unsubTickets = onSnapshot(
      query(collection(db, 'dev_tickets'), orderBy('fechaCreacion', 'desc')),
      (snap) => {
        const list: DevTicket[] = snap.docs.map((d) => {
          const data = d.data();
          const rawComments = Array.isArray(data.comentarios) ? data.comentarios : [];
          const comentarios: TicketComment[] = rawComments.map((c: Record<string, unknown>) => ({
            id: String(c.id ?? Math.random()),
            autorEmail: String(c.autorEmail ?? ''),
            autorRol: c.autorRol === 'dev' ? 'dev' : 'admin',
            mensaje: String(c.mensaje ?? ''),
            fecha: String(c.fecha ?? new Date().toISOString()),
          }));
          return {
            id: d.id,
            titulo: String(data.titulo ?? 'Sin título'),
            modulo: String(data.modulo ?? 'General'),
            tipo: (data.tipo as DevTicket['tipo']) ?? 'Mejora',
            prioridad: (data.prioridad as DevTicket['prioridad']) ?? 'Media',
            estado: (data.estado as DevTicket['estado']) ?? 'Abierto',
            descripcion: String(data.descripcion ?? ''),
            creadoPor: String(data.creadoPor ?? ''),
            creadoPorRol: data.creadoPorRol === 'dev' ? 'dev' : 'admin',
            fechaCreacion: parseFirestoreDate(data.fechaCreacion),
            fechaActualizacion: parseFirestoreDate(data.fechaActualizacion),
            comentarios,
          };
        });
        setTickets(list);
      },
      () => {
        // Collection may not exist yet or await updated rules
        setTickets([]);
      },
    );

    return () => {
      unsubObras();
      unsubEmpleados();
      unsubAsistencias();
      unsubTickets();
    };
  }, [user]);

  const enrichedAsistencias = useMemo(
    () => enrichAsistencias(asistencias, empleados, obras),
    [asistencias, empleados, obras],
  );

  const openTicketCount = useMemo(
    () => tickets.filter((t) => t.estado !== 'Resuelto').length,
    [tickets],
  );

  if (!authReady) {
    return (
      <div className="login-shell">
        <div className="login-status">Conectando con Firebase…</div>
      </div>
    );
  }

  if (!user) {
    return <LoginView />;
  }

  const selectTab = (tab: 'analytics' | 'dev' | 'sprints') => {
    if (tab === 'sprints' && user.role !== 'dev') return;
    setActiveTab(tab);
    setMobileMenuOpen(false);
  };

  return (
    <div className="app-layout">
      {mobileMenuOpen && (
        <div className="drawer-backdrop" onClick={() => setMobileMenuOpen(false)} />
      )}

      <aside className={`sidebar ${mobileMenuOpen ? 'open' : ''}`}>
        <div className="sidebar-header">
          <div className="sidebar-brand">
            <div className="brand-icon brand-icon-sm">
              <HardHat size={22} aria-hidden="true" />
            </div>
            <div>
              <div className="sidebar-brand-title">ConstructCheck</div>
              <div className="sidebar-brand-sub">Portal Admin y Dev</div>
            </div>
          </div>

          <button
            type="button"
            className="menu-toggle"
            onClick={() => setMobileMenuOpen(false)}
            aria-label="Cerrar menú"
          >
            <X size={20} aria-hidden="true" />
          </button>
        </div>

        <nav className="sidebar-nav" aria-label="Navegación principal">
          <div className="nav-group-label">Operación</div>
          <button
            type="button"
            className={`nav-item ${activeTab === 'analytics' ? 'active' : ''}`}
            onClick={() => selectTab('analytics')}
          >
            <BarChart3 size={18} aria-hidden="true" />
            <span>Reportes y Gráficas</span>
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'dev' ? 'active' : ''}`}
            onClick={() => selectTab('dev')}
          >
            <Wrench size={18} aria-hidden="true" />
            <span>Canal Dev y Mejoras</span>
            {openTicketCount > 0 && <span className="nav-badge">{openTicketCount}</span>}
          </button>

          {user.role === 'dev' && (
            <>
              <div className="nav-group-label nav-group-spaced">Desarrollo (Solo Dev)</div>
              <button
                type="button"
                className={`nav-item ${activeTab === 'sprints' ? 'active' : ''}`}
                onClick={() => selectTab('sprints')}
              >
                <FolderKanban size={18} aria-hidden="true" />
                <span>Sprints y SDLC</span>
              </button>
            </>
          )}
        </nav>

        <div className="sidebar-footer">
          <div className="user-pill">
            <span className={`user-pill-role ${user.role === 'admin' ? 'role-admin' : 'role-dev'}`}>
              {user.displayName}
            </span>
            <div className="user-pill-email">{user.email}</div>
          </div>

          <button
            type="button"
            className="btn btn-sidebar-logout btn-full"
            onClick={() => void signOut(auth)}
          >
            <LogOut size={16} aria-hidden="true" /> Cerrar Sesión
          </button>
        </div>
      </aside>

      <div className="main-area">
        <header className="topbar">
          <div className="topbar-left">
            <button
              type="button"
              className="menu-toggle"
              onClick={() => setMobileMenuOpen(true)}
              aria-label="Abrir menú"
            >
              <Menu size={20} aria-hidden="true" />
            </button>
            <div className="topbar-title">
              <h2>
                {activeTab === 'analytics'
                  ? 'Dashboard de Reportes'
                  : activeTab === 'sprints' && user.role === 'dev'
                    ? 'Estudio de Sprints y SDLC'
                    : 'Mantenimiento Admin y Dev'}
              </h2>
              <p>
                {activeTab === 'analytics'
                  ? 'Filtros por fecha, obra, cuadrilla y agente con exportación Excel (.xlsx)'
                  : activeTab === 'sprints' && user.role === 'dev'
                    ? 'Control exclusivo de desarrollo: requisitos, arquitectura, diseño, código, QA y propuestas'
                    : 'Gestión de mejoras, incidencias y mantenimiento de módulos'}
              </p>
            </div>
          </div>

          <div className="live-pill" role="status">
            <span>Firestore Live</span>
            <span className="live-pill-project">constructcheck-uvm</span>
          </div>
        </header>

        <main className="content-container">
          {activeTab === 'analytics' ? (
            <AnalyticsDashboard
              user={user}
              obras={obras}
              empleados={empleados}
              enrichedAsistencias={enrichedAsistencias}
            />
          ) : activeTab === 'sprints' && user.role === 'dev' ? (
            <SprintsStudio user={user} />
          ) : (
            <DevPortal
              user={user}
              tickets={tickets}
              obras={obras}
              empleados={empleados}
              totalAsistencias={asistencias.length}
            />
          )}
        </main>
      </div>
    </div>
  );
}
