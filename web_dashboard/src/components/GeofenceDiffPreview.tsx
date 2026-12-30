import { useEffect, useRef } from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import { ArrowRight, MapPin } from 'lucide-react';

interface GeofenceDiffPreviewProps {
  oldLat: number;
  oldLng: number;
  oldRadius: number;
  newLat: number;
  newLng: number;
  newRadius: number;
}

function haversineMeters(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function MiniLeafletMap({
  lat,
  lng,
  radiusMeters,
  maxRadiusForScale,
  color,
}: {
  lat: number;
  lng: number;
  radiusMeters: number;
  maxRadiusForScale: number;
  color: string;
}) {
  const containerRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const el = containerRef.current;
    if (!el) return;

    const map = L.map(el, {
      center: [lat, lng],
      zoom: 16,
      zoomControl: false,
      attributionControl: false,
      dragging: false,
      scrollWheelZoom: false,
      doubleClickZoom: false,
      boxZoom: false,
      keyboard: false,
      touchZoom: false,
    });

    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
    }).addTo(map);

    const safeRadius = Math.max(20, radiusMeters);
    const scaleRadius = Math.max(safeRadius, maxRadiusForScale, 40);

    L.circle([lat, lng], {
      radius: safeRadius,
      color,
      weight: 2,
      fillColor: color,
      fillOpacity: 0.22,
    }).addTo(map);

    L.circleMarker([lat, lng], {
      radius: 5,
      color: '#ffffff',
      weight: 2,
      fillColor: color,
      fillOpacity: 1,
    }).addTo(map);

    // Use a shared invisible reference circle so both thumbnails render at the same zoom scale
    const boundsCircle = L.circle([lat, lng], {
      radius: scaleRadius,
      opacity: 0,
      fillOpacity: 0,
    }).addTo(map);

    const fit = () => {
      map.invalidateSize();
      try {
        map.fitBounds(boundsCircle.getBounds().pad(0.32), { animate: false, maxZoom: 17 });
      } catch {
        map.setView([lat, lng], 16, { animate: false });
      }
    };

    fit();
    const timer = window.setTimeout(fit, 120);

    return () => {
      window.clearTimeout(timer);
      map.remove();
    };
  }, [lat, lng, radiusMeters, maxRadiusForScale, color]);

  return <div ref={containerRef} className="geofence-diff-map-canvas" />;
}

export function GeofenceDiffPreview({
  oldLat,
  oldLng,
  oldRadius,
  newLat,
  newLng,
  newRadius,
}: GeofenceDiffPreviewProps) {
  const shiftMeters = Math.round(haversineMeters(oldLat, oldLng, newLat, newLng));
  const deltaRadius = Math.round(newRadius) - Math.round(oldRadius);
  const maxRadius = Math.max(oldRadius, newRadius);

  return (
    <div className="geofence-diff-shell">
      <div className="geofence-diff-head">
        <span className="geofence-diff-eyebrow">
          <MapPin size={13} aria-hidden="true" /> Vista previa de geocerca
        </span>
        <span className="geofence-diff-summary num">
          {shiftMeters >= 1 ? `Centro movido ${shiftMeters} m` : 'Mismo centro'}
          {' · '}
          {deltaRadius !== 0
            ? `Radio ${deltaRadius > 0 ? '+' : ''}${deltaRadius} m`
            : `Radio ${Math.round(newRadius)} m`}
        </span>
      </div>

      <div className="geofence-diff-grid">
        <div className="geofence-diff-card">
          <div className="geofence-diff-card-head">
            <span className="geofence-diff-tag is-before">ANTES</span>
            <strong className="num">{Math.round(oldRadius)} m</strong>
          </div>
          <MiniLeafletMap
            lat={oldLat}
            lng={oldLng}
            radiusMeters={oldRadius}
            maxRadiusForScale={maxRadius}
            color="#64748b"
          />
          <div className="geofence-diff-coords mono-code">
            {oldLat.toFixed(5)}, {oldLng.toFixed(5)}
          </div>
        </div>

        <div className="geofence-diff-arrow-col" aria-hidden="true">
          <ArrowRight size={16} />
        </div>

        <div className="geofence-diff-card is-after">
          <div className="geofence-diff-card-head">
            <span className="geofence-diff-tag is-after">DESPUÉS</span>
            <strong className="num">{Math.round(newRadius)} m</strong>
          </div>
          <MiniLeafletMap
            lat={newLat}
            lng={newLng}
            radiusMeters={newRadius}
            maxRadiusForScale={maxRadius}
            color="#ea580c"
          />
          <div className="geofence-diff-coords mono-code">
            {newLat.toFixed(5)}, {newLng.toFixed(5)}
          </div>
        </div>
      </div>
    </div>
  );
}
