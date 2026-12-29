import { useEffect, useMemo, useRef, useState, type CSSProperties, type FormEvent } from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import { addDoc, collection, doc, setDoc, Timestamp } from 'firebase/firestore';
import {
  AlertTriangle,
  CheckCircle2,
  ExternalLink,
  Layers,
  LocateFixed,
  Maximize2,
  Minimize2,
  Minus,
  Plus,
  Satellite,
  Search,
  ShieldCheck,
  X,
} from 'lucide-react';
import { db, DEFAULT_COMPANY_ID } from '../firebase';
import {
  formatTurnoLabel,
  type CatalogosOperacion,
  type Obra,
  type WebUser,
} from '../types';

interface ObrasGeofenceViewProps {
  user: WebUser;
  obras: Obra[];
  catalogos: CatalogosOperacion;
  selectedObraId: string;
  onSelectObraId: (obraId: string) => void;
}

const DEFAULT_COORDS = {
  lat: 20.5881,
  lng: -100.3899,
};

function shiftHhmm(hhmm: string, deltaMinutes: number): string {
  const [hStr, mStr] = hhmm.split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (Number.isNaN(h) || Number.isNaN(m)) return hhmm;
  const total = ((h * 60 + m + deltaMinutes) % (24 * 60) + 24 * 60) % (24 * 60);
  const hh = String(Math.floor(total / 60)).padStart(2, '0');
  const mm = String(total % 60).padStart(2, '0');
  return `${hh}:${mm}`;
}

const PIN_ICON = L.divIcon({
  className: 'cc-leaflet-pin',
  html: `<div class="cc-map-teardrop-pin" aria-hidden="true">
    <svg viewBox="0 0 36 44" width="36" height="44" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <filter id="ccPinShadow" x="-25%" y="-15%" width="150%" height="150%">
          <feDropShadow dx="0" dy="3" stdDeviation="2.5" flood-color="#000000" flood-opacity="0.38" />
        </filter>
      </defs>
      <path d="M18 2C9.716 2 3 8.716 3 17c0 10.65 13.06 23.22 14.23 24.31a1.12 1.12 0 0 0 1.54 0C19.94 40.22 33 27.65 33 17 33 8.716 26.284 2 18 2z" fill="#ea4335" stroke="#ffffff" stroke-width="2.2" filter="url(#ccPinShadow)" />
      <circle cx="18" cy="16.5" r="5.5" fill="#ffffff" />
    </svg>
  </div>`,
  iconSize: [36, 44],
  iconAnchor: [18, 42],
});

export function ObrasGeofenceView({
  user,
  obras,
  catalogos,
  selectedObraId,
  onSelectObraId,
}: ObrasGeofenceViewProps) {
  const isAdmin = user.role === 'admin';

  const selectedObra = useMemo(
    () => obras.find((o) => o.id === selectedObraId) ?? obras[0] ?? null,
    [obras, selectedObraId],
  );
  const obraNombre = selectedObra?.nombre ?? '';

  // Editable form state
  const [lat, setLat] = useState<number>(selectedObra?.latitud ?? DEFAULT_COORDS.lat);
  const [lng, setLng] = useState<number>(selectedObra?.longitud ?? DEFAULT_COORDS.lng);
  const [radioMetros, setRadioMetros] = useState<number>(selectedObra?.radioMetros ?? 100);
  const [horaEntrada, setHoraEntrada] = useState<string>(selectedObra?.horaEntrada ?? '08:00');
  const [horaSalida, setHoraSalida] = useState<string>(selectedObra?.horaSalida ?? '17:00');
  const [toleranciaAntesMinutos, setToleranciaAntesMinutos] = useState<number>(
    selectedObra?.toleranciaAntesMinutos ?? 15,
  );
  const [toleranciaDespuesMinutos, setToleranciaDespuesMinutos] = useState<number>(
    selectedObra?.toleranciaDespuesMinutos ?? 10,
  );

  // Map UI controls
  const [satelliteMode, setSatelliteMode] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [searching, setSearching] = useState(false);
  const [locatingGps, setLocatingGps] = useState(false);
  const [mapNote, setMapNote] = useState<string | null>(null);

  // Save & confirmation pop-up
  const [showConfirmModal, setShowConfirmModal] = useState(false);
  const [saving, setSaving] = useState(false);
  const [feedback, setFeedback] = useState<{ kind: 'success' | 'error'; text: string } | null>(
    null,
  );

  // Leaflet refs
  const mapContainerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markerRef = useRef<L.Marker | null>(null);
  const circleRef = useRef<L.Circle | null>(null);
  const tileLayerRef = useRef<L.TileLayer | null>(null);

  // Sync form when selected obra changes
  useEffect(() => {
    if (!selectedObra) return;
    if (selectedObra.id !== selectedObraId) {
      onSelectObraId(selectedObra.id);
    }
    setLat(selectedObra.latitud);
    setLng(selectedObra.longitud);
    setRadioMetros(selectedObra.radioMetros);
    setHoraEntrada(selectedObra.horaEntrada);
    setHoraSalida(selectedObra.horaSalida);
    setToleranciaAntesMinutos(selectedObra.toleranciaAntesMinutos ?? 15);
    setToleranciaDespuesMinutos(selectedObra.toleranciaDespuesMinutos ?? 10);
  }, [selectedObra?.id]); // eslint-disable-line react-hooks/exhaustive-deps

  // Initialize Leaflet map once
  useEffect(() => {
    const el = mapContainerRef.current;
    if (!el || mapRef.current) return;

    const map = L.map(el, {
      center: [lat, lng],
      zoom: 16,
      zoomControl: true,
    });

    const initialLayer = L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; OpenStreetMap',
    }).addTo(map);

    const circle = L.circle([lat, lng], {
      radius: radioMetros,
      color: '#6366f1',
      fillColor: '#6366f1',
      fillOpacity: 0.18,
      weight: 2,
    }).addTo(map);

    const marker = L.marker([lat, lng], {
      icon: PIN_ICON,
      draggable: true,
    }).addTo(map);

    marker.on('dragend', () => {
      const pos = marker.getLatLng();
      setLat(Number(pos.lat.toFixed(6)));
      setLng(Number(pos.lng.toFixed(6)));
    });

    map.on('click', (e: L.LeafletMouseEvent) => {
      setLat(Number(e.latlng.lat.toFixed(6)));
      setLng(Number(e.latlng.lng.toFixed(6)));
    });

    mapRef.current = map;
    markerRef.current = marker;
    circleRef.current = circle;
    tileLayerRef.current = initialLayer;

    return () => {
      map.remove();
      mapRef.current = null;
      markerRef.current = null;
      circleRef.current = null;
      tileLayerRef.current = null;
    };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  // Keep marker, circle, and camera synced with lat/lng/radius
  useEffect(() => {
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;
    markerRef.current?.setLatLng([lat, lng]);
    circleRef.current?.setLatLng([lat, lng]);
    circleRef.current?.setRadius(Math.max(30, Math.min(1000, radioMetros)));
    if (mapRef.current) {
      const curr = mapRef.current.getCenter();
      if (Math.abs(curr.lat - lat) > 0.0005 || Math.abs(curr.lng - lng) > 0.0005) {
        mapRef.current.panTo([lat, lng], { animate: true });
      }
    }
  }, [lat, lng, radioMetros]);

  // Switch tile layer between OSM and Esri Satellite
  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (tileLayerRef.current) {
      map.removeLayer(tileLayerRef.current);
    }
    const url = satelliteMode
      ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    const attribution = satelliteMode
      ? 'Tiles &copy; Esri'
      : '&copy; OpenStreetMap';
    tileLayerRef.current = L.tileLayer(url, { maxZoom: 19, attribution }).addTo(map);
  }, [satelliteMode]);

  // Invalidate map size cleanly when toggling fullscreen mode
  useEffect(() => {
    const timer = window.setTimeout(() => {
      mapRef.current?.invalidateSize();
      if (Number.isFinite(lat) && Number.isFinite(lng)) {
        mapRef.current?.setView([lat, lng], mapRef.current.getZoom(), { animate: false });
      }
    }, 120);
    return () => window.clearTimeout(timer);
  }, [isFullscreen, lat, lng]);

  // Escape key closes fullscreen or confirmation modal
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        if (showConfirmModal) {
          setShowConfirmModal(false);
        } else if (isFullscreen) {
          setIsFullscreen(false);
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isFullscreen, showConfirmModal]);

  const handleSearchAddress = async (e?: FormEvent) => {
    e?.preventDefault();
    const q = searchQuery.trim();
    if (q.length < 3) return;
    setSearching(true);
    setMapNote(null);
    try {
      const resp = await fetch(
        `https://nominatim.openstreetmap.org/search?format=json&limit=1&q=${encodeURIComponent(q)}`,
      );
      if (resp.ok) {
        const list = (await resp.json()) as Array<{
          lat: string;
          lon: string;
          display_name?: string;
        }>;
        if (list.length > 0) {
          const nextLat = Number(Number(list[0].lat).toFixed(6));
          const nextLng = Number(Number(list[0].lon).toFixed(6));
          if (Number.isFinite(nextLat) && Number.isFinite(nextLng)) {
            setLat(nextLat);
            setLng(nextLng);
            mapRef.current?.setView([nextLat, nextLng], 16.5, { animate: true });
            setMapNote(list[0].display_name ?? 'Ubicación encontrada.');
            setSearching(false);
            return;
          }
        }
      }
      setMapNote(`Sin resultados para "${q}".`);
    } catch {
      setMapNote('No se pudo buscar la dirección en este momento.');
    } finally {
      setSearching(false);
    }
  };

  const handleUseRealLocation = () => {
    if (!navigator.geolocation) {
      setMapNote('Tu navegador no soporta geolocalización GPS.');
      return;
    }
    setLocatingGps(true);
    setMapNote(null);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const nextLat = Number(pos.coords.latitude.toFixed(6));
        const nextLng = Number(pos.coords.longitude.toFixed(6));
        setLat(nextLat);
        setLng(nextLng);
        mapRef.current?.setView([nextLat, nextLng], 17, { animate: true });
        setMapNote(null);
        setLocatingGps(false);
      },
      (err) => {
        setMapNote(
          err.code === err.PERMISSION_DENIED
            ? 'Permiso de ubicación denegado en el navegador.'
            : 'No se pudo obtener tu ubicación GPS ahora.',
        );
        setLocatingGps(false);
      },
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 0 },
    );
  };

  const hasChanges = useMemo(() => {
    if (!selectedObra) return false;
    return (
      Math.abs(lat - selectedObra.latitud) > 0.000005 ||
      Math.abs(lng - selectedObra.longitud) > 0.000005 ||
      Math.round(radioMetros) !== Math.round(selectedObra.radioMetros) ||
      horaEntrada !== selectedObra.horaEntrada ||
      horaSalida !== selectedObra.horaSalida ||
      Math.round(toleranciaAntesMinutos) !== (selectedObra.toleranciaAntesMinutos ?? 15) ||
      Math.round(toleranciaDespuesMinutos) !== (selectedObra.toleranciaDespuesMinutos ?? 10)
    );
  }, [
    selectedObra,
    lat,
    lng,
    radioMetros,
    horaEntrada,
    horaSalida,
    toleranciaAntesMinutos,
    toleranciaDespuesMinutos,
  ]);

  const handleOpenConfirm = () => {
    setFeedback(null);
    if (!selectedObra) {
      setFeedback({ kind: 'error', text: 'Selecciona una obra válida.' });
      return;
    }
    if (!Number.isFinite(lat) || lat < -90 || lat > 90 || !Number.isFinite(lng) || lng < -180 || lng > 180) {
      setFeedback({ kind: 'error', text: 'Las coordenadas de latitud o longitud no son válidas.' });
      return;
    }
    setShowConfirmModal(true);
  };

  const handleConfirmSave = async () => {
    if (!selectedObra) return;
    setSaving(true);
    setFeedback(null);

    const safeRadius = Math.max(30, Math.min(1000, Math.round(radioMetros)));
    const safeEntrada = horaEntrada.trim() || '08:00';
    const safeSalida = horaSalida.trim() || '17:00';
    const safeTolAntes = Math.max(0, Math.min(180, Math.round(toleranciaAntesMinutos)));
    const safeTolDespues = Math.max(0, Math.min(180, Math.round(toleranciaDespuesMinutos)));

    try {
      if (isAdmin) {
        const nextLat = Number(lat.toFixed(6));
        const nextLng = Number(lng.toFixed(6));
        const diffs: string[] = [];
        if (
          Math.abs(nextLat - selectedObra.latitud) > 0.00001 ||
          Math.abs(nextLng - selectedObra.longitud) > 0.00001
        ) {
          diffs.push(`Ubicación Check-In actualizada (${nextLat.toFixed(5)}, ${nextLng.toFixed(5)})`);
        }
        if (Math.round(selectedObra.radioMetros) !== safeRadius) {
          diffs.push(`Radio de geocerca: ${Math.round(selectedObra.radioMetros)} m → ${safeRadius} m`);
        }
        if (selectedObra.horaEntrada !== safeEntrada || selectedObra.horaSalida !== safeSalida) {
          diffs.push(
            `Horario laboral: ${selectedObra.horaEntrada}–${selectedObra.horaSalida} → ${safeEntrada}–${safeSalida}`,
          );
        }
        if (
          (selectedObra.toleranciaAntesMinutos ?? 15) !== safeTolAntes ||
          (selectedObra.toleranciaDespuesMinutos ?? 10) !== safeTolDespues
        ) {
          diffs.push(
            `Tolerancia Check-In: -${selectedObra.toleranciaAntesMinutos ?? 15}/+${selectedObra.toleranciaDespuesMinutos ?? 10} min → -${safeTolAntes}/+${safeTolDespues} min`,
          );
        }

        await setDoc(
          doc(db, 'obras', selectedObra.id),
          {
            id: selectedObra.id,
            companyId: DEFAULT_COMPANY_ID,
            nombre: selectedObra.nombre,
            latitud: nextLat,
            longitud: nextLng,
            radioMetros: safeRadius,
            horaEntrada: safeEntrada,
            horaSalida: safeSalida,
            toleranciaAntesMinutos: safeTolAntes,
            toleranciaDespuesMinutos: safeTolDespues,
          },
          { merge: true },
        );

        if (diffs.length > 0) {
          try {
            await addDoc(collection(db, 'avisos_cambio'), {
              companyId: DEFAULT_COMPANY_ID,
              tipo: 'OBRA_CAMBIO',
              obraId: selectedObra.id,
              obraNombre: selectedObra.nombre,
              titulo: 'Cambios en configuración de obra',
              detalles: diffs,
              creadoPor: user.displayName || 'Administrador',
              fecha: Timestamp.now(),
              requiereSupervisor: true,
              requiereTrabajador: false,
              leidoPorSupervisor: false,
              leidoPorTrabajador: false,
            });
          } catch {
            // Primary obra save succeeded; notice emission is best-effort.
          }
        }

        setShowConfirmModal(false);
        setFeedback({
          kind: 'success',
          text: `Parámetros de "${selectedObra.nombre}" actualizados y aviso enviado al Supervisor.`,
        });
      } else {
        await addDoc(collection(db, 'solicitudes_cambio'), {
          tipo: 'OBRA_CONFIG',
          obraId: selectedObra.id,
          targetId: selectedObra.id,
          obraNombre: selectedObra.nombre,
          resumen: `Propuesta desde Dev: ubicación (${lat.toFixed(5)}, ${lng.toFixed(5)}) · ${safeRadius} m · ${safeEntrada}–${safeSalida} · Ventana -${safeTolAntes}/+${safeTolDespues} min`,
          datosAnteriores: {
            latitud: selectedObra.latitud,
            longitud: selectedObra.longitud,
            radioMetros: selectedObra.radioMetros,
            horaEntrada: selectedObra.horaEntrada,
            horaSalida: selectedObra.horaSalida,
            toleranciaAntesMinutos: selectedObra.toleranciaAntesMinutos ?? 15,
            toleranciaDespuesMinutos: selectedObra.toleranciaDespuesMinutos ?? 10,
          },
          datosPropuestos: {
            nombre: selectedObra.nombre,
            latitud: Number(lat.toFixed(6)),
            longitud: Number(lng.toFixed(6)),
            radioMetros: safeRadius,
            horaEntrada: safeEntrada,
            horaSalida: safeSalida,
            toleranciaAntesMinutos: safeTolAntes,
            toleranciaDespuesMinutos: safeTolDespues,
          },
          solicitadoPor: user.displayName,
          solicitadoPorUid: user.uid,
          estado: 'PENDIENTE',
          fechaSolicitud: Timestamp.now(),
        });
        setShowConfirmModal(false);
        setFeedback({
          kind: 'success',
          text: 'Propuesta enviada a Aprobaciones. Solo el Administrador puede aplicar el cambio directo.',
        });
      }
    } catch (err) {
      setShowConfirmModal(false);
      setFeedback({
        kind: 'error',
        text: `No se pudo guardar el cambio (${err instanceof Error ? err.message : 'Error de permisos'}).`,
      });
    } finally {
      setSaving(false);
    }
  };

  const googleMapsUrl = `https://www.google.com/maps/search/?api=1&query=${lat.toFixed(6)},${lng.toFixed(6)}`;
  const clampedRadio = Math.min(500, Math.max(30, Math.round(radioMetros)));
  const radioProgress = ((clampedRadio - 30) / (500 - 30)) * 100;
  const safeAntesPreview = Math.max(0, Math.min(180, Math.round(toleranciaAntesMinutos || 0)));
  const safeDespuesPreview = Math.max(0, Math.min(180, Math.round(toleranciaDespuesMinutos || 0)));
  const validWindowStart = shiftHhmm(horaEntrada, -safeAntesPreview);
  const validWindowEnd = shiftHhmm(horaEntrada, safeDespuesPreview);

  return (
    <div className="geo-page">
      {feedback && (
        <div className={feedback.kind === 'success' ? 'alert-success' : 'alert-error'}>
          {feedback.text}
        </div>
      )}

      {/* Main Split Layout: Map + Controls */}
      <div className="geo-layout">
        {/* Interactive Map Card (supports seamless Fullscreen expansion with GPS button ALWAYS visible) */}
        <div className={`card geo-map-card ${isFullscreen ? 'geo-map-fullscreen' : ''}`}>
          <div className="geo-map-toolbar">
            <form className="geo-search-form" onSubmit={(e) => void handleSearchAddress(e)}>
              <Search size={16} aria-hidden="true" className="geo-search-icon" />
              <input
                type="text"
                className="input geo-search-input"
                placeholder="Buscar calle, colonia o ciudad…"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
              />
              <button type="submit" className="btn btn-outline" disabled={searching}>
                {searching ? 'Buscando…' : 'Buscar'}
              </button>
            </form>

            <div className="geo-toolbar-actions">
              <button
                type="button"
                className="btn btn-outline"
                onClick={handleUseRealLocation}
                disabled={locatingGps}
                title="Centrar en mi ubicación real (GPS)"
              >
                <LocateFixed size={15} aria-hidden="true" />
                <span>{locatingGps ? 'Ubicando…' : 'Mi ubicación real'}</span>
              </button>

              <button
                type="button"
                className="btn btn-outline"
                onClick={() => setSatelliteMode((prev) => !prev)}
                title={satelliteMode ? 'Cambiar a vista de calles' : 'Cambiar a vista satelital'}
              >
                {satelliteMode ? (
                  <>
                    <Layers size={15} aria-hidden="true" /> Calles
                  </>
                ) : (
                  <>
                    <Satellite size={15} aria-hidden="true" /> Satélite
                  </>
                )}
              </button>

              <a
                href={googleMapsUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="btn btn-outline"
                title="Abrir coordenadas en Google Maps"
              >
                <ExternalLink size={15} aria-hidden="true" /> Maps
              </a>

              <button
                type="button"
                className="btn btn-outline"
                onClick={() => setIsFullscreen((prev) => !prev)}
                title={isFullscreen ? 'Salir de pantalla completa' : 'Ver mapa en pantalla completa'}
              >
                {isFullscreen ? (
                  <>
                    <Minimize2 size={15} aria-hidden="true" /> Salir
                  </>
                ) : (
                  <>
                    <Maximize2 size={15} aria-hidden="true" /> Pantalla completa
                  </>
                )}
              </button>
            </div>
          </div>

          {mapNote && <div className="geo-map-note">{mapNote}</div>}

          <div
            className={`geo-map-viewport ${satelliteMode ? 'geo-map-satellite' : 'geo-map-streets'}`}
          >
            <div ref={mapContainerRef} className="geo-leaflet-host" />

            <div className="geo-map-pill">
              Haz clic o arrastra el pin · Radio {Math.round(radioMetros)} m
            </div>

            {/* Floating real-GPS button inside viewport — ALWAYS visible in compact AND fullscreen */}
            <button
              type="button"
              className="geo-floating-gps-btn"
              onClick={handleUseRealLocation}
              disabled={locatingGps}
              title="Mostrar mi ubicación real (GPS)"
              aria-label="Mostrar mi ubicación real"
            >
              <LocateFixed size={18} aria-hidden="true" />
            </button>
          </div>

          {isFullscreen && (
            <div className="geo-fullscreen-footer">
              <span className="mono-code">
                {lat.toFixed(6)}, {lng.toFixed(6)} · {Math.round(radioMetros)} m
              </span>
              <div className="action-group">
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={handleUseRealLocation}
                  disabled={locatingGps}
                >
                  <LocateFixed size={15} aria-hidden="true" />
                  {locatingGps ? 'Ubicando…' : 'Mi ubicación real'}
                </button>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => {
                    setIsFullscreen(false);
                    handleOpenConfirm();
                  }}
                >
                  <CheckCircle2 size={15} aria-hidden="true" />
                  {isAdmin ? 'Guardar' : 'Proponer cambio'}
                </button>
              </div>
            </div>
          )}
        </div>

        {/* Side Parameters Form (Obra selector moved to topbar) */}
        <div className="card geo-form-card">
          <h3>Parámetros de Check-In</h3>

          <div className="form-group">
            <div className="geo-slider-head">
              <label htmlFor="geo-radio">Radio de geocerca</label>
              <span className="badge badge-blue num">{clampedRadio} m</span>
            </div>
            <div className="geo-slider-control">
              <button
                type="button"
                className="geo-step-btn"
                aria-label="Reducir radio 10 metros"
                disabled={clampedRadio <= 30}
                onClick={() => setRadioMetros(Math.max(30, clampedRadio - 10))}
              >
                <Minus size={15} aria-hidden="true" />
              </button>
              <input
                id="geo-radio"
                type="range"
                min={30}
                max={500}
                step={10}
                value={clampedRadio}
                onChange={(e) => setRadioMetros(Number(e.target.value))}
                className="geo-range"
                style={{ '--range-progress': `${radioProgress}%` } as CSSProperties}
              />
              <button
                type="button"
                className="geo-step-btn"
                aria-label="Aumentar radio 10 metros"
                disabled={clampedRadio >= 500}
                onClick={() => setRadioMetros(Math.min(500, clampedRadio + 10))}
              >
                <Plus size={15} aria-hidden="true" />
              </button>
            </div>
            <div className="geo-slider-ticks" aria-hidden="true">
              <span>30 m</span>
              <span>250 m</span>
              <span>500 m</span>
            </div>
          </div>

          <div className="form-row-2">
            <div className="form-group">
              <label htmlFor="geo-lat">Latitud</label>
              <input
                id="geo-lat"
                type="number"
                step="0.000001"
                className="input num"
                value={lat}
                onChange={(e) => setLat(Number(e.target.value))}
              />
            </div>
            <div className="form-group">
              <label htmlFor="geo-lng">Longitud</label>
              <input
                id="geo-lng"
                type="number"
                step="0.000001"
                className="input num"
                value={lng}
                onChange={(e) => setLng(Number(e.target.value))}
              />
            </div>
          </div>

          <div className="form-group">
            <label htmlFor="geo-turno">Turno</label>
            <select
              id="geo-turno"
              className="input"
              value={
                catalogos.turnos.find(
                  (t) => t.horaEntrada === horaEntrada && t.horaSalida === horaSalida,
                )?.id ?? ''
              }
              onChange={(e) => {
                const chosen = catalogos.turnos.find((t) => t.id === e.target.value);
                if (chosen) {
                  setHoraEntrada(chosen.horaEntrada);
                  setHoraSalida(chosen.horaSalida);
                }
              }}
            >
              {!catalogos.turnos.some(
                (t) => t.horaEntrada === horaEntrada && t.horaSalida === horaSalida,
              ) && (
                <option value="">
                  Actual ({horaEntrada}–{horaSalida})
                </option>
              )}
              {catalogos.turnos.map((t) => (
                <option key={t.id} value={t.id}>
                  {formatTurnoLabel(t)}
                </option>
              ))}
            </select>
          </div>

          <div className="form-row-2">
            <div className="form-group">
              <label htmlFor="geo-entrada">Entrada</label>
              <input
                id="geo-entrada"
                type="time"
                className="input"
                value={horaEntrada}
                readOnly
              />
            </div>
            <div className="form-group">
              <label htmlFor="geo-salida">Salida</label>
              <input
                id="geo-salida"
                type="time"
                className="input"
                value={horaSalida}
                readOnly
              />
            </div>
          </div>

          <div className="geo-tolerance-box">
            <div className="geo-slider-head">
              <span className="geo-tolerance-title">Tolerancia Check-In</span>
              <span className="badge badge-green num">
                {validWindowStart} – {validWindowEnd}
              </span>
            </div>
            <div className="form-row-2">
              <div className="form-group" style={{ marginBottom: 0 }}>
                <label htmlFor="geo-tol-antes">Antes (min)</label>
                <input
                  id="geo-tol-antes"
                  type="number"
                  min={0}
                  max={180}
                  className="input num"
                  value={toleranciaAntesMinutos}
                  onChange={(e) =>
                    setToleranciaAntesMinutos(
                      Math.max(0, Math.min(180, Number(e.target.value) || 0)),
                    )
                  }
                />
              </div>
              <div className="form-group" style={{ marginBottom: 0 }}>
                <label htmlFor="geo-tol-despues">Después / Late (min)</label>
                <input
                  id="geo-tol-despues"
                  type="number"
                  min={0}
                  max={180}
                  className="input num"
                  value={toleranciaDespuesMinutos}
                  onChange={(e) =>
                    setToleranciaDespuesMinutos(
                      Math.max(0, Math.min(180, Number(e.target.value) || 0)),
                    )
                  }
                />
              </div>
            </div>
          </div>

          <div className="geo-form-actions">
            <button
              type="button"
              className="btn btn-primary btn-full"
              onClick={handleOpenConfirm}
              disabled={!selectedObra || saving}
            >
              <ShieldCheck size={16} aria-hidden="true" />
              {isAdmin ? 'Guardar' : 'Proponer cambio'}
            </button>

            {selectedObra && hasChanges && (
              <button
                type="button"
                className="btn btn-outline btn-full"
                onClick={() => {
                  setLat(selectedObra.latitud);
                  setLng(selectedObra.longitud);
                  setRadioMetros(selectedObra.radioMetros);
                  setHoraEntrada(selectedObra.horaEntrada);
                  setHoraSalida(selectedObra.horaSalida);
                  setToleranciaAntesMinutos(selectedObra.toleranciaAntesMinutos ?? 15);
                  setToleranciaDespuesMinutos(selectedObra.toleranciaDespuesMinutos ?? 10);
                }}
              >
                Restaurar
              </button>
            )}
          </div>
        </div>
      </div>

      {/* Confirmation Pop-up Modal */}
      {showConfirmModal && selectedObra && (
        <div
          className="geo-modal-backdrop"
          onClick={() => !saving && setShowConfirmModal(false)}
        >
          <div
            className="geo-confirm-modal"
            role="dialog"
            aria-modal="true"
            aria-label="Confirmar cambio de ubicación de Check-In"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="geo-confirm-head">
              <div className="geo-confirm-title-wrap">
                <div className="geo-confirm-icon">
                  <AlertTriangle size={20} aria-hidden="true" />
                </div>
                <div>
                  <h3>
                    {isAdmin
                      ? 'Confirmar cambio de Check-In'
                      : 'Enviar propuesta al Administrador'}
                  </h3>
                  <p className="cell-muted">
                    {isAdmin
                      ? 'Este cambio se aplicará de inmediato sin requerir autorización de otra persona.'
                      : 'La configuración actual permanecerá intacta hasta que el Administrador la apruebe.'}
                  </p>
                </div>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Cerrar"
                onClick={() => !saving && setShowConfirmModal(false)}
              >
                <X size={18} aria-hidden="true" />
              </button>
            </div>

            <div className="geo-diff-box">
              <div className="geo-diff-row">
                <span className="cell-muted">Obra</span>
                <strong>{obraNombre}</strong>
              </div>
              <div className="geo-diff-row">
                <span className="cell-muted">Coordenadas actuales</span>
                <span className="mono-code">
                  {selectedObra.latitud.toFixed(6)}, {selectedObra.longitud.toFixed(6)}
                </span>
              </div>
              <div className="geo-diff-row">
                <span className="cell-muted">Nuevas coordenadas</span>
                <span className="mono-code geo-diff-new">
                  {lat.toFixed(6)}, {lng.toFixed(6)}
                </span>
              </div>
              <div className="geo-diff-row">
                <span className="cell-muted">Radio de geocerca</span>
                <span>
                  {selectedObra.radioMetros} m → <strong>{Math.round(radioMetros)} m</strong>
                </span>
              </div>
              <div className="geo-diff-row">
                <span className="cell-muted">Horario</span>
                <span>
                  {selectedObra.horaEntrada}–{selectedObra.horaSalida} →{' '}
                  <strong>
                    {horaEntrada}–{horaSalida}
                  </strong>
                </span>
              </div>
              <div className="geo-diff-row">
                <span className="cell-muted">Ventana Check-In</span>
                <span>
                  -{selectedObra.toleranciaAntesMinutos ?? 15} / +
                  {selectedObra.toleranciaDespuesMinutos ?? 10} min →{' '}
                  <strong>
                    {validWindowStart} – {validWindowEnd}
                  </strong>
                </span>
              </div>
            </div>

            <div className="geo-confirm-actions">
              <button
                type="button"
                className="btn btn-outline"
                disabled={saving}
                onClick={() => setShowConfirmModal(false)}
              >
                Cancelar
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={saving}
                onClick={() => void handleConfirmSave()}
              >
                <CheckCircle2 size={16} aria-hidden="true" />
                {saving
                  ? 'Guardando…'
                  : isAdmin
                    ? 'Sí, aplicar ahora'
                    : 'Enviar a aprobación'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
