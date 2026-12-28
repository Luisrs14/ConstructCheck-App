import { useEffect, useMemo, useState } from 'react';
import { onAuthStateChanged, signOut } from 'firebase/auth';
import {
  collection,
  doc,
  onSnapshot,
  orderBy,
  query,
  Timestamp,
} from 'firebase/firestore';
import {
  BarChart3,
  CheckCircle2,
  Construction,
  FolderKanban,
  HardHat,
  LayoutGrid,
  LogOut,
  MapPin,
  Menu,
  Moon,
  Receipt,
  Smartphone,
  Sun,
  Truck,
  Users,
  Wrench,
  X,
} from 'lucide-react';
import { auth, db, resolveWebRole } from './firebase';
import {
  DEFAULT_CATALOGOS_OPERACION,
  type Activo,
  type Asistencia,
  type AvanceObra,
  type CatalogosOperacion,
  type DevTicket,
  type Empleado,
  type GastoTicket,
  type Obra,
  type SolicitudCambio,
  type TicketComment,
  type TurnoCatalogo,
  type WebUser,
} from './types';
import { enrichAsistencias } from './utils/analytics';
import { LoginView } from './components/LoginView';
import { AnalyticsDashboard } from './components/AnalyticsDashboard';
import { AndroidEmulatorView } from './components/AndroidEmulatorView';
import { AprobacionesView } from './components/AprobacionesView';
import { DevPortal } from './components/DevPortal';
import { ObrasGeofenceView } from './components/ObrasGeofenceView';
import { SprintsStudio } from './components/SprintsStudio';
import {
  ActivosModuleView,
  AdminHubView,
  AvancesModuleView,
  GastosModuleView,
  RhModuleView,
  type WebTab,
} from './components/ModulesSuite';

function parseFirestoreDate(raw: unknown): Date {
  if (raw instanceof Timestamp) return raw.toDate();
  if (raw instanceof Date) return raw;
  if (typeof raw === 'string' || typeof raw === 'number') {
    const parsed = new Date(raw);
    if (!Number.isNaN(parsed.getTime())) return parsed;
  }
  return new Date();
}

const TAB_TITLE: Record<WebTab, string> = {
  hub: 'Inicio',
  obras: 'Obra y Geocerca',
  aprobaciones: 'Aprobaciones',
  analytics: 'Reportes',
  rh: 'Recursos Humanos',
  activos: 'Activos y Maquinaria',
  gastos: 'Gastos y Tickets',
  avances: 'Avances de Obra',
  dev: 'Canal Dev',
  sprints: 'Sprints y SDLC',
  emulator: 'Emulador Android',
};

export default function App() {
  const [themeMode, setThemeMode] = useState<'light' | 'dark'>(() => {
    try {
      return localStorage.getItem('cc_theme_mode') === 'dark' ? 'dark' : 'light';
    } catch {
      return 'light';
    }
  });
  const [authReady, setAuthReady] = useState(false);
  const [user, setUser] = useState<WebUser | null>(null);
  const [activeTab, setActiveTab] = useState<WebTab>('hub');
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  useEffect(() => {
    document.documentElement.dataset.mode = themeMode;
    try {
      localStorage.setItem('cc_theme_mode', themeMode);
    } catch {
      // Ignore storage quota errors
    }
  }, [themeMode]);

  const toggleTheme = () => {
    setThemeMode((prev) => (prev === 'dark' ? 'light' : 'dark'));
  };

  const [obras, setObras] = useState<Obra[]>([]);
  const [empleados, setEmpleados] = useState<Empleado[]>([]);
  const [asistencias, setAsistencias] = useState<Asistencia[]>([]);
  const [tickets, setTickets] = useState<DevTicket[]>([]);
  const [activos, setActivos] = useState<Activo[]>([]);
  const [gastos, setGastos] = useState<GastoTicket[]>([]);
  const [avances, setAvances] = useState<AvanceObra[]>([]);
  const [solicitudes, setSolicitudes] = useState<SolicitudCambio[]>([]);
  const [catalogos, setCatalogos] = useState<CatalogosOperacion>(DEFAULT_CATALOGOS_OPERACION);
  const [modulesPermissionMissing, setModulesPermissionMissing] = useState(false);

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
    setModulesPermissionMissing(false);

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
            direccion: typeof data.direccion === 'string' ? data.direccion : undefined,
            telefono: typeof data.telefono === 'string' ? data.telefono : undefined,
            jornada: typeof data.jornada === 'string' ? data.jornada : undefined,
            numeroImss: typeof data.numeroImss === 'string' ? data.numeroImss : undefined,
            vacacionesDisponibles:
              typeof data.vacacionesDisponibles === 'number'
                ? data.vacacionesDisponibles
                : undefined,
            permisosResumen:
              typeof data.permisosResumen === 'string' ? data.permisosResumen : undefined,
            contactoEmergenciaNombre:
              typeof data.contactoEmergenciaNombre === 'string'
                ? data.contactoEmergenciaNombre
                : undefined,
            contactoEmergenciaTelefono:
              typeof data.contactoEmergenciaTelefono === 'string'
                ? data.contactoEmergenciaTelefono
                : undefined,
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
        setTickets([]);
      },
    );

    const unsubActivos = onSnapshot(
      collection(db, 'activos'),
      (snap) => {
        const list: Activo[] = snap.docs
          .map((d) => {
            const data = d.data();
            return {
              id: d.id,
              nombre: String(data.nombre ?? 'Activo'),
              categoria: String(data.categoria ?? 'Camioneta'),
              placasSerie: String(data.placasSerie ?? ''),
              obraId: String(data.obraId ?? 'obra_01'),
              responsableId:
                typeof data.responsableId === 'string' ? data.responsableId : undefined,
              responsableNombre:
                typeof data.responsableNombre === 'string' ? data.responsableNombre : undefined,
              kilometrajeActual: Number(data.kilometrajeActual ?? 0),
              estado: String(data.estado ?? 'Operativo'),
              fallasActuales:
                typeof data.fallasActuales === 'string' ? data.fallasActuales : undefined,
              refaccionesPendientes:
                typeof data.refaccionesPendientes === 'string'
                  ? data.refaccionesPendientes
                  : undefined,
              fotoBase64:
                typeof data.fotoBase64 === 'string' ? data.fotoBase64 : undefined,
              actualizadoEn: parseFirestoreDate(data.actualizadoEn),
            };
          })
          .sort((a, b) => a.nombre.localeCompare(b.nombre));
        setActivos(list);
      },
      () => {
        setActivos([]);
        setModulesPermissionMissing(true);
      },
    );

    const unsubGastos = onSnapshot(
      query(collection(db, 'gastos_tickets'), orderBy('fecha', 'desc')),
      (snap) => {
        const list: GastoTicket[] = snap.docs.map((d) => {
          const data = d.data();
          return {
            id: d.id,
            empleadoId: String(data.empleadoId ?? ''),
            empleadoNombre: String(data.empleadoNombre ?? 'Colaborador'),
            obraId: String(data.obraId ?? 'obra_01'),
            concepto: String(data.concepto ?? 'Compra'),
            categoria: String(data.categoria ?? 'Materiales'),
            monto: Number(data.monto ?? 0),
            requiereFactura: Boolean(data.requiereFactura ?? false),
            rfcFactura: typeof data.rfcFactura === 'string' ? data.rfcFactura : undefined,
            estado: String(data.estado ?? 'Pendiente'),
            notaAdmin: typeof data.notaAdmin === 'string' ? data.notaAdmin : undefined,
            fotoTicketBase64:
              typeof data.fotoTicketBase64 === 'string' ? data.fotoTicketBase64 : undefined,
            fecha: parseFirestoreDate(data.fecha),
          };
        });
        setGastos(list);
      },
      () => {
        setGastos([]);
        setModulesPermissionMissing(true);
      },
    );

    const unsubAvances = onSnapshot(
      query(collection(db, 'avances_obra'), orderBy('fecha', 'desc')),
      (snap) => {
        const list: AvanceObra[] = snap.docs.map((d) => {
          const data = d.data();
          return {
            id: d.id,
            obraId: String(data.obraId ?? 'obra_01'),
            titulo: String(data.titulo ?? 'Reporte de avance'),
            fasePlaneacion: String(data.fasePlaneacion ?? 'Estructura'),
            periodo: String(data.periodo ?? 'Diario'),
            porcentajeReal: Number(data.porcentajeReal ?? 0),
            porcentajePlaneado: Number(data.porcentajePlaneado ?? 0),
            descripcion: String(data.descripcion ?? ''),
            reportadoPor: String(data.reportadoPor ?? 'Administración'),
            fotoBase64: typeof data.fotoBase64 === 'string' ? data.fotoBase64 : undefined,
            fecha: parseFirestoreDate(data.fecha),
          };
        });
        setAvances(list);
      },
      () => {
        setAvances([]);
        setModulesPermissionMissing(true);
      },
    );

    const unsubSolicitudes = onSnapshot(
      collection(db, 'solicitudes_cambio'),
      (snap) => {
        const list: SolicitudCambio[] = snap.docs
          .map((d) => {
            const data = d.data();
            return {
              id: d.id,
              tipo: String(data.tipo ?? 'OBRA_CONFIG'),
              obraId: String(data.obraId ?? 'obra_01'),
              targetId: String(data.targetId ?? ''),
              resumen: String(data.resumen ?? ''),
              datosAnteriores:
                typeof data.datosAnteriores === 'object' && data.datosAnteriores
                  ? (data.datosAnteriores as Record<string, unknown>)
                  : {},
              datosPropuestos:
                typeof data.datosPropuestos === 'object' && data.datosPropuestos
                  ? (data.datosPropuestos as Record<string, unknown>)
                  : {},
              solicitadoPor: String(data.solicitadoPor ?? 'Supervisor'),
              estado: String(data.estado ?? 'PENDIENTE'),
              fechaSolicitud: parseFirestoreDate(data.fechaSolicitud),
              resueltoPor:
                typeof data.resueltoPor === 'string' ? data.resueltoPor : undefined,
              notaAdmin:
                typeof data.notaAdmin === 'string' ? data.notaAdmin : undefined,
              fechaResolucion: data.fechaResolucion
                ? parseFirestoreDate(data.fechaResolucion)
                : undefined,
            };
          })
          .sort((a, b) => b.fechaSolicitud.getTime() - a.fechaSolicitud.getTime());
        setSolicitudes(list);
      },
      () => {
        setSolicitudes([]);
        setModulesPermissionMissing(true);
      },
    );

    const unsubCatalogos = onSnapshot(
      doc(db, 'catalogos', 'operacion'),
      (snap) => {
        if (!snap.exists()) {
          setCatalogos(DEFAULT_CATALOGOS_OPERACION);
          return;
        }
        const data = snap.data();
        const puestos = Array.isArray(data.puestos)
          ? data.puestos.map((x) => String(x).trim()).filter(Boolean)
          : [];
        const cuadrillas = Array.isArray(data.cuadrillas)
          ? data.cuadrillas.map((x) => String(x).trim()).filter(Boolean)
          : [];
        const turnos: TurnoCatalogo[] = Array.isArray(data.turnos)
          ? data.turnos
              .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object'))
              .map((t, idx) => ({
                id: String(t.id ?? `turno_${idx}`),
                nombre: String(t.nombre ?? 'Turno'),
                dias: String(t.dias ?? 'Lunes a Sábado'),
                horaEntrada: String(t.horaEntrada ?? '08:00'),
                horaSalida: String(t.horaSalida ?? '17:00'),
              }))
          : [];
        setCatalogos({
          puestos: puestos.length > 0 ? puestos : DEFAULT_CATALOGOS_OPERACION.puestos,
          cuadrillas:
            cuadrillas.length > 0 ? cuadrillas : DEFAULT_CATALOGOS_OPERACION.cuadrillas,
          turnos: turnos.length > 0 ? turnos : DEFAULT_CATALOGOS_OPERACION.turnos,
        });
      },
      () => {
        setCatalogos(DEFAULT_CATALOGOS_OPERACION);
      },
    );

    return () => {
      unsubObras();
      unsubEmpleados();
      unsubAsistencias();
      unsubTickets();
      unsubActivos();
      unsubGastos();
      unsubAvances();
      unsubSolicitudes();
      unsubCatalogos();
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

  const pendingGastosCount = useMemo(
    () => gastos.filter((g) => g.estado === 'Pendiente').length,
    [gastos],
  );

  const pendingSolicitudesCount = useMemo(
    () => solicitudes.filter((s) => s.estado === 'PENDIENTE').length,
    [solicitudes],
  );

  if (!authReady) {
    return (
      <div className="login-shell">
        <div className="skeleton-shell" aria-label="Cargando">
          <div className="skeleton-line skeleton-line-lg" />
          <div className="skeleton-line skeleton-line-md" />
          <div className="skeleton-line skeleton-line-sm" />
        </div>
      </div>
    );
  }

  if (!user) {
    return <LoginView themeMode={themeMode} onToggleTheme={toggleTheme} />;
  }

  const selectTab = (tab: WebTab) => {
    if (tab === 'sprints' && user.role !== 'dev') return;
    setActiveTab(tab);
    setMobileMenuOpen(false);
  };

  const currentTitle = TAB_TITLE[activeTab];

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
          <div className="nav-group-label">Módulos</div>
          <button
            type="button"
            className={`nav-item ${activeTab === 'hub' ? 'active' : ''}`}
            onClick={() => selectTab('hub')}
          >
            <LayoutGrid size={18} aria-hidden="true" />
            <span>Inicio (Index)</span>
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'obras' ? 'active' : ''}`}
            onClick={() => selectTab('obras')}
          >
            <MapPin size={18} aria-hidden="true" />
            <span>Obra y Geocerca</span>
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'aprobaciones' ? 'active' : ''}`}
            onClick={() => selectTab('aprobaciones')}
          >
            <CheckCircle2 size={18} aria-hidden="true" />
            <span>Aprobaciones</span>
            {pendingSolicitudesCount > 0 && (
              <span className="nav-badge">{pendingSolicitudesCount}</span>
            )}
          </button>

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
            className={`nav-item ${activeTab === 'rh' ? 'active' : ''}`}
            onClick={() => selectTab('rh')}
          >
            <Users size={18} aria-hidden="true" />
            <span>Recursos Humanos</span>
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'activos' ? 'active' : ''}`}
            onClick={() => selectTab('activos')}
          >
            <Truck size={18} aria-hidden="true" />
            <span>Activos y Maquinaria</span>
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'gastos' ? 'active' : ''}`}
            onClick={() => selectTab('gastos')}
          >
            <Receipt size={18} aria-hidden="true" />
            <span>Gastos y Tickets</span>
            {pendingGastosCount > 0 && <span className="nav-badge">{pendingGastosCount}</span>}
          </button>

          <button
            type="button"
            className={`nav-item ${activeTab === 'avances' ? 'active' : ''}`}
            onClick={() => selectTab('avances')}
          >
            <Construction size={18} aria-hidden="true" />
            <span>Avances de Obra</span>
          </button>

          <div className="nav-group-label nav-group-spaced">Soporte</div>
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
              <button
                type="button"
                className={`nav-item ${activeTab === 'emulator' ? 'active' : ''}`}
                onClick={() => selectTab('emulator')}
              >
                <Smartphone size={18} aria-hidden="true" />
                <span>Emulador Android</span>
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
              <h2>{currentTitle}</h2>
            </div>
          </div>

          <div className="topbar-right">
            <button
              type="button"
              className="theme-toggle-btn"
              onClick={toggleTheme}
              aria-label="Cambiar tema visual"
            >
              {themeMode === 'dark' ? (
                <>
                  <Moon size={14} aria-hidden="true" /> Dusk
                </>
              ) : (
                <>
                  <Sun size={14} aria-hidden="true" /> Cosmic Light
                </>
              )}
            </button>
          </div>
        </header>

        <main className="content-container">
          {activeTab === 'hub' ? (
            <AdminHubView
              user={user}
              obras={obras}
              empleados={empleados}
              totalAsistencias={asistencias.length}
              activos={activos}
              gastos={gastos}
              avances={avances}
              pendingSolicitudes={pendingSolicitudesCount}
              openTickets={openTicketCount}
              onNavigate={selectTab}
            />
          ) : activeTab === 'obras' ? (
            <ObrasGeofenceView user={user} obras={obras} catalogos={catalogos} />
          ) : activeTab === 'aprobaciones' ? (
            <AprobacionesView
              user={user}
              solicitudes={solicitudes}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'analytics' ? (
            <AnalyticsDashboard
              user={user}
              obras={obras}
              empleados={empleados}
              enrichedAsistencias={enrichedAsistencias}
            />
          ) : activeTab === 'rh' ? (
            <RhModuleView
              user={user}
              empleados={empleados}
              obras={obras}
              catalogos={catalogos}
            />
          ) : activeTab === 'activos' ? (
            <ActivosModuleView
              activos={activos}
              obras={obras}
              empleados={empleados}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'gastos' ? (
            <GastosModuleView
              gastos={gastos}
              obras={obras}
              empleados={empleados}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'avances' ? (
            <AvancesModuleView
              user={user}
              avances={avances}
              obras={obras}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'sprints' && user.role === 'dev' ? (
            <SprintsStudio user={user} />
          ) : activeTab === 'emulator' && user.role === 'dev' ? (
            <AndroidEmulatorView />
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
