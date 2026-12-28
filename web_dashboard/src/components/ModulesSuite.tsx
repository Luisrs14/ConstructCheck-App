import { useMemo, useState, type ChangeEvent, type FormEvent } from 'react';
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';
import {
  ArrowRight,
  BarChart3,
  Camera,
  Check,
  CheckCircle2,
  ClipboardCopy,
  Construction,
  Database,
  Eye,
  FolderKanban,
  MapPin,
  MoreHorizontal,
  Pencil,
  Plus,
  Receipt,
  Smartphone,
  Sparkles,
  Trash2,
  Truck,
  Users,
  Wrench,
  X,
} from 'lucide-react';
import { db } from '../firebase';
import { DEMO_ACTIVOS_SEED, DEMO_GASTOS_SEED } from '../data/demoCatalogSeed';
import { CatalogosOperacionPanel } from './CatalogosOperacionPanel';
import {
  formatTurnoLabel,
  type Activo,
  type AvanceObra,
  type CatalogosOperacion,
  type Empleado,
  type GastoTicket,
  type Obra,
  type WebUser,
} from '../types';

export type WebTab =
  | 'hub'
  | 'obras'
  | 'aprobaciones'
  | 'analytics'
  | 'rh'
  | 'activos'
  | 'gastos'
  | 'avances'
  | 'dev'
  | 'sprints'
  | 'emulator';

export const MODULES_FIRESTORE_RULES = `// Usa el archivo firestore.rules en la raíz del repositorio:
// npx firebase-tools deploy --only firestore:rules --project constructcheck-uvm
match /solicitudes_cambio/{docId} {
  allow read: if request.auth != null;
  allow create: if request.auth != null && request.resource.data.estado == 'PENDIENTE';
  allow update, delete: if request.auth != null
    && request.auth.token.email is string
    && request.auth.token.email.lower().matches('^admin@.*');
}
match /activos/{docId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /gastos_tickets/{docId} {
  allow read, create: if request.auth != null;
  allow update, delete: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /avances_obra/{docId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && (request.auth.token.email.lower().matches('^admin@.*') || request.auth.token.email.lower().matches('^dev@.*'));
}
match /dev_sprints/{sprintId} {
  allow read, write: if request.auth != null
    && request.auth.token.email is string
    && request.auth.token.email.lower().matches('^dev@.*');
}`;

/** Resize uploaded image in browser canvas to a compact JPEG base64 string (without data URI prefix, compatible with Flutter). */
async function compressImageFileToBase64(file: File, maxDim = 720, quality = 0.65): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('No se pudo leer la imagen.'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('Formato de imagen inválido.'));
      img.onload = () => {
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
        const canvas = document.createElement('canvas');
        canvas.width = Math.max(1, Math.round(img.width * scale));
        canvas.height = Math.max(1, Math.round(img.height * scale));
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          reject(new Error('Canvas no disponible.'));
          return;
        }
        ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
        const dataUrl = canvas.toDataURL('image/jpeg', quality);
        const commaIdx = dataUrl.indexOf(',');
        resolve(commaIdx >= 0 ? dataUrl.slice(commaIdx + 1) : dataUrl);
      };
      img.src = String(reader.result ?? '');
    };
    reader.readAsDataURL(file);
  });
}

function toImgSrc(raw?: string): string | null {
  if (!raw) return null;
  if (raw.startsWith('data:image')) return raw;
  return `data:image/jpeg;base64,${raw}`;
}

function PermissionsBanner({
  missingPermission,
}: {
  missingPermission: boolean;
}) {
  const [copied, setCopied] = useState(false);
  if (!missingPermission) return null;

  const copyRules = async () => {
    try {
      await navigator.clipboard.writeText(MODULES_FIRESTORE_RULES);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2200);
    } catch {
      // Ignore clipboard failures
    }
  };

  return (
    <div className="sdlc-sync-banner">
      <div className="sdlc-sync-info">
        <Database size={16} aria-hidden="true" />
        <span>
          Firebase requiere reglas para las colecciones nuevas (<code>activos</code>, <code>gastos_tickets</code>, <code>avances_obra</code>). Copia y publícalas en Firestore Rules.
        </span>
      </div>
      <button type="button" className="btn btn-outline" onClick={() => void copyRules()}>
        {copied ? (
          <>
            <Check size={15} aria-hidden="true" /> Copiadas
          </>
        ) : (
          <>
            <ClipboardCopy size={15} aria-hidden="true" /> Reglas
          </>
        )}
      </button>
    </div>
  );
}

/* ==================== 1. ADMIN HUB (INDEX) ==================== */

interface AdminHubProps {
  user: WebUser;
  obras: Obra[];
  empleados: Empleado[];
  totalAsistencias: number;
  activos: Activo[];
  gastos: GastoTicket[];
  avances: AvanceObra[];
  pendingSolicitudes: number;
  openTickets: number;
  onNavigate: (tab: WebTab) => void;
}

export function AdminHubView({
  user,
  obras,
  empleados,
  totalAsistencias,
  activos,
  gastos,
  avances,
  pendingSolicitudes,
  openTickets,
  onNavigate,
}: AdminHubProps) {
  const rhComplete = useMemo(
    () => empleados.filter((e) => Boolean(e.numeroImss && e.numeroImss.trim())).length,
    [empleados],
  );
  const activosFalla = useMemo(
    () => activos.filter((a) => a.estado !== 'Operativo').length,
    [activos],
  );
  const gastosPendientes = useMemo(
    () => gastos.filter((g) => g.estado === 'Pendiente').length,
    [gastos],
  );
  const montoPendiente = useMemo(
    () =>
      gastos
        .filter((g) => g.estado === 'Pendiente')
        .reduce((acc, g) => acc + g.monto, 0),
    [gastos],
  );

  const modules: {
    tab: WebTab;
    title: string;
    metric: string;
    exceptionBadge?: string;
    exceptionTone?: string;
    icon: typeof BarChart3;
  }[] = [
    {
      tab: 'obras',
      title: 'Obra y Geocerca',
      metric:
        obras.length > 0
          ? `${obras[0].nombre} · ${obras[0].radioMetros} m`
          : 'Mapa y punto de Check-In',
      icon: MapPin,
    },
    {
      tab: 'aprobaciones',
      title: 'Aprobaciones',
      metric:
        pendingSolicitudes > 0
          ? `${pendingSolicitudes} solicitud(es) del Supervisor`
          : 'Sin solicitudes pendientes',
      exceptionBadge:
        pendingSolicitudes > 0 ? `${pendingSolicitudes} pend.` : undefined,
      exceptionTone: 'badge-orange',
      icon: CheckCircle2,
    },
    {
      tab: 'analytics',
      title: 'Reportes y Asistencias',
      metric: `${totalAsistencias} registros (${obras.length} obra)`,
      icon: BarChart3,
    },
    {
      tab: 'rh',
      title: 'Recursos Humanos',
      metric: `${empleados.length} colaboradores (${rhComplete} IMSS)`,
      icon: Users,
    },
    {
      tab: 'activos',
      title: 'Activos y Maquinaria',
      metric: `${activos.length} unidades`,
      exceptionBadge: activosFalla > 0 ? `${activosFalla} atención` : undefined,
      exceptionTone: 'badge-orange',
      icon: Truck,
    },
    {
      tab: 'gastos',
      title: 'Gastos y Tickets',
      metric: `$${montoPendiente.toFixed(0)} MXN pendientes`,
      exceptionBadge: gastosPendientes > 0 ? `${gastosPendientes} pendiente(s)` : undefined,
      exceptionTone: 'badge-orange',
      icon: Receipt,
    },
    {
      tab: 'avances',
      title: 'Avances de Obra',
      metric: `${avances.length} reportes`,
      icon: Construction,
    },
    {
      tab: 'dev',
      title: 'Canal Dev',
      metric: `${openTickets} abierto(s)`,
      exceptionBadge: openTickets > 0 ? `${openTickets} abierto(s)` : undefined,
      exceptionTone: 'badge-blue',
      icon: Wrench,
    },
  ];

  if (user.role === 'dev') {
    modules.push(
      {
        tab: 'sprints',
        title: 'Sprints y SDLC',
        metric: 'Desarrollo',
        icon: FolderKanban,
      },
      {
        tab: 'emulator',
        title: 'Emulador Android',
        metric: 'Vista previa móvil en vivo',
        icon: Smartphone,
      },
    );
  }

  return (
    <div>
      <div className="hub-grid">
        {modules.map((m) => {
          const Icon = m.icon;
          return (
            <button
              key={m.tab}
              type="button"
              className="hub-card"
              onClick={() => onNavigate(m.tab)}
            >
              <div className="hub-card-top">
                <div className="hub-icon-box">
                  <Icon size={20} aria-hidden="true" />
                </div>
                {m.exceptionBadge && (
                  <span className={`badge ${m.exceptionTone ?? 'badge-orange'}`}>
                    {m.exceptionBadge}
                  </span>
                )}
              </div>

              <div className="hub-card-body">
                <h3>{m.title}</h3>
              </div>

              <div className="hub-card-foot">
                <span className="num cell-strong">{m.metric}</span>
                <span className="hub-link">
                  <ArrowRight size={15} aria-hidden="true" />
                </span>
              </div>
            </button>
          );
        })}
      </div>
    </div>
  );
}

/* ==================== 2. RECURSOS HUMANOS (RH) ==================== */

interface RhModuleProps {
  user: WebUser;
  empleados: Empleado[];
  obras: Obra[];
  catalogos: CatalogosOperacion;
}

function ensureWithCurrent(options: string[], current: string): string[] {
  const clean = options.filter((o) => o.trim().length > 0);
  if (current.trim() && !clean.includes(current.trim())) {
    return [current.trim(), ...clean];
  }
  return clean;
}

export function RhModuleView({ user, empleados, obras, catalogos }: RhModuleProps) {
  const [rhView, setRhView] = useState<'expedientes' | 'catalogos'>('expedientes');
  const [search, setSearch] = useState('');
  const [obraFilter, setObraFilter] = useState('ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [editing, setEditing] = useState<Empleado | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const turnoLabels = useMemo(
    () => catalogos.turnos.map((t) => formatTurnoLabel(t)),
    [catalogos.turnos],
  );

  // Form states (strictly backed by Admin catalogs)
  const [nombre, setNombre] = useState('');
  const [puesto, setPuesto] = useState(catalogos.puestos[0] ?? 'Oficial Albañil');
  const [cuadrilla, setCuadrilla] = useState(catalogos.cuadrillas[0] ?? 'Cuadrilla A');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [telefono, setTelefono] = useState('');
  const [direccion, setDireccion] = useState('');
  const [jornada, setJornada] = useState(turnoLabels[0] ?? 'Matutino · Lunes a Sábado 08:00–17:00');
  const [numeroImss, setNumeroImss] = useState('');
  const [vacaciones, setVacaciones] = useState('12');
  const [permisos, setPermisos] = useState('');
  const [emergNombre, setEmergNombre] = useState('');
  const [emergTel, setEmergTel] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(
    () => new Map(obras.map((o) => [o.id, o.nombre])),
    [obras],
  );

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return empleados.filter((e) => {
      if (obraFilter !== 'ALL' && e.obraId !== obraFilter) return false;
      if (!q) return true;
      return (
        e.nombre.toLowerCase().includes(q) ||
        e.puesto.toLowerCase().includes(q) ||
        e.cuadrilla.toLowerCase().includes(q) ||
        (e.numeroImss ?? '').toLowerCase().includes(q)
      );
    });
  }, [empleados, obraFilter, search]);

  const openEditor = (emp: Empleado | null) => {
    setEditing(emp);
    setNombre(emp?.nombre ?? '');
    setPuesto(emp?.puesto || catalogos.puestos[0] || 'Oficial Albañil');
    setCuadrilla(emp?.cuadrilla || catalogos.cuadrillas[0] || 'Cuadrilla A');
    setObraId(emp?.obraId ?? obras[0]?.id ?? 'obra_01');
    setTelefono(emp?.telefono ?? '');
    setDireccion(emp?.direccion ?? '');
    setJornada(emp?.jornada || turnoLabels[0] || 'Matutino · Lunes a Sábado 08:00–17:00');
    setNumeroImss(emp?.numeroImss ?? '');
    setVacaciones(String(emp?.vacacionesDisponibles ?? 12));
    setPermisos(emp?.permisosResumen ?? '');
    setEmergNombre(emp?.contactoEmergenciaNombre ?? '');
    setEmergTel(emp?.contactoEmergenciaTelefono ?? '');
    setFotoBase64(emp?.fotoBase64);
    setDrawerOpen(true);
  };

  const handlePhotoUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 480, 0.7);
      setFotoBase64(b64);
    } catch {
      setFeedback('No se pudo procesar la foto seleccionada.');
    }
  };

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    if (!nombre.trim()) return;
    setSaving(true);
    try {
      const payload = {
        nombre: nombre.trim(),
        puesto: puesto.trim() || catalogos.puestos[0] || 'Oficial Albañil',
        cuadrilla: cuadrilla.trim() || catalogos.cuadrillas[0] || 'Cuadrilla A',
        obraId,
        activo: true,
        telefono: telefono.trim(),
        direccion: direccion.trim(),
        jornada: jornada.trim(),
        numeroImss: numeroImss.trim(),
        vacacionesDisponibles: Math.max(0, Number(vacaciones) || 0),
        permisosResumen: permisos.trim(),
        contactoEmergenciaNombre: emergNombre.trim(),
        contactoEmergenciaTelefono: emergTel.trim(),
        ...(fotoBase64 ? { fotoBase64 } : {}),
      };

      if (editing) {
        await updateDoc(doc(db, 'empleados', editing.id), payload);
        setFeedback(`Expediente RH de ${payload.nombre} actualizado.`);
      } else {
        await addDoc(collection(db, 'empleados'), {
          ...payload,
          perfilFacialRegistrado: false,
        });
        setFeedback(`Colaborador ${payload.nombre} registrado en RH.`);
      }
      setDrawerOpen(false);
    } catch {
      setFeedback('Error al guardar expediente RH en Firestore.');
    } finally {
      setSaving(false);
    }
  };

  const puestoSelectOpts = useMemo(
    () => ensureWithCurrent(catalogos.puestos, puesto),
    [catalogos.puestos, puesto],
  );
  const cuadrillaSelectOpts = useMemo(
    () => ensureWithCurrent(catalogos.cuadrillas, cuadrilla),
    [catalogos.cuadrillas, cuadrilla],
  );
  const turnoSelectOpts = useMemo(
    () => ensureWithCurrent(turnoLabels, jornada),
    [turnoLabels, jornada],
  );

  return (
    <div>
      {feedback && <div className="alert-success">{feedback}</div>}

      {/* Top RH Section Switch: Expedientes | Catálogos (Turnos, Puestos, Cuadrillas, Obras) */}
      <div className="card filter-panel">
        <div className="preset-row" style={{ marginBottom: 0, paddingBottom: 0, borderBottom: 'none' }}>
          <div className="preset-group" role="tablist" aria-label="Secciones de RH">
            <button
              type="button"
              role="tab"
              aria-selected={rhView === 'expedientes'}
              className={`preset-tab ${rhView === 'expedientes' ? 'active' : ''}`}
              onClick={() => setRhView('expedientes')}
            >
              Expedientes RH ({empleados.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={rhView === 'catalogos'}
              className={`preset-tab ${rhView === 'catalogos' ? 'active' : ''}`}
              onClick={() => setRhView('catalogos')}
            >
              Catálogos de Obra (Turnos, Puestos, Cuadrillas, Obras)
            </button>
          </div>
          {rhView === 'expedientes' && (
            <button type="button" className="btn btn-primary" onClick={() => openEditor(null)}>
              <Plus size={15} aria-hidden="true" /> Nuevo Colaborador
            </button>
          )}
        </div>
      </div>

      {rhView === 'catalogos' ? (
        <CatalogosOperacionPanel user={user} catalogos={catalogos} obras={obras} />
      ) : (
      <div className="card filter-panel">
        <div className="preset-row">
          <div className="action-group">
            <input
              type="text"
              className="input input-auto"
              placeholder="Buscar por nombre, puesto, cuadrilla o IMSS…"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <select
              className="input input-auto"
              value={obraFilter}
              onChange={(e) => setObraFilter(e.target.value)}
              aria-label="Filtrar por obra"
            >
              <option value="ALL">Todas las obras</option>
              {obras.map((o) => (
                <option key={o.id} value={o.id}>
                  {o.nombre}
                </option>
              ))}
            </select>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Colaborador</th>
                <th>Obra y Puesto</th>
                <th>IMSS</th>
                <th>Jornada</th>
                <th>Vacaciones</th>
                <th>Contacto Emergencia</th>
                <th className="col-actions">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={7} className="cell-empty">
                    Sin colaboradores que coincidan con el filtro.
                  </td>
                </tr>
              ) : (
                filtered.map((emp) => {
                  const imgSrc = toImgSrc(emp.fotoBase64);
                  return (
                    <tr key={emp.id} className="row-clickable" onClick={() => openEditor(emp)}>
                      <td>
                        <div className="row-person">
                          {imgSrc ? (
                            <img src={imgSrc} alt={emp.nombre} className="avatar-thumb" />
                          ) : (
                            <div className="avatar-fallback">
                              {emp.nombre.slice(0, 2).toUpperCase()}
                            </div>
                          )}
                          <div>
                            <div className="cell-strong">{emp.nombre}</div>
                            <div className="cell-muted">{emp.telefono || ''}</div>
                          </div>
                        </div>
                      </td>
                      <td>
                        <div className="cell-strong">{emp.puesto}</div>
                        <div className="cell-muted">
                          {obraNames.get(emp.obraId) ?? emp.obraId}
                        </div>
                      </td>
                      <td className="cell-nowrap">
                        {emp.numeroImss ? (
                          <span className="mono-code">{emp.numeroImss}</span>
                        ) : (
                          <span className="badge badge-orange">Sin IMSS</span>
                        )}
                      </td>
                      <td>
                        <span className="cell-muted">{emp.jornada || 'Estándar'}</span>
                      </td>
                      <td className="cell-nowrap num">
                        {emp.vacacionesDisponibles ?? 12} d
                      </td>
                      <td>
                        <div className="cell-strong">
                          {emp.contactoEmergenciaNombre || 'Sin definir'}
                        </div>
                        <div className="cell-muted">{emp.contactoEmergenciaTelefono || ''}</div>
                      </td>
                      <td
                        className="cell-nowrap col-actions"
                        onClick={(e) => e.stopPropagation()}
                      >
                        <div className="row-actions">
                          {imgSrc && (
                            <button
                              type="button"
                              className="icon-btn"
                              data-tooltip="Ver foto"
                              aria-label="Ver foto"
                              onClick={() => setPhotoPreview(imgSrc)}
                            >
                              <Eye size={16} aria-hidden="true" />
                            </button>
                          )}
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Editar"
                            aria-label="Editar expediente RH"
                            onClick={() => openEditor(emp)}
                          >
                            <Pencil size={16} aria-hidden="true" />
                          </button>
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

      {/* RH Editor Drawer */}
      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer slide-drawer-wide"
            role="dialog"
            aria-modal="true"
            aria-label="Expediente RH"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{editing ? editing.nombre : 'Nuevo Colaborador'}</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleSave}>
              <div className="photo-upload-row">
                {toImgSrc(fotoBase64) ? (
                  <img
                    src={toImgSrc(fotoBase64) ?? ''}
                    alt="Foto colaborador"
                    className="avatar-thumb avatar-thumb-lg"
                  />
                ) : (
                  <div className="avatar-fallback avatar-thumb-lg">RH</div>
                )}
                <label className="btn btn-outline file-upload-label">
                  <Camera size={15} aria-hidden="true" /> Subir / cambiar foto
                  <input
                    type="file"
                    accept="image/*"
                    className="sr-only"
                    onChange={(e) => void handlePhotoUpload(e)}
                  />
                </label>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-nombre">Nombre completo</label>
                  <input
                    id="rh-nombre"
                    className="input"
                    value={nombre}
                    onChange={(e) => setNombre(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-obra">Obra asignada</label>
                  <select
                    id="rh-obra"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-puesto">Puesto (catálogo)</label>
                  <select
                    id="rh-puesto"
                    className="input"
                    value={puesto}
                    onChange={(e) => setPuesto(e.target.value)}
                  >
                    {puestoSelectOpts.map((p) => (
                      <option key={p} value={p}>
                        {p}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="rh-cuad">Cuadrilla (catálogo)</label>
                  <select
                    id="rh-cuad"
                    className="input"
                    value={cuadrilla}
                    onChange={(e) => setCuadrilla(e.target.value)}
                  >
                    {cuadrillaSelectOpts.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-imss">Número de Seguridad Social (IMSS)</label>
                  <input
                    id="rh-imss"
                    className="input"
                    placeholder="Ej. 12345678901"
                    value={numeroImss}
                    onChange={(e) => setNumeroImss(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-vac">Vacaciones disponibles (días)</label>
                  <input
                    id="rh-vac"
                    type="number"
                    min={0}
                    className="input"
                    value={vacaciones}
                    onChange={(e) => setVacaciones(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-tel">Teléfono personal</label>
                  <input
                    id="rh-tel"
                    className="input"
                    value={telefono}
                    onChange={(e) => setTelefono(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-jornada">Turno oficial (catálogo RH)</label>
                  <select
                    id="rh-jornada"
                    className="input"
                    value={jornada}
                    onChange={(e) => setJornada(e.target.value)}
                  >
                    {turnoSelectOpts.map((t) => (
                      <option key={t} value={t}>
                        {t}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="rh-dir">Dirección de domicilio</label>
                <input
                  id="rh-dir"
                  className="input"
                  value={direccion}
                  onChange={(e) => setDireccion(e.target.value)}
                />
              </div>

              <div className="form-group">
                <label htmlFor="rh-perm">Permisos, incapacidades y notas RH</label>
                <textarea
                  id="rh-perm"
                  className="input"
                  rows={2}
                  value={permisos}
                  onChange={(e) => setPermisos(e.target.value)}
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="rh-en">Contacto de emergencia (Nombre)</label>
                  <input
                    id="rh-en"
                    className="input"
                    value={emergNombre}
                    onChange={(e) => setEmergNombre(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="rh-et">Teléfono de emergencia</label>
                  <input
                    id="rh-et"
                    className="input"
                    value={emergTel}
                    onChange={(e) => setEmergTel(e.target.value)}
                  />
                </div>
              </div>

              <button type="submit" className="btn btn-primary btn-full" disabled={saving}>
                {saving ? 'Guardando…' : 'Guardar Expediente RH'}
              </button>
            </form>
          </div>
        </div>
      )}

      {photoPreview && (
        <div className="slide-overlay" onClick={() => setPhotoPreview(null)}>
          <div className="photo-modal" onClick={(e) => e.stopPropagation()}>
            <img src={photoPreview} alt="Fotografía de colaborador" className="photo-modal-img" />
            <button
              type="button"
              className="btn btn-outline btn-full"
              onClick={() => setPhotoPreview(null)}
            >
              Cerrar vista
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 3. ACTIVOS Y MAQUINARIA ==================== */

const ASSET_CATEGORIES = ['Camioneta', 'Maquinaria', 'Herramienta'];
const ASSET_STATUSES = ['Operativo', 'En Mantenimiento', 'Con Falla'];

interface ActivosModuleProps {
  activos: Activo[];
  obras: Obra[];
  empleados: Empleado[];
  missingPermission: boolean;
}

export function ActivosModuleView({
  activos,
  obras,
  empleados,
  missingPermission,
}: ActivosModuleProps) {
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [editing, setEditing] = useState<Activo | null>(null);
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [seeding, setSeeding] = useState(false);

  const [nombre, setNombre] = useState('');
  const [categoria, setCategoria] = useState(ASSET_CATEGORIES[0]);
  const [placasSerie, setPlacasSerie] = useState('');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [responsableId, setResponsableId] = useState('');
  const [km, setKm] = useState('0');
  const [estado, setEstado] = useState(ASSET_STATUSES[0]);
  const [fallas, setFallas] = useState('');
  const [refacciones, setRefacciones] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);

  const filtered = useMemo(
    () => activos.filter((a) => statusFilter === 'ALL' || a.estado === statusFilter),
    [activos, statusFilter],
  );

  const openEditor = (item: Activo | null) => {
    setEditing(item);
    setNombre(item?.nombre ?? '');
    setCategoria(item?.categoria ?? ASSET_CATEGORIES[0]);
    setPlacasSerie(item?.placasSerie ?? '');
    setObraId(item?.obraId ?? obras[0]?.id ?? 'obra_01');
    setResponsableId(item?.responsableId ?? '');
    setKm(String(item?.kilometrajeActual ?? 0));
    setEstado(item?.estado ?? ASSET_STATUSES[0]);
    setFallas(item?.fallasActuales ?? '');
    setRefacciones(item?.refaccionesPendientes ?? '');
    setFotoBase64(item?.fotoBase64);
    setOpenMenuId(null);
    setDrawerOpen(true);
  };

  const handleUploadAssetPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 640, 0.72);
      setFotoBase64(b64);
    } catch {
      setFeedback('No se pudo procesar la fotografía del activo.');
    }
  };

  const seedDemoActivos = async () => {
    setSeeding(true);
    setFeedback(null);
    try {
      const targetObra = obras[0]?.id ?? 'obra_01';
      let created = 0;
      for (const item of DEMO_ACTIVOS_SEED) {
        if (activos.some((a) => a.id === item.id)) continue;
        await setDoc(doc(db, 'activos', item.id), {
          nombre: item.nombre,
          categoria: item.categoria,
          placasSerie: item.placasSerie,
          obraId: targetObra,
          responsableNombre: item.responsableNombre,
          kilometrajeActual: item.kilometrajeActual,
          estado: item.estado,
          fallasActuales: item.fallasActuales,
          refaccionesPendientes: item.refaccionesPendientes,
          fotoBase64: item.fotoBase64,
          historial: [],
          actualizadoEn: Timestamp.now(),
        });
        created++;
      }
      setFeedback(
        created > 0
          ? `Se cargaron ${created} activos de prueba con ilustraciones técnicas.`
          : 'Los 7 activos de prueba ya estaban cargados.',
      );
    } catch {
      setFeedback('Error de permisos en Firestore al cargar activos de prueba.');
    } finally {
      setSeeding(false);
    }
  };

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    if (!nombre.trim()) return;
    const respEmp = empleados.find((emp) => emp.id === responsableId);
    const payload = {
      nombre: nombre.trim(),
      categoria,
      placasSerie: placasSerie.trim(),
      obraId,
      responsableId: respEmp?.id ?? '',
      responsableNombre: respEmp?.nombre ?? '',
      kilometrajeActual: Math.max(0, Number(km) || 0),
      estado,
      fallasActuales: fallas.trim(),
      refaccionesPendientes: refacciones.trim(),
      ...(fotoBase64 ? { fotoBase64 } : {}),
      actualizadoEn: Timestamp.now(),
    };
    try {
      if (editing) {
        await updateDoc(doc(db, 'activos', editing.id), payload);
        setFeedback(`Activo ${payload.nombre} actualizado.`);
      } else {
        await addDoc(collection(db, 'activos'), payload);
        setFeedback(`Activo ${payload.nombre} registrado.`);
      }
      setDrawerOpen(false);
    } catch {
      setFeedback('Error de permisos en Firestore para activos.');
    }
  };

  const handleQuickStatus = async (item: Activo, nextStatus: string) => {
    setOpenMenuId(null);
    try {
      await updateDoc(doc(db, 'activos', item.id), {
        estado: nextStatus,
        actualizadoEn: Timestamp.now(),
      });
      setFeedback(`${item.nombre} marcado como ${nextStatus}.`);
    } catch {
      setFeedback('Error al actualizar estado.');
    }
  };

  const handleDelete = async (item: Activo) => {
    setOpenMenuId(null);
    if (!window.confirm(`¿Eliminar el activo ${item.nombre}?`)) return;
    try {
      await deleteDoc(doc(db, 'activos', item.id));
      setFeedback(`Activo ${item.nombre} eliminado.`);
    } catch {
      setFeedback('Error al eliminar activo.');
    }
  };

  const badgeForStatus = (st: string) => {
    if (st === 'Operativo') return 'badge-green';
    if (st === 'En Mantenimiento') return 'badge-orange';
    return 'badge-red';
  };

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && <div className="alert-success">{feedback}</div>}

      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group">
            {['ALL', ...ASSET_STATUSES].map((st) => (
              <button
                key={st}
                type="button"
                className={`preset-tab ${statusFilter === st ? 'active' : ''}`}
                onClick={() => setStatusFilter(st)}
              >
                {st === 'ALL' ? `Todos (${activos.length})` : st}
              </button>
            ))}
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {activos.length < 7 && (
              <button
                type="button"
                className="btn btn-outline"
                disabled={seeding}
                onClick={() => void seedDemoActivos()}
              >
                <Sparkles size={15} aria-hidden="true" />
                {seeding ? 'Cargando…' : 'Cargar 7 ejemplos con fotos'}
              </button>
            )}
            <button type="button" className="btn btn-primary" onClick={() => openEditor(null)}>
              <Plus size={15} aria-hidden="true" /> Nuevo Activo
            </button>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Unidad / Equipo</th>
                <th>Placas / Serie</th>
                <th>Obra y Responsable</th>
                <th>Km / Hrs</th>
                <th>Estado</th>
                <th>Fallas y Refacciones</th>
                <th className="col-actions">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={7} className="cell-empty">
                    Sin activos registrados. Usa “Cargar 7 ejemplos con fotos” o “Nuevo Activo”.
                  </td>
                </tr>
              ) : (
                filtered.map((a) => {
                  const thumb = toImgSrc(a.fotoBase64);
                  return (
                  <tr key={a.id} className="row-clickable" onClick={() => openEditor(a)}>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                        {thumb ? (
                          <img
                            src={thumb}
                            alt={a.nombre}
                            style={{
                              width: 46,
                              height: 46,
                              borderRadius: 10,
                              objectFit: 'cover',
                              border: '1px solid var(--border-subtle)',
                              background: '#F8F9FA',
                              flexShrink: 0,
                            }}
                          />
                        ) : (
                          <div
                            style={{
                              width: 46,
                              height: 46,
                              borderRadius: 10,
                              display: 'grid',
                              placeItems: 'center',
                              background: 'var(--well-bg)',
                              flexShrink: 0,
                            }}
                          >
                            <Truck size={18} aria-hidden="true" />
                          </div>
                        )}
                        <div>
                          <div className="cell-strong">{a.nombre}</div>
                          <div className="cell-muted">{a.categoria}</div>
                        </div>
                      </div>
                    </td>
                    <td className="cell-nowrap">
                      <span className="mono-code">{a.placasSerie || 'S/N'}</span>
                    </td>
                    <td>
                      <div className="cell-strong">{obraNames.get(a.obraId) ?? a.obraId}</div>
                      <div className="cell-muted">{a.responsableNombre || 'Sin asignar'}</div>
                    </td>
                    <td className="cell-nowrap num cell-strong">
                      {a.kilometrajeActual.toLocaleString('es-MX')}
                    </td>
                    <td className="cell-nowrap">
                      {a.estado === 'Operativo' ? (
                        <span className="cell-muted">Operativo</span>
                      ) : (
                        <span className={`badge ${badgeForStatus(a.estado)}`}>{a.estado}</span>
                      )}
                    </td>
                    <td>
                      <div className="cell-muted">
                        {a.fallasActuales || a.refaccionesPendientes || ''}
                      </div>
                    </td>
                    <td
                      className="cell-nowrap col-actions"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <div className="row-actions">
                        <button
                          type="button"
                          className="icon-btn"
                          data-tooltip="Editar activo"
                          aria-label="Editar activo"
                          onClick={() => openEditor(a)}
                        >
                          <Pencil size={16} aria-hidden="true" />
                        </button>
                        <div className="overflow-wrap">
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Más acciones"
                            aria-label="Más acciones"
                            onClick={() => setOpenMenuId(openMenuId === a.id ? null : a.id)}
                          >
                            <MoreHorizontal size={16} aria-hidden="true" />
                          </button>
                          {openMenuId === a.id && (
                            <div className="overflow-menu" role="menu">
                              {ASSET_STATUSES.map((st) => (
                                <button
                                  key={st}
                                  type="button"
                                  className="overflow-item"
                                  onClick={() => void handleQuickStatus(a, st)}
                                >
                                  <span>Marcar {st}</span>
                                </button>
                              ))}
                              <button
                                type="button"
                                className="overflow-item overflow-item-danger"
                                onClick={() => void handleDelete(a)}
                              >
                                <Trash2 size={15} aria-hidden="true" />
                                <span>Eliminar activo</span>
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

      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Editor de activo"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{editing ? 'Editar Activo' : 'Nuevo Activo'}</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleSave}>
              <div className="form-group">
                <label htmlFor="ac-foto">Fotografía del activo / maquinaria</label>
                <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                  {toImgSrc(fotoBase64) ? (
                    <img
                      src={toImgSrc(fotoBase64)!}
                      alt={nombre || 'Vista previa'}
                      style={{
                        width: 68,
                        height: 68,
                        borderRadius: 12,
                        objectFit: 'cover',
                        border: '1px solid var(--border-subtle)',
                        background: '#F8F9FA',
                      }}
                    />
                  ) : (
                    <div
                      style={{
                        width: 68,
                        height: 68,
                        borderRadius: 12,
                        display: 'grid',
                        placeItems: 'center',
                        background: 'var(--well-bg)',
                      }}
                    >
                      <Camera size={20} aria-hidden="true" />
                    </div>
                  )}
                  <input
                    id="ac-foto"
                    type="file"
                    accept="image/*"
                    className="input"
                    onChange={(e) => void handleUploadAssetPhoto(e)}
                  />
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="ac-nom">Nombre del activo</label>
                <input
                  id="ac-nom"
                  className="input"
                  placeholder="Ej. Nissan NP300 Blanca"
                  value={nombre}
                  onChange={(e) => setNombre(e.target.value)}
                  required
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-cat">Categoría</label>
                  <select
                    id="ac-cat"
                    className="input"
                    value={categoria}
                    onChange={(e) => setCategoria(e.target.value)}
                  >
                    {ASSET_CATEGORIES.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="ac-est">Estado</label>
                  <select
                    id="ac-est"
                    className="input"
                    value={estado}
                    onChange={(e) => setEstado(e.target.value)}
                  >
                    {ASSET_STATUSES.map((s) => (
                      <option key={s} value={s}>
                        {s}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-pl">Placas / Serie</label>
                  <input
                    id="ac-pl"
                    className="input"
                    value={placasSerie}
                    onChange={(e) => setPlacasSerie(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="ac-km">Kilometraje / Horas</label>
                  <input
                    id="ac-km"
                    type="number"
                    min={0}
                    className="input"
                    value={km}
                    onChange={(e) => setKm(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="ac-ob">Obra asignada</label>
                  <select
                    id="ac-ob"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="ac-resp">Responsable</label>
                  <select
                    id="ac-resp"
                    className="input"
                    value={responsableId}
                    onChange={(e) => setResponsableId(e.target.value)}
                  >
                    <option value="">Sin asignar</option>
                    {empleados.map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="ac-fal">Fallas reportadas</label>
                <textarea
                  id="ac-fal"
                  className="input"
                  rows={2}
                  value={fallas}
                  onChange={(e) => setFallas(e.target.value)}
                />
              </div>

              <div className="form-group">
                <label htmlFor="ac-ref">Refacciones pendientes</label>
                <textarea
                  id="ac-ref"
                  className="input"
                  rows={2}
                  value={refacciones}
                  onChange={(e) => setRefacciones(e.target.value)}
                />
              </div>

              <button type="submit" className="btn btn-primary btn-full">
                Guardar Activo
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 4. GASTOS Y TICKETS DE COMPRA ==================== */

const GASTO_CATEGORIES = ['Materiales', 'Combustible', 'Herramienta', 'Viáticos', 'Refacciones', 'Otro'];
const GASTO_STATUSES = ['Pendiente', 'Aprobado', 'Reembolsado', 'Rechazado'];

interface GastosModuleProps {
  gastos: GastoTicket[];
  obras: Obra[];
  empleados: Empleado[];
  missingPermission: boolean;
}

export function GastosModuleView({
  gastos,
  obras,
  empleados,
  missingPermission,
}: GastosModuleProps) {
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [detailTicket, setDetailTicket] = useState<GastoTicket | null>(null);
  const [notaAdmin, setNotaAdmin] = useState('');
  const [newDrawerOpen, setNewDrawerOpen] = useState(false);
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [seeding, setSeeding] = useState(false);

  // New ticket fields
  const [empId, setEmpId] = useState(empleados[0]?.id ?? '');
  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [concepto, setConcepto] = useState('');
  const [categoria, setCategoria] = useState(GASTO_CATEGORIES[0]);
  const [monto, setMonto] = useState('');
  const [requiereFactura, setRequiereFactura] = useState(false);
  const [rfc, setRfc] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);

  const filtered = useMemo(
    () => gastos.filter((g) => statusFilter === 'ALL' || g.estado === statusFilter),
    [gastos, statusFilter],
  );

  const totals = useMemo(() => {
    const pendientes = gastos.filter((g) => g.estado === 'Pendiente');
    const aprobados = gastos.filter((g) => g.estado === 'Aprobado' || g.estado === 'Reembolsado');
    return {
      pendCount: pendientes.length,
      pendMonto: pendientes.reduce((a, g) => a + g.monto, 0),
      aprobMonto: aprobados.reduce((a, g) => a + g.monto, 0),
    };
  }, [gastos]);

  const seedDemoGastos = async () => {
    setSeeding(true);
    setFeedback(null);
    try {
      const targetObra = obras[0]?.id ?? 'obra_01';
      let created = 0;
      const nowMs = Date.now();
      for (let i = 0; i < DEMO_GASTOS_SEED.length; i++) {
        const item = DEMO_GASTOS_SEED[i];
        if (gastos.some((g) => g.id === item.id)) continue;
        await setDoc(doc(db, 'gastos_tickets', item.id), {
          empleadoId: item.empleadoId,
          empleadoNombre: item.empleadoNombre,
          obraId: targetObra,
          concepto: item.concepto,
          categoria: item.categoria,
          monto: item.monto,
          requiereFactura: item.requiereFactura,
          rfcFactura: item.rfcFactura,
          estado: item.estado,
          ...(item.notaAdmin ? { notaAdmin: item.notaAdmin } : {}),
          fotoTicketBase64: item.fotoTicketBase64,
          fecha: Timestamp.fromMillis(nowMs - i * 8 * 3600 * 1000),
        });
        created++;
      }
      setFeedback(
        created > 0
          ? `Se cargaron ${created} tickets de obra de prueba con ilustraciones.`
          : 'Los 7 tickets de prueba ya estaban cargados.',
      );
    } catch {
      setFeedback('Error de permisos en Firestore al cargar tickets de prueba.');
    } finally {
      setSeeding(false);
    }
  };

  const updateTicketStatus = async (item: GastoTicket, estado: string, nota?: string) => {
    setOpenMenuId(null);
    try {
      await updateDoc(doc(db, 'gastos_tickets', item.id), {
        estado,
        ...(nota !== undefined ? { notaAdmin: nota.trim() } : {}),
      });
      setFeedback(`Ticket de ${item.empleadoNombre} marcado como ${estado}.`);
      setDetailTicket(null);
    } catch {
      setFeedback('Error de permisos al actualizar ticket.');
    }
  };

  const handleDelete = async (item: GastoTicket) => {
    setOpenMenuId(null);
    if (!window.confirm('¿Eliminar este ticket de gasto?')) return;
    try {
      await deleteDoc(doc(db, 'gastos_tickets', item.id));
      setFeedback('Ticket eliminado.');
    } catch {
      setFeedback('Error al eliminar ticket.');
    }
  };

  const handleUploadTicketPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 800, 0.65);
      setFotoBase64(b64);
    } catch {
      setFeedback('No se pudo cargar la foto del ticket.');
    }
  };

  const handleCreate = async (e: FormEvent) => {
    e.preventDefault();
    const numMonto = Number(monto);
    if (!concepto.trim() || !numMonto || numMonto <= 0) return;
    const emp = empleados.find((x) => x.id === empId);
    try {
      await addDoc(collection(db, 'gastos_tickets'), {
        empleadoId: emp?.id ?? 'admin',
        empleadoNombre: emp?.nombre ?? 'Administración',
        obraId,
        concepto: concepto.trim(),
        categoria,
        monto: numMonto,
        requiereFactura,
        rfcFactura: rfc.trim().toUpperCase(),
        estado: 'Pendiente',
        ...(fotoBase64 ? { fotoTicketBase64: fotoBase64 } : {}),
        fecha: Timestamp.now(),
      });
      setConcepto('');
      setMonto('');
      setRfc('');
      setFotoBase64(undefined);
      setNewDrawerOpen(false);
      setFeedback('Ticket de gasto registrado correctamente.');
    } catch {
      setFeedback('Error de permisos al crear ticket en Firestore.');
    }
  };

  const badgeForEstado = (st: string) => {
    if (st === 'Reembolsado' || st === 'Aprobado') return 'badge-green';
    if (st === 'Rechazado') return 'badge-red';
    return 'badge-orange';
  };

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && <div className="alert-success">{feedback}</div>}

      <div className="kpi-grid-3">
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Tickets Pendientes</span>
            <Receipt size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value">{totals.pendCount}</div>
          <div className="kpi-sub">Esperando dictamen de Administración</div>
        </div>
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Monto Por Autorizar</span>
            <Receipt size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value">${totals.pendMonto.toFixed(2)}</div>
          <div className="kpi-sub">MXN en revisión</div>
        </div>
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Aprobado / Reembolsado</span>
            <Check size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value kpi-value-success">${totals.aprobMonto.toFixed(2)}</div>
          <div className="kpi-sub">MXN autorizados</div>
        </div>
      </div>

      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group">
            {['ALL', ...GASTO_STATUSES].map((st) => (
              <button
                key={st}
                type="button"
                className={`preset-tab ${statusFilter === st ? 'active' : ''}`}
                onClick={() => setStatusFilter(st)}
              >
                {st === 'ALL' ? `Todos (${gastos.length})` : st}
              </button>
            ))}
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            {gastos.length < 7 && (
              <button
                type="button"
                className="btn btn-outline"
                disabled={seeding}
                onClick={() => void seedDemoGastos()}
              >
                <Sparkles size={15} aria-hidden="true" />
                {seeding ? 'Cargando…' : 'Cargar 7 ejemplos con tickets'}
              </button>
            )}
            <button
              type="button"
              className="btn btn-primary"
              onClick={() => setNewDrawerOpen(true)}
            >
              <Plus size={15} aria-hidden="true" /> Registrar Ticket
            </button>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Colaborador y Obra</th>
                <th>Concepto</th>
                <th>Monto</th>
                <th>Factura</th>
                <th>Estado</th>
                <th className="col-actions">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={7} className="cell-empty">
                    Sin tickets de compra registrados.
                  </td>
                </tr>
              ) : (
                filtered.map((g) => (
                  <tr
                    key={g.id}
                    className="row-clickable"
                    onClick={() => {
                      setDetailTicket(g);
                      setNotaAdmin(g.notaAdmin ?? '');
                    }}
                  >
                    <td className="cell-nowrap num">
                      {g.fecha.toLocaleDateString('es-MX')}
                    </td>
                    <td>
                      <div className="cell-strong">{g.empleadoNombre}</div>
                      <div className="cell-muted">{obraNames.get(g.obraId) ?? g.obraId}</div>
                    </td>
                    <td>
                      <div className="cell-strong">{g.concepto}</div>
                      <div className="cell-muted">{g.categoria}</div>
                    </td>
                    <td className="cell-nowrap num cell-strong">
                      ${g.monto.toFixed(2)}
                    </td>
                    <td className="cell-nowrap">
                      {g.requiereFactura ? (
                        <span className="badge badge-blue">
                          {g.rfcFactura || 'Factura'}
                        </span>
                      ) : (
                        <span className="cell-muted">Reembolso</span>
                      )}
                    </td>
                    <td className="cell-nowrap">
                      {g.estado === 'Pendiente' || g.estado === 'Rechazado' ? (
                        <span className={`badge ${badgeForEstado(g.estado)}`}>{g.estado}</span>
                      ) : (
                        <span className="cell-muted">{g.estado}</span>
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
                          data-tooltip="Ver detalle y foto"
                          aria-label="Ver detalle y foto"
                          onClick={() => {
                            setDetailTicket(g);
                            setNotaAdmin(g.notaAdmin ?? '');
                          }}
                        >
                          <Eye size={16} aria-hidden="true" />
                        </button>
                        <button
                          type="button"
                          className="icon-btn"
                          data-tooltip="Aprobar gasto"
                          aria-label="Aprobar gasto"
                          onClick={() => void updateTicketStatus(g, 'Aprobado')}
                        >
                          <Check size={16} aria-hidden="true" />
                        </button>
                        <div className="overflow-wrap">
                          <button
                            type="button"
                            className="icon-btn"
                            data-tooltip="Más acciones"
                            aria-label="Más acciones"
                            onClick={() => setOpenMenuId(openMenuId === g.id ? null : g.id)}
                          >
                            <MoreHorizontal size={16} aria-hidden="true" />
                          </button>
                          {openMenuId === g.id && (
                            <div className="overflow-menu" role="menu">
                              <button
                                type="button"
                                className="overflow-item"
                                onClick={() => void updateTicketStatus(g, 'Reembolsado')}
                              >
                                <span>Marcar Reembolsado</span>
                              </button>
                              <button
                                type="button"
                                className="overflow-item"
                                onClick={() => void updateTicketStatus(g, 'Rechazado')}
                              >
                                <span>Rechazar ticket</span>
                              </button>
                              <button
                                type="button"
                                className="overflow-item overflow-item-danger"
                                onClick={() => void handleDelete(g)}
                              >
                                <Trash2 size={15} aria-hidden="true" />
                                <span>Eliminar</span>
                              </button>
                            </div>
                          )}
                        </div>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Ticket Detail & Approval Drawer */}
      {detailTicket && (
        <div className="slide-overlay" onClick={() => setDetailTicket(null)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Detalle del ticket"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>{detailTicket.concepto}</h3>
                <div className="ticket-meta">
                  <span className={`badge ${badgeForEstado(detailTicket.estado)}`}>
                    {detailTicket.estado}
                  </span>
                  <span className="badge badge-slate">{detailTicket.categoria}</span>
                  <span className="badge badge-blue">${detailTicket.monto.toFixed(2)} MXN</span>
                </div>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDetailTicket(null)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <div className="slide-body">
              <div className="proposal-section">
                <span className="proposal-label">Solicitante y Obra</span>
                <p className="proposal-text">
                  {detailTicket.empleadoNombre} ({obraNames.get(detailTicket.obraId) ?? detailTicket.obraId})
                </p>
              </div>

              {detailTicket.requiereFactura && (
                <div className="proposal-section">
                  <span className="proposal-label">Facturación</span>
                  <p className="proposal-text">
                    RFC: {detailTicket.rfcFactura || 'Solicitada sin RFC especificado'}
                  </p>
                </div>
              )}

              {toImgSrc(detailTicket.fotoTicketBase64) && (
                <img
                  src={toImgSrc(detailTicket.fotoTicketBase64) ?? ''}
                  alt="Comprobante de compra"
                  className="evidence-img"
                />
              )}

              <div className="form-group">
                <label htmlFor="gt-nota">Nota de Administración / Folio</label>
                <textarea
                  id="gt-nota"
                  className="input"
                  rows={2}
                  value={notaAdmin}
                  onChange={(e) => setNotaAdmin(e.target.value)}
                />
              </div>

              <div className="action-group">
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => void updateTicketStatus(detailTicket, 'Aprobado', notaAdmin)}
                >
                  Aprobar
                </button>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => void updateTicketStatus(detailTicket, 'Reembolsado', notaAdmin)}
                >
                  Reembolsado
                </button>
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => void updateTicketStatus(detailTicket, 'Rechazado', notaAdmin)}
                >
                  Rechazar
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* New Ticket Drawer */}
      {newDrawerOpen && (
        <div className="slide-overlay" onClick={() => setNewDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Registrar ticket de compra"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Nuevo Ticket</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setNewDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreate}>
              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="nt-emp">Colaborador</label>
                  <select
                    id="nt-emp"
                    className="input"
                    value={empId}
                    onChange={(e) => setEmpId(e.target.value)}
                  >
                    <option value="">Administración</option>
                    {empleados.map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.nombre}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="nt-ob">Obra</label>
                  <select
                    id="nt-ob"
                    className="input"
                    value={obraId}
                    onChange={(e) => setObraId(e.target.value)}
                  >
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="nt-con">Concepto de compra</label>
                <input
                  id="nt-con"
                  className="input"
                  placeholder="Ej. Cemento, diésel, tornillería…"
                  value={concepto}
                  onChange={(e) => setConcepto(e.target.value)}
                  required
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="nt-cat">Categoría</label>
                  <select
                    id="nt-cat"
                    className="input"
                    value={categoria}
                    onChange={(e) => setCategoria(e.target.value)}
                  >
                    {GASTO_CATEGORIES.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="nt-mon">Monto (MXN)</label>
                  <input
                    id="nt-mon"
                    type="number"
                    step="0.01"
                    min="1"
                    className="input"
                    value={monto}
                    onChange={(e) => setMonto(e.target.value)}
                    required
                  />
                </div>
              </div>

              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={requiereFactura}
                  onChange={(e) => setRequiereFactura(e.target.checked)}
                />
                <span>Requiere factura fiscal</span>
              </label>

              {requiereFactura && (
                <div className="form-group">
                  <label htmlFor="nt-rfc">RFC de facturación</label>
                  <input
                    id="nt-rfc"
                    className="input"
                    value={rfc}
                    onChange={(e) => setRfc(e.target.value)}
                  />
                </div>
              )}

              <label className="btn btn-outline file-upload-label">
                <Camera size={15} aria-hidden="true" />
                {fotoBase64 ? 'Foto del ticket lista (cambiar)' : 'Subir foto del ticket'}
                <input
                  type="file"
                  accept="image/*"
                  className="sr-only"
                  onChange={(e) => void handleUploadTicketPhoto(e)}
                />
              </label>

              <button type="submit" className="btn btn-primary btn-full">
                Guardar Ticket
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

/* ==================== 5. AVANCES DE OBRA Y PLANEACIÓN ==================== */

const PERIODOS = ['Diario', 'Semanal', 'Mensual'];
const FASES_OBRA = ['Preliminares', 'Cimentación', 'Estructura', 'Albañilería', 'Instalaciones', 'Acabados'];

interface AvancesModuleProps {
  user: WebUser;
  avances: AvanceObra[];
  obras: Obra[];
  missingPermission: boolean;
}

export function AvancesModuleView({
  user,
  avances,
  obras,
  missingPermission,
}: AvancesModuleProps) {
  const [periodoFilter, setPeriodoFilter] = useState('ALL');
  const [obraFilter, setObraFilter] = useState('ALL');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const [obraId, setObraId] = useState(obras[0]?.id ?? 'obra_01');
  const [titulo, setTitulo] = useState('');
  const [fase, setFase] = useState(FASES_OBRA[2]);
  const [periodo, setPeriodo] = useState(PERIODOS[0]);
  const [pctReal, setPctReal] = useState(50);
  const [pctPlan, setPctPlan] = useState(50);
  const [descripcion, setDescripcion] = useState('');
  const [fotoBase64, setFotoBase64] = useState<string | undefined>(undefined);

  const obraNames = useMemo(() => new Map(obras.map((o) => [o.id, o.nombre])), [obras]);

  const filtered = useMemo(
    () =>
      avances.filter((a) => {
        if (periodoFilter !== 'ALL' && a.periodo !== periodoFilter) return false;
        if (obraFilter !== 'ALL' && a.obraId !== obraFilter) return false;
        return true;
      }),
    [avances, periodoFilter, obraFilter],
  );

  const handlePhotoUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const b64 = await compressImageFileToBase64(file, 880, 0.68);
      setFotoBase64(b64);
    } catch {
      setFeedback('No se pudo procesar la foto de avance.');
    }
  };

  const handleCreate = async (e: FormEvent) => {
    e.preventDefault();
    if (!titulo.trim()) return;
    try {
      await addDoc(collection(db, 'avances_obra'), {
        obraId,
        titulo: titulo.trim(),
        fasePlaneacion: fase,
        periodo,
        porcentajeReal: pctReal,
        porcentajePlaneado: pctPlan,
        descripcion: descripcion.trim(),
        reportadoPor: user.displayName,
        ...(fotoBase64 ? { fotoBase64 } : {}),
        fecha: Timestamp.now(),
      });
      setTitulo('');
      setDescripcion('');
      setFotoBase64(undefined);
      setDrawerOpen(false);
      setFeedback('Reporte de avance registrado en Firestore.');
    } catch {
      setFeedback('Error de permisos al guardar avance en Firestore.');
    }
  };

  const handleDelete = async (item: AvanceObra) => {
    if (!window.confirm(`¿Eliminar el reporte ${item.titulo}?`)) return;
    try {
      await deleteDoc(doc(db, 'avances_obra', item.id));
      setFeedback('Reporte de avance eliminado.');
    } catch {
      setFeedback('Error al eliminar reporte.');
    }
  };

  return (
    <div>
      <PermissionsBanner missingPermission={missingPermission} />
      {feedback && <div className="alert-success">{feedback}</div>}

      <div className="card filter-panel">
        <div className="preset-row">
          <div className="action-group">
            <div className="preset-group">
              {['ALL', ...PERIODOS].map((p) => (
                <button
                  key={p}
                  type="button"
                  className={`preset-tab ${periodoFilter === p ? 'active' : ''}`}
                  onClick={() => setPeriodoFilter(p)}
                >
                  {p === 'ALL' ? 'Todos' : p}
                </button>
              ))}
            </div>

            <select
              className="input input-auto"
              value={obraFilter}
              onChange={(e) => setObraFilter(e.target.value)}
              aria-label="Filtrar obra"
            >
              <option value="ALL">Todas las obras</option>
              {obras.map((o) => (
                <option key={o.id} value={o.id}>
                  {o.nombre}
                </option>
              ))}
            </select>
          </div>

          <button type="button" className="btn btn-primary" onClick={() => setDrawerOpen(true)}>
            <Plus size={15} aria-hidden="true" /> Registrar Avance
          </button>
        </div>
      </div>

      {filtered.length === 0 ? (
        <div className="card ticket-empty">
          No hay reportes de avance registrados aún. Captura avances diarios, semanales o mensuales con evidencia fotográfica.
        </div>
      ) : (
        <div className="proposals-grid">
          {filtered.map((a) => {
            const imgSrc = toImgSrc(a.fotoBase64);
            const onTrack = a.porcentajeReal >= a.porcentajePlaneado;
            return (
              <div key={a.id} className="card proposal-card">
                <div className="ticket-head">
                  <h3 className="proposal-title">{a.titulo}</h3>
                  <button
                    type="button"
                    className="icon-btn"
                    data-tooltip="Eliminar reporte"
                    aria-label="Eliminar reporte"
                    onClick={() => void handleDelete(a)}
                  >
                    <Trash2 size={15} aria-hidden="true" />
                  </button>
                </div>

                <div className="ticket-meta">
                  <span className="badge badge-blue">{a.periodo}</span>
                  <span className="badge badge-slate">{a.fasePlaneacion}</span>
                  <span className="badge badge-slate">
                    {obraNames.get(a.obraId) ?? a.obraId}
                  </span>
                  <span className={`badge ${onTrack ? 'badge-green' : 'badge-orange'}`}>
                    Real {a.porcentajeReal}% vs Plan {a.porcentajePlaneado}%
                  </span>
                </div>

                <div className="sdlc-progress-track">
                  <div
                    className="sdlc-progress-fill"
                    style={{ width: `${Math.min(100, Math.max(0, a.porcentajeReal))}%` }}
                  />
                </div>

                {a.descripcion && <p className="proposal-text">{a.descripcion}</p>}

                {imgSrc && (
                  <button
                    type="button"
                    className="photo-thumb-btn"
                    onClick={() => setPhotoPreview(imgSrc)}
                  >
                    <img src={imgSrc} alt={a.titulo} className="evidence-img" />
                  </button>
                )}

                <div className="cell-muted">
                  {a.fecha.toLocaleDateString('es-MX')} ({a.reportadoPor})
                </div>
              </div>
            );
          })}
        </div>
      )}

      {/* New Progress Report Drawer */}
      {drawerOpen && (
        <div className="slide-overlay" onClick={() => setDrawerOpen(false)}>
          <div
            className="slide-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Registrar avance de obra"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="slide-header">
              <div>
                <h3>Nuevo Avance</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => setDrawerOpen(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <form className="slide-body" onSubmit={handleCreate}>
              <div className="form-group">
                <label htmlFor="av-ob">Obra</label>
                <select
                  id="av-ob"
                  className="input"
                  value={obraId}
                  onChange={(e) => setObraId(e.target.value)}
                >
                  {obras.map((o) => (
                    <option key={o.id} value={o.id}>
                      {o.nombre}
                    </option>
                  ))}
                </select>
              </div>

              <div className="form-group">
                <label htmlFor="av-tit">Título del avance</label>
                <input
                  id="av-tit"
                  className="input"
                  placeholder="Ej. Colado de losa nivel 2"
                  value={titulo}
                  onChange={(e) => setTitulo(e.target.value)}
                  required
                />
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="av-fas">Fase de planeación</label>
                  <select
                    id="av-fas"
                    className="input"
                    value={fase}
                    onChange={(e) => setFase(e.target.value)}
                  >
                    {FASES_OBRA.map((f) => (
                      <option key={f} value={f}>
                        {f}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="av-per">Periodo</label>
                  <select
                    id="av-per"
                    className="input"
                    value={periodo}
                    onChange={(e) => setPeriodo(e.target.value)}
                  >
                    {PERIODOS.map((p) => (
                      <option key={p} value={p}>
                        {p}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="form-row-2">
                <div className="form-group">
                  <label htmlFor="av-real">Avance físico real ({pctReal}%)</label>
                  <input
                    id="av-real"
                    type="range"
                    min={0}
                    max={100}
                    value={pctReal}
                    onChange={(e) => setPctReal(Number(e.target.value))}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="av-plan">Avance planeado ({pctPlan}%)</label>
                  <input
                    id="av-plan"
                    type="range"
                    min={0}
                    max={100}
                    value={pctPlan}
                    onChange={(e) => setPctPlan(Number(e.target.value))}
                  />
                </div>
              </div>

              <div className="form-group">
                <label htmlFor="av-desc">Descripción de trabajos realizados</label>
                <textarea
                  id="av-desc"
                  className="input"
                  rows={3}
                  value={descripcion}
                  onChange={(e) => setDescripcion(e.target.value)}
                />
              </div>

              <label className="btn btn-outline file-upload-label">
                <Camera size={15} aria-hidden="true" />
                {fotoBase64 ? 'Evidencia lista (cambiar foto)' : 'Subir foto de avance'}
                <input
                  type="file"
                  accept="image/*"
                  className="sr-only"
                  onChange={(e) => void handlePhotoUpload(e)}
                />
              </label>

              <button type="submit" className="btn btn-primary btn-full">
                Guardar Avance
              </button>
            </form>
          </div>
        </div>
      )}

      {photoPreview && (
        <div className="slide-overlay" onClick={() => setPhotoPreview(null)}>
          <div className="photo-modal" onClick={(e) => e.stopPropagation()}>
            <img src={photoPreview} alt="Evidencia fotográfica de obra" className="photo-modal-img" />
            <button
              type="button"
              className="btn btn-outline btn-full"
              onClick={() => setPhotoPreview(null)}
            >
              Cerrar vista
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
