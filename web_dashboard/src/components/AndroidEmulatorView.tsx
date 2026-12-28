import { useEffect, useMemo, useState } from 'react';
import {
  ExternalLink,
  Keyboard,
  RefreshCw,
  RotateCw,
  Smartphone,
  Tablet,
  Wifi,
  BatteryFull,
  Signal,
  AlertCircle,
} from 'lucide-react';

interface DevicePreset {
  id: string;
  label: string;
  shortLabel: string;
  width: number;
  height: number;
  isTablet?: boolean;
}

interface PreviewMeta {
  version: string;
  commit: string;
  branch: string;
  builtAt: string;
}

const DEVICE_PRESETS: DevicePreset[] = [
  { id: 'pixel8', label: 'Pixel 8', shortLabel: '393×851', width: 393, height: 851 },
  { id: 's24', label: 'Galaxy S24', shortLabel: '360×780', width: 360, height: 780 },
  { id: 'compact', label: 'Obra Compacto', shortLabel: '360×640', width: 360, height: 640 },
  {
    id: 'tablet',
    label: 'Tablet Obra',
    shortLabel: '768×1024',
    width: 768,
    height: 1024,
    isTablet: true,
  },
];

const QUICK_ROUTES: { label: string; route: string }[] = [
  { label: 'Inicio', route: '/' },
  { label: 'Quiosco', route: '/kiosco' },
  { label: 'Login', route: '/login' },
  { label: 'Supervisor', route: '/supervisor' },
  { label: 'Admin Hub', route: '/admin' },
  { label: 'Gasto', route: '/gastos/nuevo' },
];

const KEYBOARD_ROWS = [
  ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
  ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
  ['⇧', 'z', 'x', 'c', 'v', 'b', 'n', 'm', '⌫'],
];

export function AndroidEmulatorView() {
  const [presetId, setPresetId] = useState<string>('pixel8');
  const [landscape, setLandscape] = useState(false);
  const [scale, setScale] = useState<number>(0.82);
  const [simulateKeyboard, setSimulateKeyboard] = useState(false);
  const [activeRoute, setActiveRoute] = useState<string>('/');
  const [reloadNonce, setReloadNonce] = useState<number>(() => Date.now());
  const [clock, setClock] = useState<string>(() =>
    new Date().toLocaleTimeString('es-MX', { hour: '2-digit', minute: '2-digit' }),
  );
  const [meta, setMeta] = useState<PreviewMeta | null>(null);
  const [previewMissing, setPreviewMissing] = useState(false);

  const preset = useMemo(
    () => DEVICE_PRESETS.find((d) => d.id === presetId) ?? DEVICE_PRESETS[0],
    [presetId],
  );

  useEffect(() => {
    const timer = window.setInterval(() => {
      setClock(
        new Date().toLocaleTimeString('es-MX', { hour: '2-digit', minute: '2-digit' }),
      );
    }, 30000);
    return () => window.clearInterval(timer);
  }, []);

  useEffect(() => {
    let cancelled = false;
    fetch(`/app-preview/preview-meta.json?t=${Date.now()}`, { cache: 'no-store' })
      .then(async (res) => {
        if (!res.ok) throw new Error('missing');
        const contentType = res.headers.get('content-type') ?? '';
        if (!contentType.includes('application/json')) throw new Error('not-json');
        return (await res.json()) as PreviewMeta;
      })
      .then((data) => {
        if (!cancelled) {
          setMeta(data);
          setPreviewMissing(false);
        }
      })
      .catch(() => {
        if (!cancelled) {
          setMeta(null);
          // Also check if index.html exists directly
          fetch('/app-preview/flutter_bootstrap.js', { method: 'HEAD' })
            .then((r) => {
              if (!cancelled) setPreviewMissing(!r.ok);
            })
            .catch(() => {
              if (!cancelled) setPreviewMissing(true);
            });
        }
      });
    return () => {
      cancelled = true;
    };
  }, [reloadNonce]);

  const frameWidth = landscape ? preset.height : preset.width;
  const frameHeight = landscape ? preset.width : preset.height;
  const keyboardHeight = simulateKeyboard ? Math.round(frameHeight * 0.34) : 0;
  const viewportHeight = Math.max(240, frameHeight - keyboardHeight);

  const iframeSrc = `/app-preview/index.html?v=${meta?.commit ?? 'live'}&t=${reloadNonce}#${activeRoute}`;

  const handleReload = () => {
    setReloadNonce(Date.now());
  };

  const handleRouteJump = (route: string) => {
    setActiveRoute(route);
    setReloadNonce(Date.now());
  };

  const formattedBuildDate = useMemo(() => {
    if (!meta?.builtAt) return null;
    const d = new Date(meta.builtAt);
    if (Number.isNaN(d.getTime())) return meta.builtAt;
    return d.toLocaleString('es-MX', {
      day: '2-digit',
      month: 'short',
      hour: '2-digit',
      minute: '2-digit',
    });
  }, [meta]);

  return (
    <div className="emu-layout">
      {/* LEFT / CENTER: Interactive Android Phone Chassis */}
      <section className="emu-stage-card">
        <div className="emu-stage-toolbar">
          <div className="emu-stage-meta">
            <span className="emu-live-dot" aria-hidden="true" />
            <strong>{preset.label}</strong>
            <span className="emu-dim-text">
              {frameWidth} × {frameHeight}px · Android
            </span>
          </div>

          <div className="emu-toolbar-actions">
            <button
              type="button"
              className={`emu-tool-btn ${simulateKeyboard ? 'active' : ''}`}
              onClick={() => setSimulateKeyboard((v) => !v)}
              title="Simular teclado Android desplegado"
            >
              <Keyboard size={15} aria-hidden="true" />
              <span>Teclado</span>
            </button>
            <button
              type="button"
              className={`emu-tool-btn ${landscape ? 'active' : ''}`}
              onClick={() => setLandscape((v) => !v)}
              title="Rotar pantalla"
            >
              <RotateCw size={15} aria-hidden="true" />
              <span>Rotar</span>
            </button>
            <button
              type="button"
              className="emu-tool-btn"
              onClick={handleReload}
              title="Recargar aplicación"
            >
              <RefreshCw size={15} aria-hidden="true" />
              <span>Recargar</span>
            </button>
            <a
              className="emu-tool-btn"
              href={iframeSrc}
              target="_blank"
              rel="noreferrer"
              title="Abrir vista previa en pestaña nueva"
            >
              <ExternalLink size={15} aria-hidden="true" />
              <span>Abrir</span>
            </a>
          </div>
        </div>

        <div className="emu-canvas-wrap">
          {previewMissing ? (
            <div className="emu-missing-box">
              <AlertCircle size={28} aria-hidden="true" />
              <h3>Vista previa móvil aún no compilada</h3>
              <p>
                Compila la app Flutter para web en <code>web_dashboard/public/app-preview</code> o
                despliega desde GitHub Actions para ver los cambios en vivo aquí.
              </p>
              <code>npm run build:with-preview</code>
            </div>
          ) : (
            <div
              className="emu-scale-holder"
              style={{
                width: Math.round((frameWidth + 24) * scale),
                height: Math.round((frameHeight + 68) * scale),
              }}
            >
              <div
                className={`emu-phone-shell ${preset.isTablet ? 'is-tablet' : ''}`}
                style={{
                  width: frameWidth + 24,
                  transform: `scale(${scale})`,
                  transformOrigin: 'top left',
                }}
              >
                {/* Android Status Bar + Punch-hole Camera */}
                <div className="emu-status-bar">
                  <span className="emu-status-clock">{clock}</span>
                  <span className="emu-punch-hole" aria-hidden="true" />
                  <span className="emu-status-icons" aria-hidden="true">
                    <Signal size={12} />
                    <Wifi size={12} />
                    <BatteryFull size={13} />
                  </span>
                </div>

                {/* Real Flutter Web App Viewport */}
                <div
                  className="emu-screen"
                  style={{ width: frameWidth, height: frameHeight }}
                >
                  <iframe
                    key={iframeSrc}
                    src={iframeSrc}
                    title="Emulador Android ConstructCheck"
                    className="emu-iframe"
                    style={{ width: frameWidth, height: viewportHeight }}
                    allow="geolocation; camera"
                  />

                  {simulateKeyboard && (
                    <div
                      className="emu-soft-keyboard"
                      style={{ height: keyboardHeight }}
                      aria-label="Teclado Android simulado"
                    >
                      <div className="emu-kb-header">
                        <span>Teclado Android simulado</span>
                        <button
                          type="button"
                          className="emu-kb-hide"
                          onClick={() => setSimulateKeyboard(false)}
                        >
                          Ocultar
                        </button>
                      </div>
                      <div className="emu-kb-rows">
                        {KEYBOARD_ROWS.map((row, idx) => (
                          <div key={idx} className="emu-kb-row">
                            {row.map((key) => (
                              <span key={key} className="emu-kb-key">
                                {key}
                              </span>
                            ))}
                          </div>
                        ))}
                        <div className="emu-kb-row">
                          <span className="emu-kb-key emu-kb-wide">?123</span>
                          <span className="emu-kb-key emu-kb-space">espacio</span>
                          <span className="emu-kb-key emu-kb-wide">↵</span>
                        </div>
                      </div>
                    </div>
                  )}
                </div>

                {/* Android Gesture Navigation Pill */}
                <div className="emu-nav-bar">
                  <button
                    type="button"
                    className="emu-gesture-pill"
                    onClick={() => handleRouteJump('/')}
                    title="Ir al Inicio de la app"
                    aria-label="Ir al Inicio de la app"
                  />
                </div>
              </div>
            </div>
          )}
        </div>
      </section>

      {/* RIGHT: Compact Dev Controls & Build Info */}
      <aside className="emu-side-column">
        <div className="emu-panel-card">
          <div className="emu-panel-title">Build en vivo</div>
          {meta ? (
            <dl className="emu-meta-list">
              <div>
                <dt>Versión</dt>
                <dd>
                  <code>v{meta.version}</code>
                </dd>
              </div>
              <div>
                <dt>Commit</dt>
                <dd>
                  <code>{meta.commit}</code> ({meta.branch})
                </dd>
              </div>
              <div>
                <dt>Compilado</dt>
                <dd>{formattedBuildDate}</dd>
              </div>
            </dl>
          ) : (
            <p className="emu-panel-note">
              Cargando información de compilación de la app móvil…
            </p>
          )}
        </div>

        <div className="emu-panel-card">
          <div className="emu-panel-title">Dispositivo</div>
          <div className="emu-preset-grid">
            {DEVICE_PRESETS.map((d) => (
              <button
                key={d.id}
                type="button"
                className={`emu-preset-btn ${presetId === d.id ? 'active' : ''}`}
                onClick={() => {
                  setPresetId(d.id);
                  if (d.isTablet) setScale(0.62);
                  else setScale(0.82);
                }}
              >
                {d.isTablet ? (
                  <Tablet size={15} aria-hidden="true" />
                ) : (
                  <Smartphone size={15} aria-hidden="true" />
                )}
                <span>{d.label}</span>
                <small>{d.shortLabel}</small>
              </button>
            ))}
          </div>

          <div className="emu-scale-row">
            <span>Zoom</span>
            <div className="emu-scale-pills">
              {[0.65, 0.82, 1].map((s) => (
                <button
                  key={s}
                  type="button"
                  className={`emu-pill-btn ${Math.abs(scale - s) < 0.02 ? 'active' : ''}`}
                  onClick={() => setScale(s)}
                >
                  {Math.round(s * 100)}%
                </button>
              ))}
            </div>
          </div>
        </div>

        <div className="emu-panel-card">
          <div className="emu-panel-title">Ir a pantalla</div>
          <div className="emu-route-grid">
            {QUICK_ROUTES.map((item) => (
              <button
                key={item.route}
                type="button"
                className={`emu-route-btn ${activeRoute === item.route ? 'active' : ''}`}
                onClick={() => handleRouteJump(item.route)}
              >
                {item.label}
              </button>
            ))}
          </div>
        </div>

        <div className="emu-panel-card">
          <div className="emu-panel-title">Qué puedes probar aquí</div>
          <p className="emu-panel-note">
            Esta vista ejecuta tu app Flutter real conectada a Firebase: diseño del index,
            panel lateral, cambio Cosmic Light / Dusk, sesiones, módulos de Supervisor y Admin, y
            comportamiento con teclado. El escáner biométrico 3D (cámara ML Kit) sigue
            requiriendo un Android físico.
          </p>
        </div>
      </aside>
    </div>
  );
}
