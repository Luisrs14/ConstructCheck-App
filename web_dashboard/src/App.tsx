import { useEffect, useMemo, useRef, useState } from 'react';
import { onAuthStateChanged, signOut } from 'firebase/auth';
import {
  collection,
  doc,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';
import {
  AlertTriangle,
  BarChart3,
  Bell,
  Building2,
  CheckCircle2,
  ChevronDown,
  Clock,
  CreditCard,
  DollarSign,
  FolderKanban,
  HardHat,
  LayoutGrid,
  LogOut,
  MapPin,
  Menu,
  MessageSquare,
  Moon,
  PanelLeftClose,
  PanelLeftOpen,
  Receipt,
  Search,
  Send,
  ShieldCheck,
  SlidersHorizontal,
  Smartphone,
  Sun,
  Truck,
  Users,
  WifiOff,
  Wrench,
  X,
} from 'lucide-react';
import { auth, db, DEFAULT_COMPANY_ID, resolveWebRole } from './firebase';
import {
  computeAvanceAutoProgress,
  DEFAULT_CATALOGOS_OPERACION,
  DEFAULT_CONFIG_NOTIFICACIONES,
  type Activo,
  type AlertaAdmin,
  type Asistencia,
  type AvanceObra,
  type BitacoraActivoItem,
  type BitacoraSubtareaItem,
  type CatalogosOperacion,
  type CompanyLicense,
  type ConfigNotificaciones,
  type DevTicket,
  type Empleado,
  type EventualidadNota,
  type GastoTicket,
  type MedicionCombustible,
  type Obra,
  type SolicitudCambio,
  type SolicitudTiempoExtra,
  type SubtareaAvance,
  type TicketComment,
  type TurnoCatalogo,
  type WebUser,
} from './types';
import {
  buildEventualidadesGrupos,
  enrichAsistencias,
  type EventualidadItem,
} from './utils/analytics';
import { LoginView } from './components/LoginView';
import { AnalyticsDashboard } from './components/AnalyticsDashboard';
import { AndroidEmulatorView } from './components/AndroidEmulatorView';
import { AprobacionesView } from './components/AprobacionesView';
import { DevPortal } from './components/DevPortal';
import {
  AccountLegalModal,
  hasStoredConsent,
  MandatoryWebConsentModal,
  PublicLegalPage,
} from './components/LegalComplianceModal';
import { LicenseSubscriptionView } from './components/LicenseSubscriptionView';
import { NominasView } from './components/NominasView';
import { ObrasGeofenceView } from './components/ObrasGeofenceView';
import { SprintsStudio } from './components/SprintsStudio';
import { TestSimulatorControls } from './components/TestSimulatorControls';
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

const DEFAULT_COMPANY_LICENSE: CompanyLicense = {
  companyId: DEFAULT_COMPANY_ID,
  nombre: 'ConstructCheck Enterprise',
  licensePlan: 'pro',
  licenseStatus: 'active',
  isActive: true,
  maxEmployees: 150,
  expirationDate: new Date(Date.now() + 365 * 24 * 60 * 60 * 1000),
  basePriceMxn: 2490,
  ivaRate: 0.16,
};

const TAB_TITLE: Record<WebTab, string> = {
  hub: 'Inicio',
  obras: 'Obra',
  aprobaciones: 'Aprobaciones',
  analytics: 'Reportes',
  nominas: 'Nóminas',
  rh: 'Recursos Humanos',
  activos: 'Activos y Maquinaria',
  gastos: 'Gastos y Tickets',
  avances: 'Obra',
  licencia: 'Licencia B2B',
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
  const [sidebarCollapsed, setSidebarCollapsed] = useState<boolean>(() => {
    try {
      return localStorage.getItem('cc_sidebar_collapsed') === '1';
    } catch {
      return false;
    }
  });
  const [navSearch, setNavSearch] = useState('');
  const navSearchInputRef = useRef<HTMLInputElement | null>(null);
  const [isOnline, setIsOnline] = useState<boolean>(() =>
    typeof navigator !== 'undefined' ? navigator.onLine : true,
  );
  const [publicLegalPage, setPublicLegalPage] = useState<'privacidad' | 'terminos' | null>(() => {
    const path = window.location.pathname.toLowerCase();
    if (path.startsWith('/privacidad')) return 'privacidad';
    if (path.startsWith('/terminos')) return 'terminos';
    return null;
  });
  const [legalAccepted, setLegalAccepted] = useState(true);
  const [accountLegalOpen, setAccountLegalOpen] = useState(false);
  const [companyLicense, setCompanyLicense] = useState<CompanyLicense>(DEFAULT_COMPANY_LICENSE);

  useEffect(() => {
    if (!user) {
      setLegalAccepted(true);
      return;
    }
    setLegalAccepted(hasStoredConsent(user.uid));
  }, [user]);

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

  useEffect(() => {
    try {
      localStorage.setItem('cc_sidebar_collapsed', sidebarCollapsed ? '1' : '0');
    } catch {
      // Ignore storage errors
    }
  }, [sidebarCollapsed]);

  useEffect(() => {
    const goOnline = () => setIsOnline(true);
    const goOffline = () => setIsOnline(false);
    window.addEventListener('online', goOnline);
    window.addEventListener('offline', goOffline);
    return () => {
      window.removeEventListener('online', goOnline);
      window.removeEventListener('offline', goOffline);
    };
  }, []);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key !== '/' || e.metaKey || e.ctrlKey || e.altKey) return;
      const target = e.target as HTMLElement | null;
      if (
        target &&
        (target.tagName === 'INPUT' ||
          target.tagName === 'TEXTAREA' ||
          target.tagName === 'SELECT' ||
          target.isContentEditable)
      ) {
        return;
      }
      e.preventDefault();
      if (sidebarCollapsed) {
        setSidebarCollapsed(false);
        window.setTimeout(() => navSearchInputRef.current?.focus(), 60);
      } else {
        navSearchInputRef.current?.focus();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [sidebarCollapsed]);

  const [obras, setObras] = useState<Obra[]>([]);
  const [selectedObraId, setSelectedObraId] = useState<string>('obra_01');
  const [obraSubTab, setObraSubTab] = useState<'avances' | 'geocerca'>('avances');
  const [obraChatOpen, setObraChatOpen] = useState(false);
  const [obraChatCount, setObraChatCount] = useState(0);
  const [empleados, setEmpleados] = useState<Empleado[]>([]);
  const [asistencias, setAsistencias] = useState<Asistencia[]>([]);
  const [tickets, setTickets] = useState<DevTicket[]>([]);
  const [activos, setActivos] = useState<Activo[]>([]);
  const [gastos, setGastos] = useState<GastoTicket[]>([]);
  const [avances, setAvances] = useState<AvanceObra[]>([]);
  const [solicitudes, setSolicitudes] = useState<SolicitudCambio[]>([]);
  const [alertas, setAlertas] = useState<AlertaAdmin[]>([]);
  const [eventualidadNotas, setEventualidadNotas] = useState<Record<string, EventualidadNota>>({});
  const [solicitudesTiempoExtra, setSolicitudesTiempoExtra] = useState<SolicitudTiempoExtra[]>([]);
  const [commentDrafts, setCommentDrafts] = useState<Record<string, string>>({});
  const [savingNoteId, setSavingNoteId] = useState<string | null>(null);
  const [alertsOpen, setAlertsOpen] = useState(false);
  const alertsWrapRef = useRef<HTMLDivElement | null>(null);
  const [notifTab, setNotifTab] = useState<'eventualidades' | 'activos' | 'config'>('eventualidades');
  const [eventMode, setEventMode] = useState<'day' | 'week'>('day');
  const [configNotif, setConfigNotif] = useState<ConfigNotificaciones>(
    DEFAULT_CONFIG_NOTIFICACIONES,
  );
  const [savingNotifConfig, setSavingNotifConfig] = useState(false);
  const [notifConfigSavedMsg, setNotifConfigSavedMsg] = useState<string | null>(null);
  const [browserNotifPerm, setBrowserNotifPerm] = useState<string>(() =>
    typeof Notification !== 'undefined' ? Notification.permission : 'unsupported',
  );
  const prevUnreadCountRef = useRef<number>(-1);
  const [catalogos, setCatalogos] = useState<CatalogosOperacion>(DEFAULT_CATALOGOS_OPERACION);
  const [modulesPermissionMissing, setModulesPermissionMissing] = useState(false);

  // Close Notifications popover on outside click OR Escape key
  useEffect(() => {
    if (!alertsOpen) return;
    const handlePointerDown = (e: MouseEvent) => {
      if (alertsWrapRef.current && !alertsWrapRef.current.contains(e.target as Node)) {
        setAlertsOpen(false);
      }
    };
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setAlertsOpen(false);
      }
    };
    document.addEventListener('mousedown', handlePointerDown);
    window.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('mousedown', handlePointerDown);
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [alertsOpen]);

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
          toleranciaAntesMinutos:
            typeof data.toleranciaAntesMinutos === 'number'
              ? data.toleranciaAntesMinutos
              : 15,
          toleranciaDespuesMinutos:
            typeof data.toleranciaDespuesMinutos === 'number'
              ? data.toleranciaDespuesMinutos
              : 10,
        };
      });
      setObras(list);
      setSelectedObraId((prev) =>
        list.some((o) => o.id === prev) ? prev : (list[0]?.id ?? 'obra_01'),
      );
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
            salarioDiario:
              typeof data.salarioDiario === 'number' ? data.salarioDiario : undefined,
            pagoSemanal:
              typeof data.pagoSemanal === 'number' ? data.pagoSemanal : undefined,
            diasLaborablesSemana:
              typeof data.diasLaborablesSemana === 'number'
                ? data.diasLaborablesSemana
                : 6,
            puedeRegistrarGastos: Boolean(data.puedeRegistrarGastos ?? false),
            dispositivoVinculadoId:
              typeof data.dispositivoVinculadoId === 'string' &&
              data.dispositivoVinculadoId.trim().length > 0
                ? data.dispositivoVinculadoId
                : undefined,
            dispositivoVinculadoNombre:
              typeof data.dispositivoVinculadoNombre === 'string'
                ? data.dispositivoVinculadoNombre
                : undefined,
            dispositivoVinculadoFecha: data.dispositivoVinculadoFecha
              ? parseFirestoreDate(data.dispositivoVinculadoFecha)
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
            fotoEvidenciaBase64:
              typeof data.fotoEvidenciaBase64 === 'string'
                ? data.fotoEvidenciaBase64
                : undefined,
            origenDispositivo: data.origenDispositivo === 'PERSONAL' ? 'PERSONAL' : 'KIOSCO',
            esTiempoExtra: Boolean(data.esTiempoExtra ?? false),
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
            const rawFuel = Array.isArray(data.historialCombustible)
              ? data.historialCombustible
              : [];
            const historialCombustible: MedicionCombustible[] = rawFuel
              .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object'))
              .map((m, idx) => ({
                id: String(m.id ?? `med_${idx}`),
                fechaIso: String(m.fechaIso ?? new Date().toISOString()),
                empleadoId: typeof m.empleadoId === 'string' ? m.empleadoId : undefined,
                empleadoNombre: String(m.empleadoNombre ?? 'Sin asignar'),
                nivelAnteriorPct: Number(m.nivelAnteriorPct ?? 100),
                nivelNuevoPct: Number(m.nivelNuevoPct ?? 100),
                kmAnterior: Number(m.kmAnterior ?? 0),
                kmNuevo: Number(m.kmNuevo ?? 0),
                consumoPorcentaje: Number(m.consumoPorcentaje ?? 0),
                litrosEstimados: Number(m.litrosEstimados ?? 0),
                anomalia: Boolean(m.anomalia ?? false),
                motivoAnomalia:
                  typeof m.motivoAnomalia === 'string' ? m.motivoAnomalia : undefined,
              }));
            const rawHist = Array.isArray(data.historial) ? data.historial : [];
            const historial: BitacoraActivoItem[] = rawHist
              .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object'))
              .map((h, idx) => ({
                id: String(h.id ?? `ev_${idx}`),
                tipo: String(h.tipo ?? 'Nota'),
                descripcion: String(h.descripcion ?? ''),
                kilometraje: typeof h.kilometraje === 'number' ? h.kilometraje : undefined,
                costo: typeof h.costo === 'number' ? h.costo : undefined,
                fechaIso: String(h.fechaIso ?? new Date().toISOString()),
              }));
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
              nivelTanquePorcentaje:
                typeof data.nivelTanquePorcentaje === 'number'
                  ? data.nivelTanquePorcentaje
                  : 100,
              capacidadTanqueLitros:
                typeof data.capacidadTanqueLitros === 'number'
                  ? data.capacidadTanqueLitros
                  : 65,
              consumoEsperadoPor100Km:
                typeof data.consumoEsperadoPor100Km === 'number'
                  ? data.consumoEsperadoPor100Km
                  : 14,
              ultimoConsumoPorcentaje:
                typeof data.ultimoConsumoPorcentaje === 'number'
                  ? data.ultimoConsumoPorcentaje
                  : 0,
              alertaAnomalia: Boolean(data.alertaAnomalia ?? false),
              motivoAnomalia:
                typeof data.motivoAnomalia === 'string' ? data.motivoAnomalia : undefined,
              ultimaMedicionFecha: data.ultimaMedicionFecha
                ? parseFirestoreDate(data.ultimaMedicionFecha)
                : undefined,
              historial,
              historialCombustible,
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
            activoId: typeof data.activoId === 'string' ? data.activoId : undefined,
            activoNombre: typeof data.activoNombre === 'string' ? data.activoNombre : undefined,
            tipoGasto:
              data.tipoGasto === 'PETICION_DINERO' ? 'PETICION_DINERO' : 'TICKET_COMPRA',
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
          const rawSubs = Array.isArray(data.subtareas) ? data.subtareas : [];
          const subtareas: SubtareaAvance[] = rawSubs
            .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object'))
            .map((s, idx) => {
              const rawSt = String(s.estado ?? 'pendiente').toLowerCase();
              const estadoSub: SubtareaAvance['estado'] =
                rawSt === 'en_curso' ||
                rawSt === 'evidencia_enviada' ||
                rawSt === 'validada' ||
                rawSt === 'rechazada'
                  ? rawSt
                  : 'pendiente';
              const rawBit = Array.isArray(s.bitacora) ? s.bitacora : [];
              const bitacora: BitacoraSubtareaItem[] = rawBit
                .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object'))
                .map((b, bIdx) => {
                  const rawTipo = String(b.tipo ?? 'AVANCE').toUpperCase();
                  const tipo: BitacoraSubtareaItem['tipo'] =
                    rawTipo === 'TERMINACION' ||
                    rawTipo === 'COMENTARIO' ||
                    rawTipo === 'VALIDACION' ||
                    rawTipo === 'CORRECCION'
                      ? rawTipo
                      : 'AVANCE';
                  return {
                    id: String(b.id ?? `bit_${bIdx}`),
                    fecha: b.fecha ? parseFirestoreDate(b.fecha) : new Date(),
                    autorRol: String(b.autorRol ?? 'SUPERVISOR').toUpperCase() === 'ADMIN'
                      ? 'ADMIN'
                      : 'SUPERVISOR',
                    autorNombre: String(b.autorNombre ?? 'Supervisor'),
                    tipo,
                    nota: String(b.nota ?? ''),
                    fotoBase64:
                      typeof b.fotoBase64 === 'string' && b.fotoBase64.length > 0
                        ? b.fotoBase64
                        : undefined,
                  };
                });
              return {
                id: String(s.id ?? `sub_${idx}`),
                titulo: String(s.titulo ?? `Línea ${idx + 1}`),
                fechaLimite: s.fechaLimite
                  ? parseFirestoreDate(s.fechaLimite)
                  : new Date(Date.now() + 3 * 86400000),
                estado: estadoSub,
                evidenciaFotoBase64:
                  typeof s.evidenciaFotoBase64 === 'string'
                    ? s.evidenciaFotoBase64
                    : undefined,
                evidenciaNota:
                  typeof s.evidenciaNota === 'string' ? s.evidenciaNota : undefined,
                enviadoPor:
                  typeof s.enviadoPor === 'string' ? s.enviadoPor : undefined,
                fechaEvidencia: s.fechaEvidencia
                  ? parseFirestoreDate(s.fechaEvidencia)
                  : undefined,
                notaAdmin:
                  typeof s.notaAdmin === 'string' ? s.notaAdmin : undefined,
                fechaValidacion: s.fechaValidacion
                  ? parseFirestoreDate(s.fechaValidacion)
                  : undefined,
                bitacora,
              };
            });

          const auto =
            subtareas.length > 0 ? computeAvanceAutoProgress(subtareas) : null;
          const pct = auto ? auto.porcentajeReal : Number(data.porcentajeReal ?? 0);
          const rawEstado = typeof data.estado === 'string' ? data.estado : '';
          const estado: AvanceObra['estado'] =
            auto?.estado ??
            (rawEstado === 'pendiente' || rawEstado === 'en_curso' || rawEstado === 'completado'
              ? rawEstado
              : pct >= 100
                ? 'completado'
                : pct > 0
                  ? 'en_curso'
                  : 'pendiente');
          return {
            id: d.id,
            obraId: String(data.obraId ?? 'obra_01'),
            titulo: String(data.titulo ?? 'Meta de obra'),
            fasePlaneacion: String(data.fasePlaneacion ?? 'Estructura'),
            periodo: String(data.periodo ?? 'Semanal'),
            porcentajeReal: pct,
            porcentajePlaneado: Number(data.porcentajePlaneado ?? 100),
            descripcion: String(data.descripcion ?? ''),
            reportadoPor: String(data.reportadoPor ?? 'Administración'),
            fotoBase64: typeof data.fotoBase64 === 'string' ? data.fotoBase64 : undefined,
            estado,
            fecha: parseFirestoreDate(data.fecha),
            fechaLimite: data.fechaLimite ? parseFirestoreDate(data.fechaLimite) : undefined,
            subtareas,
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

    const unsubAlertas = onSnapshot(
      collection(db, 'alertas_admin'),
      (snap) => {
        const list: AlertaAdmin[] = snap.docs
          .map((d) => {
            const data = d.data();
            return {
              id: d.id,
              tipo: String(data.tipo ?? 'COMBUSTIBLE_ANOMALO'),
              titulo: String(data.titulo ?? 'Alerta operativa'),
              mensaje: String(data.mensaje ?? ''),
              severidad: String(data.severidad ?? 'alta'),
              activoId: typeof data.activoId === 'string' ? data.activoId : undefined,
              activoNombre:
                typeof data.activoNombre === 'string' ? data.activoNombre : undefined,
              empleadoId:
                typeof data.empleadoId === 'string' ? data.empleadoId : undefined,
              empleadoNombre:
                typeof data.empleadoNombre === 'string' ? data.empleadoNombre : undefined,
              obraId: typeof data.obraId === 'string' ? data.obraId : undefined,
              leida: Boolean(data.leida ?? false),
              fecha: parseFirestoreDate(data.fecha),
              resueltaPor:
                typeof data.resueltaPor === 'string' ? data.resueltaPor : undefined,
              fechaResolucion: data.fechaResolucion
                ? parseFirestoreDate(data.fechaResolucion)
                : undefined,
            };
          })
          .sort((a, b) => b.fecha.getTime() - a.fecha.getTime());
        setAlertas(list);
      },
      () => {
        setAlertas([]);
      },
    );

    const unsubConfigNotif = onSnapshot(
      doc(db, 'config_notificaciones', 'admin'),
      (snap) => {
        if (!snap.exists()) {
          setConfigNotif(DEFAULT_CONFIG_NOTIFICACIONES);
          return;
        }
        const data = snap.data();
        const freq = String(data.frecuencia ?? 'DIARIA');
        setConfigNotif({
          frecuencia:
            freq === 'INMEDIATA' ||
            freq === 'DIARIA' ||
            freq === 'SEMANAL' ||
            freq === 'DESACTIVADA'
              ? freq
              : 'DIARIA',
          horaResumen: String(data.horaResumen ?? '19:00'),
          diaResumenSemanal: String(data.diaResumenSemanal ?? 'Viernes'),
          incluirRetardos: Boolean(data.incluirRetardos ?? true),
          incluirFaltasSalida: Boolean(data.incluirFaltasSalida ?? true),
          incluirAuditorias60s: Boolean(data.incluirAuditorias60s ?? true),
          incluirAnomaliasCombustible: Boolean(data.incluirAnomaliasCombustible ?? true),
          pushHabilitado: Boolean(data.pushHabilitado ?? true),
        });
      },
      () => {
        setConfigNotif(DEFAULT_CONFIG_NOTIFICACIONES);
      },
    );

    const unsubEventNotas = onSnapshot(
      collection(db, 'eventualidades_notas'),
      (snap) => {
        const map: Record<string, EventualidadNota> = {};
        for (const d of snap.docs) {
          const data = d.data();
          const id = String(data.eventualidadId ?? d.id);
          map[id] = {
            eventualidadId: id,
            empleadoId: typeof data.empleadoId === 'string' ? data.empleadoId : undefined,
            empleadoNombre:
              typeof data.empleadoNombre === 'string' ? data.empleadoNombre : undefined,
            obraId: typeof data.obraId === 'string' ? data.obraId : undefined,
            tipo: typeof data.tipo === 'string' ? data.tipo : undefined,
            fechaIso: typeof data.fechaIso === 'string' ? data.fechaIso : undefined,
            comentarioSupervisor:
              typeof data.comentarioSupervisor === 'string'
                ? data.comentarioSupervisor
                : undefined,
            comentarioAdmin:
              typeof data.comentarioAdmin === 'string' ? data.comentarioAdmin : undefined,
            descartada: Boolean(data.descartada ?? false),
            actualizadoPor:
              typeof data.actualizadoPor === 'string' ? data.actualizadoPor : undefined,
            actualizadoEn: parseFirestoreDate(data.actualizadoEn),
          };
        }
        setEventualidadNotas(map);
      },
      () => {
        setEventualidadNotas({});
      },
    );

    const unsubTiempoExtra = onSnapshot(
      collection(db, 'solicitudes_tiempo_extra'),
      (snap) => {
        const list: SolicitudTiempoExtra[] = snap.docs
          .map((d) => {
            const data = d.data();
            const rawEst = String(data.estado ?? 'PENDIENTE_SUPERVISOR');
            const estado: SolicitudTiempoExtra['estado'] =
              rawEst === 'APROBADO' ||
              rawEst === 'RECHAZADO' ||
              rawEst === 'PENDIENTE_ADMIN'
                ? rawEst
                : 'PENDIENTE_SUPERVISOR';
            const origen: SolicitudTiempoExtra['origen'] =
              data.origen === 'EXPLICITO' ? 'EXPLICITO' : 'DETECTADO_SALIDA_TARDIA';
            const destinatarioComentarioAdmin: SolicitudTiempoExtra['destinatarioComentarioAdmin'] =
              data.destinatarioComentarioAdmin === 'TRABAJADOR'
                ? 'TRABAJADOR'
                : data.destinatarioComentarioAdmin === 'SUPERVISOR'
                  ? 'SUPERVISOR'
                  : undefined;
            return {
              id: d.id,
              empleadoId: String(data.empleadoId ?? ''),
              empleadoNombre: String(data.empleadoNombre ?? 'Trabajador'),
              obraId: String(data.obraId ?? 'obra_01'),
              fechaClave: String(data.fechaClave ?? ''),
              horasExtra: Number(data.horasExtra ?? 0),
              origen,
              estado,
              comentarioSupervisor:
                typeof data.comentarioSupervisor === 'string'
                  ? data.comentarioSupervisor
                  : undefined,
              comentarioAdmin:
                typeof data.comentarioAdmin === 'string' ? data.comentarioAdmin : undefined,
              destinatarioComentarioAdmin,
              revisadoPorSupervisor:
                typeof data.revisadoPorSupervisor === 'string'
                  ? data.revisadoPorSupervisor
                  : undefined,
              resueltoPorAdmin:
                typeof data.resueltoPorAdmin === 'string' ? data.resueltoPorAdmin : undefined,
              horaSalidaEsperada:
                typeof data.horaSalidaEsperada === 'string'
                  ? data.horaSalidaEsperada
                  : undefined,
              horaSalidaReal:
                typeof data.horaSalidaReal === 'string' ? data.horaSalidaReal : undefined,
              asistenciaId:
                typeof data.asistenciaId === 'string' ? data.asistenciaId : undefined,
              creadoEn: parseFirestoreDate(data.creadoEn),
              actualizadoEn: parseFirestoreDate(data.actualizadoEn),
            };
          })
          .sort((a, b) => b.creadoEn.getTime() - a.creadoEn.getTime());
        setSolicitudesTiempoExtra(list);
      },
      () => {
        setSolicitudesTiempoExtra([]);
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

    const unsubLicense = onSnapshot(
      doc(db, 'companies', DEFAULT_COMPANY_ID),
      (snap) => {
        if (!snap.exists()) {
          setCompanyLicense(DEFAULT_COMPANY_LICENSE);
          return;
        }
        const data = snap.data();
        const rawPlan = String(data.licensePlan ?? 'pro').toLowerCase();
        const plan: CompanyLicense['licensePlan'] =
          rawPlan === 'starter' || rawPlan === 'enterprise' ? rawPlan : 'pro';
        const rawStatus = String(data.licenseStatus ?? 'active').toLowerCase();
        const status: CompanyLicense['licenseStatus'] =
          rawStatus === 'trial' || rawStatus === 'suspended' || rawStatus === 'expired'
            ? rawStatus
            : 'active';
        setCompanyLicense({
          companyId: snap.id,
          nombre: String(data.nombre ?? 'ConstructCheck Enterprise'),
          licensePlan: plan,
          licenseStatus: status,
          isActive: data.isActive !== false && status !== 'suspended' && status !== 'expired',
          maxEmployees: Math.max(1, Number(data.maxEmployees ?? 150) || 150),
          expirationDate: data.expirationDate
            ? parseFirestoreDate(data.expirationDate)
            : DEFAULT_COMPANY_LICENSE.expirationDate,
          basePriceMxn: Number(data.basePriceMxn ?? 2490) || 2490,
          ivaRate: Number(data.ivaRate ?? 0.16) || 0.16,
        });
      },
      () => {
        setCompanyLicense(DEFAULT_COMPANY_LICENSE);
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
      unsubAlertas();
      unsubConfigNotif();
      unsubEventNotas();
      unsubTiempoExtra();
      unsubCatalogos();
      unsubLicense();
    };
  }, [user]);

  const enrichedAsistencias = useMemo(
    () => enrichAsistencias(asistencias, empleados, obras),
    [asistencias, empleados, obras],
  );

  const eventualidadesGrupos = useMemo(() => {
    const raw = buildEventualidadesGrupos(enrichedAsistencias, eventMode);
    return raw
      .map((g) => {
        const visibleItems = g.items.filter((ev) => !eventualidadNotas[ev.id]?.descartada);
        return {
          ...g,
          items: visibleItems,
          retardos: visibleItems.filter((i) => i.tipo === 'RETARDO').length,
          anticipados: visibleItems.filter((i) => i.tipo === 'ANTICIPADO').length,
          sinCheckout: visibleItems.filter((i) => i.tipo === 'SIN_CHECKOUT').length,
          auditorias: visibleItems.filter((i) => i.tipo === 'AUDITORIA_60S').length,
        };
      })
      .filter((g) => g.items.length > 0);
  }, [enrichedAsistencias, eventMode, eventualidadNotas]);

  const totalEventualidadesRecientes = useMemo(
    () =>
      eventualidadesGrupos.slice(0, 1).reduce((acc, g) => acc + g.items.length, 0),
    [eventualidadesGrupos],
  );

  const pendingTiempoExtraCount = useMemo(
    () =>
      solicitudesTiempoExtra.filter(
        (s) => s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN',
      ).length,
    [solicitudesTiempoExtra],
  );

  const handleDismissEventualidad = async (ev: EventualidadItem) => {
    setEventualidadNotas((prev) => ({
      ...prev,
      [ev.id]: {
        ...(prev[ev.id] ?? { eventualidadId: ev.id, actualizadoEn: new Date() }),
        descartada: true,
        actualizadoEn: new Date(),
      },
    }));
    try {
      await setDoc(
        doc(db, 'eventualidades_notas', ev.id),
        {
          eventualidadId: ev.id,
          empleadoNombre: ev.empleadoNombre,
          tipo: ev.tipo,
          fechaIso: ev.fecha.toISOString(),
          descartada: true,
          actualizadoPor: user?.displayName ?? 'Administrador',
          actualizadoEn: Timestamp.now(),
        },
        { merge: true },
      );
    } catch {
      // Ignore transient permission error
    }
  };

  const handleSaveEventualidadComment = async (ev: EventualidadItem) => {
    const text = (commentDrafts[ev.id] ?? '').trim();
    if (!text) return;
    setSavingNoteId(ev.id);
    try {
      await setDoc(
        doc(db, 'eventualidades_notas', ev.id),
        {
          eventualidadId: ev.id,
          empleadoNombre: ev.empleadoNombre,
          tipo: ev.tipo,
          fechaIso: ev.fecha.toISOString(),
          comentarioAdmin: text,
          actualizadoPor: user?.displayName ?? 'Administrador',
          actualizadoEn: Timestamp.now(),
        },
        { merge: true },
      );
      setCommentDrafts((prev) => ({ ...prev, [ev.id]: '' }));
    } catch {
      // Ignore transient error
    } finally {
      setSavingNoteId(null);
    }
  };

  const openTicketCount = useMemo(
    () => tickets.filter((t) => t.estado !== 'Resuelto').length,
    [tickets],
  );

  const pendingGastosCount = useMemo(
    () => gastos.filter((g) => g.estado === 'Pendiente').length,
    [gastos],
  );

  const pendingSolicitudesCount = useMemo(() => {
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
    return cCambios + cOt + cGastos + cRetardos;
  }, [solicitudes, solicitudesTiempoExtra, gastos, enrichedAsistencias, eventualidadNotas]);

  const unreadAlertsCount = useMemo(
    () => alertas.filter((a) => !a.leida).length,
    [alertas],
  );

  // Fire live browser push notification when immediate mode is active and a new alert arrives
  useEffect(() => {
    if (prevUnreadCountRef.current < 0) {
      prevUnreadCountRef.current = unreadAlertsCount;
      return;
    }
    if (
      unreadAlertsCount > prevUnreadCountRef.current &&
      configNotif.pushHabilitado &&
      configNotif.frecuencia === 'INMEDIATA' &&
      typeof Notification !== 'undefined' &&
      Notification.permission === 'granted'
    ) {
      const latest = alertas.find((a) => !a.leida);
      if (latest) {
        try {
          new Notification(`ConstructCheck · ${latest.titulo}`, {
            body: latest.mensaje,
          });
        } catch {
          // Ignore browser notification restrictions
        }
      }
    }
    prevUnreadCountRef.current = unreadAlertsCount;
  }, [unreadAlertsCount, alertas, configNotif]);

  const handleSaveConfigNotif = async (next: ConfigNotificaciones) => {
    setConfigNotif(next);
    setSavingNotifConfig(true);
    setNotifConfigSavedMsg(null);
    try {
      await setDoc(
        doc(db, 'config_notificaciones', 'admin'),
        {
          ...next,
          actualizadoPor: user?.displayName ?? 'Administrador',
          actualizadoEn: Timestamp.now(),
        },
        { merge: true },
      );
      setNotifConfigSavedMsg('Preferencias guardadas');
      window.setTimeout(() => setNotifConfigSavedMsg(null), 2400);
    } catch {
      setNotifConfigSavedMsg('Sin permisos para guardar');
    } finally {
      setSavingNotifConfig(false);
    }
  };

  const handleRequestBrowserPush = async () => {
    if (typeof Notification === 'undefined') return;
    try {
      const perm = await Notification.requestPermission();
      setBrowserNotifPerm(perm);
      if (perm === 'granted') {
        new Notification('ConstructCheck', {
          body: 'Notificaciones del navegador activadas correctamente.',
        });
      }
    } catch {
      // Ignore permission errors
    }
  };

  const markAlertRead = async (alertaId: string) => {
    try {
      await updateDoc(doc(db, 'alertas_admin', alertaId), {
        leida: true,
        resueltaPor: user?.displayName ?? 'Administrador',
        fechaResolucion: Timestamp.now(),
      });
    } catch {
      // Ignore transient permission error
    }
  };

  if (publicLegalPage) {
    return (
      <PublicLegalPage
        mode={publicLegalPage}
        onBackToLogin={() => {
          setPublicLegalPage(null);
          window.history.replaceState({}, '', '/');
        }}
      />
    );
  }

  if (!authReady) {
    return (
      <div className="app-skeleton-layout" aria-label="Cargando espacio de trabajo">
        <div className="app-skeleton-sidebar">
          <div className="skeleton-line skeleton-line-md" />
          <div className="skeleton-line skeleton-line-lg" style={{ height: 34, marginTop: 14 }} />
          <div className="skeleton-line skeleton-line-lg" style={{ marginTop: 16 }} />
          <div className="skeleton-line skeleton-line-lg" />
          <div className="skeleton-line skeleton-line-md" />
          <div className="skeleton-line skeleton-line-lg" />
        </div>
        <div className="app-skeleton-main">
          <div className="app-skeleton-topbar">
            <div className="skeleton-line" style={{ width: 160, height: 22 }} />
            <div className="skeleton-line" style={{ width: 110, height: 32 }} />
          </div>
          <div className="app-skeleton-hero">
            <div className="app-skeleton-card" style={{ minHeight: 190 }}>
              <div className="skeleton-line skeleton-line-sm" />
              <div className="skeleton-line skeleton-line-md" style={{ height: 24, marginTop: 8 }} />
              <div className="skeleton-line skeleton-line-lg" style={{ height: 42, marginTop: 16 }} />
              <div className="skeleton-line skeleton-line-lg" style={{ height: 42, marginTop: 10 }} />
            </div>
            <div className="app-skeleton-card" style={{ minHeight: 190 }}>
              <div className="skeleton-line skeleton-line-sm" />
              <div className="skeleton-line skeleton-line-md" style={{ height: 22, marginTop: 8 }} />
              <div className="skeleton-line skeleton-line-lg" style={{ height: 40, marginTop: 'auto' }} />
            </div>
          </div>
        </div>
      </div>
    );
  }

  if (!user) {
    return (
      <LoginView
        themeMode={themeMode}
        onToggleTheme={toggleTheme}
        onOpenLegal={(page) => {
          setPublicLegalPage(page);
          window.history.pushState({}, '', `/${page}`);
        }}
      />
    );
  }

  const selectTab = (tab: WebTab) => {
    if (tab === 'sprints' && user.role !== 'dev') return;
    setActiveTab(tab);
    setMobileMenuOpen(false);
  };

  const currentTitle = TAB_TITLE[activeTab];
  const normalizedNavSearch = navSearch.trim().toLowerCase();

  type SidebarNavEntry = {
    tab: WebTab;
    label: string;
    icon: typeof LayoutGrid;
    badge?: number;
  };

  const navGroups: { title: string; items: SidebarNavEntry[] }[] = [
    {
      title: 'Operación',
      items: [
        { tab: 'hub', label: 'Inicio', icon: LayoutGrid },
        { tab: 'obras', label: 'Obra', icon: MapPin },
        {
          tab: 'aprobaciones',
          label: 'Aprobaciones',
          icon: CheckCircle2,
          badge: pendingSolicitudesCount,
        },
        { tab: 'analytics', label: 'Reportes', icon: BarChart3 },
      ],
    },
    {
      title: 'Gestión',
      items: [
        {
          tab: 'nominas',
          label: 'Nóminas',
          icon: DollarSign,
          badge: pendingTiempoExtraCount,
        },
        { tab: 'rh', label: 'Recursos Humanos', icon: Users },
        {
          tab: 'activos',
          label: 'Activos y Maquinaria',
          icon: Truck,
          badge: unreadAlertsCount,
        },
        {
          tab: 'gastos',
          label: 'Gastos y Tickets',
          icon: Receipt,
          badge: pendingGastosCount,
        },
      ],
    },
    {
      title: 'Soporte',
      items: [
        { tab: 'licencia', label: 'Licencia B2B', icon: CreditCard },
        {
          tab: 'dev',
          label: 'Canal Dev',
          icon: Wrench,
          badge: openTicketCount,
        },
      ],
    },
  ];

  if (user.role === 'dev') {
    navGroups.push({
      title: 'Desarrollo',
      items: [
        { tab: 'sprints', label: 'Sprints y SDLC', icon: FolderKanban },
        { tab: 'emulator', label: 'Emulador Android', icon: Smartphone },
      ],
    });
  }

  const filteredNavGroups = navGroups
    .map((group) => ({
      ...group,
      items: normalizedNavSearch
        ? group.items.filter((item) =>
            item.label.toLowerCase().includes(normalizedNavSearch),
          )
        : group.items,
    }))
    .filter((group) => group.items.length > 0);

  const userInitials = user.role === 'admin' ? 'AD' : 'DV';

  return (
    <div className={`app-layout ${sidebarCollapsed ? 'sidebar-is-collapsed' : ''}`}>
      {mobileMenuOpen && (
        <div className="drawer-backdrop" onClick={() => setMobileMenuOpen(false)} />
      )}

      <aside
        className={`sidebar ${mobileMenuOpen ? 'open' : ''} ${sidebarCollapsed ? 'collapsed' : ''}`}
      >
        <div className="sidebar-header">
          <div className="sidebar-brand">
            <div className="brand-icon brand-icon-sm">
              <HardHat size={20} aria-hidden="true" />
            </div>
            {!sidebarCollapsed && (
              <div className="sidebar-brand-title">ConstructCheck</div>
            )}
          </div>

          <button
            type="button"
            className="sidebar-collapse-btn"
            onClick={() => setSidebarCollapsed((prev) => !prev)}
            title={sidebarCollapsed ? 'Expandir barra lateral' : 'Contraer barra lateral'}
            aria-label={sidebarCollapsed ? 'Expandir barra lateral' : 'Contraer barra lateral'}
          >
            {sidebarCollapsed ? (
              <PanelLeftOpen size={17} aria-hidden="true" />
            ) : (
              <PanelLeftClose size={17} aria-hidden="true" />
            )}
          </button>

          <button
            type="button"
            className="menu-toggle"
            onClick={() => setMobileMenuOpen(false)}
            aria-label="Cerrar menú"
          >
            <X size={20} aria-hidden="true" />
          </button>
        </div>

        {/* Video 3: Full-width quick search bar with / shortcut */}
        <div className="sidebar-search-wrap">
          {sidebarCollapsed ? (
            <button
              type="button"
              className="nav-item"
              title="Buscar módulo (/)"
              aria-label="Buscar módulo"
              onClick={() => {
                setSidebarCollapsed(false);
                window.setTimeout(() => navSearchInputRef.current?.focus(), 60);
              }}
            >
              <Search size={17} aria-hidden="true" />
            </button>
          ) : (
            <div className="sidebar-search-box">
              <Search size={15} className="sidebar-search-icon" aria-hidden="true" />
              <input
                ref={navSearchInputRef}
                type="text"
                className="sidebar-search-input"
                placeholder="Buscar módulo..."
                aria-label="Buscar módulo en barra lateral"
                value={navSearch}
                onChange={(e) => setNavSearch(e.target.value)}
              />
              {navSearch ? (
                <button
                  type="button"
                  className="sidebar-search-clear"
                  aria-label="Limpiar búsqueda"
                  onClick={() => setNavSearch('')}
                >
                  <X size={13} aria-hidden="true" />
                </button>
              ) : (
                <kbd className="sidebar-kbd" aria-hidden="true">
                  /
                </kbd>
              )}
            </div>
          )}
        </div>

        <nav className="sidebar-nav" aria-label="Navegación principal">
          {filteredNavGroups.length === 0 ? (
            <div className="sidebar-no-results">
              <span>Sin módulos para &ldquo;{navSearch}&rdquo;</span>
              <button
                type="button"
                className="btn-link-subtle"
                onClick={() => setNavSearch('')}
              >
                Limpiar filtro
              </button>
            </div>
          ) : (
            filteredNavGroups.map((group, groupIdx) => (
              <div key={group.title}>
                {!sidebarCollapsed && (
                  <div
                    className={`nav-group-label ${groupIdx > 0 ? 'nav-group-spaced' : ''}`}
                  >
                    {group.title}
                  </div>
                )}
                {group.items.map((item) => {
                  const Icon = item.icon;
                  const badgeCount = item.badge ?? 0;
                  return (
                    <button
                      key={item.tab}
                      type="button"
                      className={`nav-item ${activeTab === item.tab ? 'active' : ''}`}
                      title={sidebarCollapsed ? item.label : undefined}
                      onClick={() => selectTab(item.tab)}
                    >
                      <Icon size={18} aria-hidden="true" />
                      {!sidebarCollapsed && <span>{item.label}</span>}
                      {badgeCount > 0 && (
                        <span
                          className={
                            sidebarCollapsed ? 'nav-badge-alert nav-badge-dot' : 'nav-badge-alert'
                          }
                          aria-label={`${badgeCount} pendientes`}
                        >
                          {sidebarCollapsed ? '' : badgeCount}
                        </span>
                      )}
                    </button>
                  );
                })}
              </div>
            ))
          )}
        </nav>

        <div className="sidebar-footer">
          {!sidebarCollapsed && (
            <div className="sidebar-footer-utils">
              <TestSimulatorControls
                user={user}
                obras={obras}
                empleados={empleados}
                catalogos={catalogos}
              />
              <button
                type="button"
                className="nav-item sidebar-util-item"
                onClick={() => {
                  setMobileMenuOpen(false);
                  setAccountLegalOpen(true);
                }}
              >
                <ShieldCheck size={16} aria-hidden="true" />
                <span>Privacidad y Cuenta</span>
              </button>
            </div>
          )}

          {/* Video 3: Compact user profile & logout anchored neatly at bottom */}
          <div className="sidebar-profile-row">
            <div className="sidebar-avatar" aria-hidden="true">
              {userInitials}
            </div>
            {!sidebarCollapsed && (
              <div className="sidebar-profile-info">
                <div className="sidebar-profile-name">
                  {user.role === 'admin' ? 'Administrador' : 'Desarrollador'}
                </div>
                <div className="sidebar-profile-email">{user.email}</div>
              </div>
            )}
            <button
              type="button"
              className="sidebar-logout-icon"
              title="Cerrar sesión"
              aria-label="Cerrar sesión"
              onClick={() => void signOut(auth)}
            >
              <LogOut size={16} aria-hidden="true" />
            </button>
          </div>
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
            <div className="topbar-title topbar-title-row">
              <h2>{currentTitle}</h2>
              {(activeTab === 'obras' || activeTab === 'avances') && obras.length > 0 && (
                <div className="topbar-obra-select-wrap">
                  <Building2 size={14} className="topbar-obra-icon" aria-hidden="true" />
                  <select
                    aria-label="Seleccionar obra activa"
                    className="topbar-obra-select"
                    value={selectedObraId}
                    onChange={(e) => setSelectedObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                  <ChevronDown size={15} className="topbar-obra-chevron" aria-hidden="true" />
                </div>
              )}
            </div>
          </div>

          <div className="topbar-right">
            {(activeTab === 'obras' || activeTab === 'avances') && (
              <button
                type="button"
                className="theme-toggle-btn"
                onClick={() => {
                  setObraSubTab('avances');
                  setObraChatOpen(true);
                }}
                aria-label="Abrir chat con Supervisor"
                title="Chat con Supervisor"
              >
                <MessageSquare size={14} aria-hidden="true" />
                <span>Chat</span>
                {obraChatCount > 0 && (
                  <span className="alerts-bell-count">{obraChatCount}</span>
                )}
              </button>
            )}
            <div className="alerts-popover-wrap" ref={alertsWrapRef}>
              <button
                type="button"
                className={`theme-toggle-btn ${unreadAlertsCount > 0 || totalEventualidadesRecientes > 0 ? 'alerts-bell-active' : ''}`}
                onClick={() => setAlertsOpen((prev) => !prev)}
                aria-label="Centro de eventualidades y notificaciones"
              >
                <Bell size={14} aria-hidden="true" />
                {unreadAlertsCount + totalEventualidadesRecientes > 0 && (
                  <span className="alerts-bell-count">
                    {unreadAlertsCount + totalEventualidadesRecientes}
                  </span>
                )}
              </button>
              {alertsOpen && (
                <div
                  className="alerts-popover alerts-popover-wide"
                  role="dialog"
                  aria-label="Eventualidades y notificaciones"
                >
                  <div className="alerts-popover-head">
                    <strong>Notificaciones</strong>
                    <button
                      type="button"
                      className="icon-btn"
                      aria-label="Cerrar notificaciones"
                      onClick={() => setAlertsOpen(false)}
                    >
                      <X size={15} aria-hidden="true" />
                    </button>
                  </div>

                  <div className="notif-tabs" role="tablist">
                    <button
                      type="button"
                      role="tab"
                      aria-selected={notifTab === 'eventualidades'}
                      className={`notif-tab-btn ${notifTab === 'eventualidades' ? 'active' : ''}`}
                      onClick={() => setNotifTab('eventualidades')}
                    >
                      <Clock size={13} aria-hidden="true" /> Eventualidades
                    </button>
                    <button
                      type="button"
                      role="tab"
                      aria-selected={notifTab === 'activos'}
                      className={`notif-tab-btn ${notifTab === 'activos' ? 'active' : ''}`}
                      onClick={() => setNotifTab('activos')}
                    >
                      <AlertTriangle size={13} aria-hidden="true" /> Activos
                      {unreadAlertsCount > 0 && (
                        <span className="notif-tab-pill">{unreadAlertsCount}</span>
                      )}
                    </button>
                    <button
                      type="button"
                      role="tab"
                      aria-selected={notifTab === 'config'}
                      className={`notif-tab-btn ${notifTab === 'config' ? 'active' : ''}`}
                      onClick={() => setNotifTab('config')}
                    >
                      <SlidersHorizontal size={13} aria-hidden="true" /> Configurar
                    </button>
                  </div>

                  {notifTab === 'eventualidades' ? (
                    <div className="notif-body">
                      <div className="notif-mode-row">
                        <span className="cell-muted" style={{ fontSize: 12 }}>
                          Agrupar Check-In / Out
                        </span>
                        <div className="preset-group" style={{ gap: 4 }}>
                          <button
                            type="button"
                            className={`preset-tab ${eventMode === 'day' ? 'active' : ''}`}
                            style={{ padding: '4px 10px', fontSize: 11.5 }}
                            onClick={() => setEventMode('day')}
                          >
                            Por Día
                          </button>
                          <button
                            type="button"
                            className={`preset-tab ${eventMode === 'week' ? 'active' : ''}`}
                            style={{ padding: '4px 10px', fontSize: 11.5 }}
                            onClick={() => setEventMode('week')}
                          >
                            Por Semana
                          </button>
                        </div>
                      </div>

                      {eventualidadesGrupos.length === 0 ? (
                        <div className="alerts-popover-empty cell-muted">
                          Sin eventualidades pendientes.
                        </div>
                      ) : (
                        <div className="alerts-popover-list">
                          {eventualidadesGrupos.slice(0, 6).map((grupo) => (
                            <div key={grupo.key} className="event-group-card">
                              <div className="event-group-head">
                                <strong>{grupo.label}</strong>
                                <span className="badge badge-slate num">
                                  {grupo.items.length}
                                </span>
                              </div>
                              <div className="event-group-chips">
                                {grupo.retardos > 0 && (
                                  <span className="badge badge-red">
                                    {grupo.retardos} retardo(s)
                                  </span>
                                )}
                                {grupo.anticipados > 0 && (
                                  <span className="badge badge-amber">
                                    {grupo.anticipados} anticipado(s)
                                  </span>
                                )}
                                {grupo.sinCheckout > 0 && (
                                  <span className="badge badge-orange">
                                    {grupo.sinCheckout} sin salida
                                  </span>
                                )}
                                {grupo.auditorias > 0 && (
                                  <span className="badge badge-blue">
                                    {grupo.auditorias} auditoría(s)
                                  </span>
                                )}
                              </div>
                              <div className="event-group-items">
                                {grupo.items.slice(0, 5).map((ev) => {
                                  const nota = eventualidadNotas[ev.id];
                                  return (
                                    <div key={ev.id} className="event-group-row">
                                      <div className="event-row-top">
                                        <div>
                                          <div className="cell-strong">{ev.empleadoNombre}</div>
                                          <div className="cell-muted">{ev.detalle}</div>
                                        </div>
                                        <button
                                          type="button"
                                          className="event-dismiss-btn"
                                          title="Descartar notificación"
                                          aria-label="Descartar notificación"
                                          onClick={() => void handleDismissEventualidad(ev)}
                                        >
                                          <X size={13} aria-hidden="true" />
                                        </button>
                                      </div>

                                      {nota?.comentarioSupervisor && (
                                        <div className="event-note-chip">
                                          <strong>Supervisor:</strong> {nota.comentarioSupervisor}
                                        </div>
                                      )}
                                      {nota?.comentarioAdmin && (
                                        <div className="event-note-chip">
                                          <strong>Admin:</strong> {nota.comentarioAdmin}
                                        </div>
                                      )}

                                      <form
                                        className="event-comment-bar"
                                        onSubmit={(e) => {
                                          e.preventDefault();
                                          void handleSaveEventualidadComment(ev);
                                        }}
                                      >
                                        <input
                                          type="text"
                                          className="input event-comment-input"
                                          placeholder="Comentario…"
                                          value={commentDrafts[ev.id] ?? ''}
                                          onChange={(e) =>
                                            setCommentDrafts((prev) => ({
                                              ...prev,
                                              [ev.id]: e.target.value,
                                            }))
                                          }
                                        />
                                        <button
                                          type="submit"
                                          className="event-comment-send"
                                          aria-label="Guardar comentario"
                                          disabled={
                                            savingNoteId === ev.id ||
                                            !(commentDrafts[ev.id] ?? '').trim()
                                          }
                                        >
                                          <Send size={12} aria-hidden="true" />
                                        </button>
                                      </form>
                                    </div>
                                  );
                                })}
                                {grupo.items.length > 5 && (
                                  <button
                                    type="button"
                                    className="btn-link-subtle"
                                    onClick={() => {
                                      setAlertsOpen(false);
                                      selectTab('analytics');
                                    }}
                                  >
                                    Ver {grupo.items.length - 5} más en Reportes
                                  </button>
                                )}
                              </div>
                            </div>
                          ))}
                        </div>
                      )}
                    </div>
                  ) : notifTab === 'activos' ? (
                    alertas.filter((a) => !a.leida).length === 0 ? (
                      <div className="alerts-popover-empty cell-muted">
                        Sin anomalías pendientes.
                      </div>
                    ) : (
                      <div className="alerts-popover-list">
                        {alertas
                          .filter((a) => !a.leida)
                          .slice(0, 8)
                          .map((al) => (
                            <div key={al.id} className="alert-feed-item is-unread">
                              <div className="alert-feed-top">
                                <span className="alert-feed-title">
                                  <AlertTriangle size={13} aria-hidden="true" /> {al.titulo}
                                </span>
                                <button
                                  type="button"
                                  className="event-dismiss-btn"
                                  title="Descartar alerta"
                                  aria-label="Descartar alerta"
                                  onClick={() => void markAlertRead(al.id)}
                                >
                                  <X size={13} aria-hidden="true" />
                                </button>
                              </div>
                              <p className="alert-feed-msg">{al.mensaje}</p>
                              <div className="alert-feed-actions">
                                <button
                                  type="button"
                                  className="btn-link-subtle"
                                  onClick={() => {
                                    setAlertsOpen(false);
                                    selectTab('activos');
                                  }}
                                >
                                  Ver en Activos
                                </button>
                                <span className="cell-muted num" style={{ fontSize: 11 }}>
                                  {al.fecha.toLocaleDateString('es-MX')}
                                </span>
                              </div>
                            </div>
                          ))}
                      </div>
                    )
                  ) : (
                    <div className="notif-config-body">
                      <div className="form-group" style={{ marginBottom: 10 }}>
                        <label htmlFor="notif-freq">Frecuencia de envío</label>
                        <select
                          id="notif-freq"
                          className="input"
                          value={configNotif.frecuencia}
                          disabled={savingNotifConfig}
                          onChange={(e) =>
                            void handleSaveConfigNotif({
                              ...configNotif,
                              frecuencia: e.target.value as ConfigNotificaciones['frecuencia'],
                            })
                          }
                        >
                          <option value="INMEDIATA">Por cada eventualidad (Inmediata)</option>
                          <option value="DIARIA">Resumen diario agrupado</option>
                          <option value="SEMANAL">Resumen semanal agrupado</option>
                          <option value="DESACTIVADA">Desactivadas</option>
                        </select>
                      </div>

                      {(configNotif.frecuencia === 'DIARIA' ||
                        configNotif.frecuencia === 'SEMANAL') && (
                        <div className="form-row-2" style={{ marginBottom: 10 }}>
                          <div className="form-group" style={{ marginBottom: 0 }}>
                            <label htmlFor="notif-hora">Hora de corte</label>
                            <input
                              id="notif-hora"
                              type="time"
                              className="input"
                              value={configNotif.horaResumen}
                              onChange={(e) =>
                                void handleSaveConfigNotif({
                                  ...configNotif,
                                  horaResumen: e.target.value || '19:00',
                                })
                              }
                            />
                          </div>
                          {configNotif.frecuencia === 'SEMANAL' && (
                            <div className="form-group" style={{ marginBottom: 0 }}>
                              <label htmlFor="notif-dia">Día</label>
                              <select
                                id="notif-dia"
                                className="input"
                                value={configNotif.diaResumenSemanal}
                                onChange={(e) =>
                                  void handleSaveConfigNotif({
                                    ...configNotif,
                                    diaResumenSemanal: e.target.value,
                                  })
                                }
                              >
                                {['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'].map(
                                  (dia) => (
                                    <option key={dia} value={dia}>
                                      {dia}
                                    </option>
                                  ),
                                )}
                              </select>
                            </div>
                          )}
                        </div>
                      )}

                      <div className="notif-checks">
                        <label className="col-picker-option">
                          <input
                            type="checkbox"
                            checked={configNotif.incluirRetardos}
                            onChange={(e) =>
                              void handleSaveConfigNotif({
                                ...configNotif,
                                incluirRetardos: e.target.checked,
                              })
                            }
                          />
                          <span>Retardos y entradas fuera de ventana</span>
                        </label>
                        <label className="col-picker-option">
                          <input
                            type="checkbox"
                            checked={configNotif.incluirFaltasSalida}
                            onChange={(e) =>
                              void handleSaveConfigNotif({
                                ...configNotif,
                                incluirFaltasSalida: e.target.checked,
                              })
                            }
                          />
                          <span>Faltas de Check-Out</span>
                        </label>
                        <label className="col-picker-option">
                          <input
                            type="checkbox"
                            checked={configNotif.incluirAuditorias60s}
                            onChange={(e) =>
                              void handleSaveConfigNotif({
                                ...configNotif,
                                incluirAuditorias60s: e.target.checked,
                              })
                            }
                          />
                          <span>Contingencias 60s y auditorías</span>
                        </label>
                        <label className="col-picker-option">
                          <input
                            type="checkbox"
                            checked={configNotif.incluirAnomaliasCombustible}
                            onChange={(e) =>
                              void handleSaveConfigNotif({
                                ...configNotif,
                                incluirAnomaliasCombustible: e.target.checked,
                              })
                            }
                          />
                          <span>Anomalías de gasolina y km</span>
                        </label>
                      </div>

                      <div className="notif-push-box">
                        <button
                          type="button"
                          className="btn btn-outline btn-full"
                          onClick={() => void handleRequestBrowserPush()}
                          disabled={browserNotifPerm === 'unsupported'}
                        >
                          <Bell size={14} aria-hidden="true" />
                          {browserNotifPerm === 'granted'
                            ? 'Notificaciones del navegador activas'
                            : browserNotifPerm === 'denied'
                              ? 'Bloqueadas en el navegador'
                              : 'Activar notificaciones push en este navegador'}
                        </button>
                        {notifConfigSavedMsg && (
                          <div className="notif-saved-hint">{notifConfigSavedMsg}</div>
                        )}
                      </div>
                    </div>
                  )}
                </div>
              )}
            </div>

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
          {!isOnline && (
            <div className="offline-state-banner" role="status">
              <WifiOff size={16} aria-hidden="true" />
              <span>
                Sin conexión a internet · Mostrando datos en caché local. Los cambios se sincronizarán al reconectar.
              </span>
            </div>
          )}
          {activeTab === 'hub' ? (
            <AdminHubView
              user={user}
              obras={obras}
              empleados={empleados}
              asistencias={asistencias}
              totalAsistencias={asistencias.length}
              activos={activos}
              gastos={gastos}
              avances={avances}
              pendingSolicitudes={pendingSolicitudesCount}
              pendingTiempoExtra={pendingTiempoExtraCount}
              openTickets={openTicketCount}
              onNavigate={selectTab}
              onOpenObra={(obraId) => {
                setSelectedObraId(obraId);
                setObraSubTab('avances');
                selectTab('obras');
              }}
            />
          ) : activeTab === 'obras' || activeTab === 'avances' ? (
            <div>
              <div className="card filter-panel" style={{ marginBottom: 16 }}>
                <div className="preset-row">
                  <div className="preset-group">
                    <button
                      type="button"
                      className={`preset-tab ${obraSubTab === 'avances' ? 'active' : ''}`}
                      onClick={() => setObraSubTab('avances')}
                    >
                      Tareas y Galería
                    </button>
                    <button
                      type="button"
                      className={`preset-tab ${obraSubTab === 'geocerca' ? 'active' : ''}`}
                      onClick={() => setObraSubTab('geocerca')}
                    >
                      Geocerca y Horario
                    </button>
                  </div>
                </div>
              </div>
              {obraSubTab === 'avances' ? (
                <AvancesModuleView
                  user={user}
                  avances={avances}
                  obras={obras}
                  selectedObraId={selectedObraId}
                  missingPermission={modulesPermissionMissing}
                  chatDrawerOpen={obraChatOpen}
                  onChatDrawerOpenChange={setObraChatOpen}
                  onChatCountChange={setObraChatCount}
                />
              ) : (
                <ObrasGeofenceView
                  user={user}
                  obras={obras}
                  catalogos={catalogos}
                  selectedObraId={selectedObraId}
                  onSelectObraId={setSelectedObraId}
                />
              )}
            </div>
          ) : activeTab === 'aprobaciones' ? (
            <AprobacionesView
              user={user}
              obras={obras}
              solicitudes={solicitudes}
              solicitudesTiempoExtra={solicitudesTiempoExtra}
              gastos={gastos}
              enrichedAsistencias={enrichedAsistencias}
              eventualidadNotas={eventualidadNotas}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'analytics' ? (
            <AnalyticsDashboard
              user={user}
              obras={obras}
              empleados={empleados}
              enrichedAsistencias={enrichedAsistencias}
            />
          ) : activeTab === 'nominas' ? (
            <NominasView
              user={user}
              obras={obras}
              empleados={empleados}
              asistencias={asistencias}
              solicitudesTiempoExtra={solicitudesTiempoExtra}
            />
          ) : activeTab === 'rh' ? (
            <RhModuleView
              user={user}
              empleados={empleados}
              obras={obras}
              catalogos={catalogos}
              asistencias={asistencias}
            />
          ) : activeTab === 'activos' ? (
            <ActivosModuleView
              user={user}
              activos={activos}
              obras={obras}
              empleados={empleados}
              gastos={gastos}
              alertas={alertas}
              onMarkAlertRead={markAlertRead}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'gastos' ? (
            <GastosModuleView
              user={user}
              gastos={gastos}
              obras={obras}
              empleados={empleados}
              missingPermission={modulesPermissionMissing}
            />
          ) : activeTab === 'licencia' ? (
            <LicenseSubscriptionView
              user={user}
              license={companyLicense}
              activeEmployeesCount={empleados.filter((e) => e.activo).length}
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

      {!legalAccepted && (
        <MandatoryWebConsentModal
          user={user}
          companyId={DEFAULT_COMPANY_ID}
          onAccepted={() => setLegalAccepted(true)}
        />
      )}

      <AccountLegalModal
        user={user}
        open={accountLegalOpen}
        onClose={() => setAccountLegalOpen(false)}
      />
    </div>
  );
}
