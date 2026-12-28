import type {
  Asistencia,
  DatePreset,
  Empleado,
  EnrichedAsistencia,
  FilterState,
  Obra,
} from '../types';

export function toDateInputValue(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function getPresetRange(preset: DatePreset): { startDate: string; endDate: string } {
  const now = new Date();
  const end = toDateInputValue(now);

  if (preset === 'today') {
    return { startDate: end, endDate: end };
  }
  if (preset === 'week') {
    const start = new Date(now);
    start.setDate(start.getDate() - 6);
    return { startDate: toDateInputValue(start), endDate: end };
  }
  if (preset === 'month') {
    const start = new Date(now);
    start.setDate(start.getDate() - 29);
    return { startDate: toDateInputValue(start), endDate: end };
  }
  return { startDate: '', endDate: '' };
}

function parseTimeToMinutes(hhmm: string): number {
  const [hStr, mStr] = hhmm.split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (Number.isNaN(h) || Number.isNaN(m)) return 8 * 60;
  return h * 60 + m;
}

export function enrichAsistencias(
  asistencias: Asistencia[],
  empleados: Empleado[],
  obras: Obra[],
): EnrichedAsistencia[] {
  const empMap = new Map(empleados.map((e) => [e.id, e]));
  const obraMap = new Map(obras.map((o) => [o.id, o]));

  return asistencias.map((a) => {
    const emp = empMap.get(a.empleadoId);
    const obra = obraMap.get(a.obraId);
    const expectedTime = obra?.horaEntrada ?? '08:00';
    const expectedMinutes = parseTimeToMinutes(expectedTime);
    const actualMinutes = a.timestamp.getHours() * 60 + a.timestamp.getMinutes();

    // Configurable per-obra check-in tolerance window (before & after entry time)
    const tolAntes = obra?.toleranciaAntesMinutos ?? 15;
    const tolDespues = obra?.toleranciaDespuesMinutos ?? 10;
    const isEntrada = a.tipo === 'ENTRADA';
    const diffMinutes = actualMinutes - expectedMinutes;
    const esRetardo = isEntrada && diffMinutes > tolDespues;
    const esAnticipado = isEntrada && diffMinutes < -tolAntes;

    return {
      ...a,
      obraNombre: obra?.nombre ?? a.obraId,
      puesto: emp?.puesto ?? 'Sin puesto',
      cuadrilla: emp?.cuadrilla ?? 'Sin cuadrilla',
      horaEntradaEsperada: expectedTime,
      esRetardo,
      minutosRetardo: esRetardo ? diffMinutes : 0,
      esAnticipado,
      minutosAnticipado: esAnticipado ? Math.abs(diffMinutes) : 0,
    };
  });
}

export function filterAsistencias(
  records: EnrichedAsistencia[],
  filters: FilterState,
): EnrichedAsistencia[] {
  let startMs: number | null = null;
  let endMs: number | null = null;

  if (filters.preset !== 'all') {
    if (filters.startDate) {
      startMs = new Date(`${filters.startDate}T00:00:00`).getTime();
    }
    if (filters.endDate) {
      endMs = new Date(`${filters.endDate}T23:59:59.999`).getTime();
    }
  }

  return records.filter((r) => {
    const t = r.timestamp.getTime();
    if (startMs !== null && t < startMs) return false;
    if (endMs !== null && t > endMs) return false;
    if (filters.obraId !== 'ALL' && r.obraId !== filters.obraId) return false;
    if (filters.cuadrilla !== 'ALL' && r.cuadrilla !== filters.cuadrilla) return false;
    if (filters.empleadoId !== 'ALL' && r.empleadoId !== filters.empleadoId) return false;
    if (filters.tipo !== 'ALL' && r.tipo !== filters.tipo) return false;
    return true;
  });
}

export interface DashboardMetrics {
  totalRegistros: number;
  totalEntradas: number;
  totalSalidas: number;
  agentesActivos: number;
  puntualidadPct: number;
  totalRetardos: number;
  confianzaPromedio: number;
  distanciaPromedio: number;
  editadosAuditoria: number;
}

export function computeMetrics(records: EnrichedAsistencia[]): DashboardMetrics {
  const totalRegistros = records.length;
  const entradas = records.filter((r) => r.tipo === 'ENTRADA');
  const salidas = records.filter((r) => r.tipo === 'SALIDA');
  const uniqueAgents = new Set(records.map((r) => r.empleadoId)).size;
  const retardos = entradas.filter((r) => r.esRetardo).length;
  const puntualidadPct =
    entradas.length > 0
      ? Number((((entradas.length - retardos) / entradas.length) * 100).toFixed(1))
      : 100;

  const confianzaPromedio =
    totalRegistros > 0
      ? Number(
          (
            records.reduce((acc, r) => acc + r.confianzaFacial, 0) / totalRegistros
          ).toFixed(1),
        )
      : 0;

  const distanciaPromedio =
    totalRegistros > 0
      ? Number(
          (
            records.reduce((acc, r) => acc + r.distanciaMetros, 0) / totalRegistros
          ).toFixed(1),
        )
      : 0;

  const editadosAuditoria = records.filter((r) => Boolean(r.editadoPor)).length;

  return {
    totalRegistros,
    totalEntradas: entradas.length,
    totalSalidas: salidas.length,
    agentesActivos: uniqueAgents,
    puntualidadPct,
    totalRetardos: retardos,
    confianzaPromedio,
    distanciaPromedio,
    editadosAuditoria,
  };
}

export interface TimelinePoint {
  label: string;
  entradas: number;
  salidas: number;
  retardos: number;
}

/**
 * Smart time-series bucketing:
 * - Same-day / "today" -> groups by Hour (06:00, 07:00...)
 * - <= 45 days -> groups by Day (DD/MM)
 * - > 45 days -> groups by Month (MMM YYYY)
 */
export function buildSmartTimeline(
  records: EnrichedAsistencia[],
  filters: FilterState,
): { granularityLabel: string; data: TimelinePoint[] } {
  const isSingleDay =
    filters.preset === 'today' ||
    (filters.startDate !== '' && filters.startDate === filters.endDate);

  let spanDays = 30;
  if (filters.startDate && filters.endDate) {
    const s = new Date(`${filters.startDate}T00:00:00`).getTime();
    const e = new Date(`${filters.endDate}T23:59:59`).getTime();
    spanDays = Math.max(1, Math.ceil((e - s) / (1000 * 60 * 60 * 24)));
  } else if (records.length >= 2) {
    const times = records.map((r) => r.timestamp.getTime());
    const minT = Math.min(...times);
    const maxT = Math.max(...times);
    spanDays = Math.max(1, Math.ceil((maxT - minT) / (1000 * 60 * 60 * 24)));
  }

  const mode: 'hour' | 'day' | 'month' = isSingleDay
    ? 'hour'
    : spanDays > 60
      ? 'month'
      : 'day';

  const map = new Map<string, { sortKey: string; entradas: number; salidas: number; retardos: number }>();

  const monthNames = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

  for (const r of records) {
    const d = r.timestamp;
    let label: string;
    let sortKey: string;
    if (mode === 'hour') {
      const hh = String(d.getHours()).padStart(2, '0');
      label = `${hh}:00`;
      sortKey = hh;
    } else if (mode === 'day') {
      const dd = String(d.getDate()).padStart(2, '0');
      const mm = String(d.getMonth() + 1).padStart(2, '0');
      label = `${dd}/${mm}`;
      sortKey = `${d.getFullYear()}-${mm}-${dd}`;
    } else {
      const mm = String(d.getMonth() + 1).padStart(2, '0');
      label = `${monthNames[d.getMonth()]} ${d.getFullYear()}`;
      sortKey = `${d.getFullYear()}-${mm}`;
    }

    const current = map.get(label) ?? { sortKey, entradas: 0, salidas: 0, retardos: 0 };
    if (r.tipo === 'ENTRADA') {
      current.entradas += 1;
      if (r.esRetardo) current.retardos += 1;
    } else {
      current.salidas += 1;
    }
    map.set(label, current);
  }

  const data = Array.from(map.entries())
    .sort((a, b) => a[1].sortKey.localeCompare(b[1].sortKey))
    .map(([label, v]) => ({
      label,
      entradas: v.entradas,
      salidas: v.salidas,
      retardos: v.retardos,
    }));

  const granularityLabel =
    mode === 'hour'
      ? 'Agrupación automática por Hora'
      : mode === 'day'
        ? 'Agrupación automática por Día'
        : 'Agrupación automática por Mes';

  return { granularityLabel, data };
}

export interface GroupSummary {
  name: string;
  entradas: number;
  salidas: number;
  retardos: number;
  total: number;
  puntualidadPct: number;
  confianzaPromedio: number;
}

export function groupByField(
  records: EnrichedAsistencia[],
  selector: (r: EnrichedAsistencia) => string,
): GroupSummary[] {
  const map = new Map<
    string,
    { entradas: number; salidas: number; retardos: number; confSum: number; total: number }
  >();

  for (const r of records) {
    const key = selector(r);
    const cur = map.get(key) ?? {
      entradas: 0,
      salidas: 0,
      retardos: 0,
      confSum: 0,
      total: 0,
    };
    cur.total += 1;
    cur.confSum += r.confianzaFacial;
    if (r.tipo === 'ENTRADA') {
      cur.entradas += 1;
      if (r.esRetardo) cur.retardos += 1;
    } else {
      cur.salidas += 1;
    }
    map.set(key, cur);
  }

  return Array.from(map.entries())
    .map(([name, v]) => ({
      name,
      entradas: v.entradas,
      salidas: v.salidas,
      retardos: v.retardos,
      total: v.total,
      puntualidadPct:
        v.entradas > 0
          ? Number((((v.entradas - v.retardos) / v.entradas) * 100).toFixed(1))
          : 100,
      confianzaPromedio: Number((v.confSum / v.total).toFixed(1)),
    }))
    .sort((a, b) => b.total - a.total);
}

export function generateSmartInsights(
  metrics: DashboardMetrics,
  byCuadrilla: GroupSummary[],
  byAgent: GroupSummary[],
  byObra: GroupSummary[],
  options?: { includeBiometry?: boolean },
): string[] {
  if (metrics.totalRegistros === 0) {
    return [
      'No se encontraron registros para la combinación de filtros seleccionada. Ajusta el rango de fechas u obra.',
    ];
  }

  const insights: string[] = [];
  const includeBiometry = Boolean(options?.includeBiometry);

  if (byCuadrilla.length > 0) {
    const topCuadrilla = [...byCuadrilla].sort(
      (a, b) => b.puntualidadPct - a.puntualidadPct || b.entradas - a.entradas,
    )[0];
    insights.push(
      `Cuadrilla más puntual: "${topCuadrilla.name}" con ${topCuadrilla.puntualidadPct}% de puntualidad (${topCuadrilla.entradas} entradas).`,
    );
  }

  if (byAgent.length > 0) {
    const topAgent = byAgent[0];
    insights.push(
      includeBiometry
        ? `Mayor actividad registrada: ${topAgent.name} con ${topAgent.total} checadas y ${topAgent.confianzaPromedio}% de confianza facial promedio.`
        : `Mayor actividad registrada: ${topAgent.name} con ${topAgent.total} checadas.`,
    );
  }

  if (metrics.totalRetardos > 0) {
    insights.push(
      `Alerta de puntualidad: se detectaron ${metrics.totalRetardos} retardo(s) fuera de la ventana de tolerancia configurada.`,
    );
  } else if (metrics.totalEntradas > 0) {
    insights.push('Excelente disciplina: 100% de las entradas en este periodo se registraron a tiempo.');
  }

  if (metrics.editadosAuditoria > 0) {
    insights.push(
      `Control interno: ${metrics.editadosAuditoria} registro(s) presentan edición manual auditada por un Administrador.`,
    );
  } else if (byObra.length > 0) {
    insights.push(
      `Obra líder en operación: ${byObra[0].name} concentra ${byObra[0].total} registro(s) con distancia GPS promedio de ${metrics.distanciaPromedio} m.`,
    );
  }

  return insights;
}

export type EventualidadTipo = 'RETARDO' | 'ANTICIPADO' | 'SIN_CHECKOUT' | 'AUDITORIA_60S';

export interface EventualidadItem {
  id: string;
  tipo: EventualidadTipo;
  empleadoNombre: string;
  obraNombre: string;
  detalle: string;
  fecha: Date;
}

export interface EventualidadGrupo {
  key: string;
  label: string;
  items: EventualidadItem[];
  retardos: number;
  anticipados: number;
  sinCheckout: number;
  auditorias: number;
}

function getIsoWeekRangeLabel(d: Date): { key: string; label: string } {
  const copy = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const day = copy.getDay();
  const diffToMon = (day === 0 ? -6 : 1) - day;
  const mon = new Date(copy);
  mon.setDate(copy.getDate() + diffToMon);
  const sun = new Date(mon);
  sun.setDate(mon.getDate() + 6);
  const fmt = (dt: Date) =>
    `${String(dt.getDate()).padStart(2, '0')}/${String(dt.getMonth() + 1).padStart(2, '0')}`;
  const key = `${mon.getFullYear()}-${String(mon.getMonth() + 1).padStart(2, '0')}-${String(mon.getDate()).padStart(2, '0')}`;
  return { key, label: `Semana ${fmt(mon)} – ${fmt(sun)}` };
}

export function buildEventualidadesGrupos(
  records: EnrichedAsistencia[],
  mode: 'day' | 'week',
): EventualidadGrupo[] {
  const items: EventualidadItem[] = [];
  const byWorkerDay = new Map<string, { inRec?: EnrichedAsistencia; hasOut: boolean }>();

  const todayKey = toDateInputValue(new Date());

  for (const r of records) {
    const dayKey = toDateInputValue(r.timestamp);
    const wdKey = `${r.empleadoId}_${dayKey}`;
    const entry = byWorkerDay.get(wdKey) ?? { hasOut: false };
    if (r.tipo === 'ENTRADA') {
      if (!entry.inRec || r.timestamp < entry.inRec.timestamp) {
        entry.inRec = r;
      }
      if (r.esRetardo) {
        items.push({
          id: `ret_${r.id}`,
          tipo: 'RETARDO',
          empleadoNombre: r.empleadoNombre,
          obraNombre: r.obraNombre,
          detalle: `Retardo +${r.minutosRetardo} min (${r.timestamp.toLocaleTimeString('es-MX', {
            hour: '2-digit',
            minute: '2-digit',
          })})`,
          fecha: r.timestamp,
        });
      } else if (r.esAnticipado) {
        items.push({
          id: `ant_${r.id}`,
          tipo: 'ANTICIPADO',
          empleadoNombre: r.empleadoNombre,
          obraNombre: r.obraNombre,
          detalle: `Entrada anticipada -${r.minutosAnticipado ?? 0} min (${r.timestamp.toLocaleTimeString('es-MX', {
            hour: '2-digit',
            minute: '2-digit',
          })})`,
          fecha: r.timestamp,
        });
      }
    } else {
      entry.hasOut = true;
    }

    if (r.requiereAuditoria || r.editadoPor) {
      items.push({
        id: `aud_${r.id}`,
        tipo: 'AUDITORIA_60S',
        empleadoNombre: r.empleadoNombre,
        obraNombre: r.obraNombre,
        detalle: r.requiereAuditoria
          ? `Contingencia 60s (${r.estadoAuditoria ?? 'Pendiente'})`
          : `Registro auditado por ${r.editadoPor}`,
        fecha: r.timestamp,
      });
    }

    byWorkerDay.set(wdKey, entry);
  }

  const nowHour = new Date().getHours();
  for (const [wdKey, info] of byWorkerDay.entries()) {
    if (!info.inRec || info.hasOut) continue;
    const dayKey = wdKey.slice(wdKey.lastIndexOf('_') + 1);
    if (dayKey < todayKey || (dayKey === todayKey && nowHour >= 19)) {
      items.push({
        id: `noout_${info.inRec.id}`,
        tipo: 'SIN_CHECKOUT',
        empleadoNombre: info.inRec.empleadoNombre,
        obraNombre: info.inRec.obraNombre,
        detalle: `Sin registro de salida (entró ${info.inRec.timestamp.toLocaleTimeString('es-MX', {
          hour: '2-digit',
          minute: '2-digit',
        })})`,
        fecha: info.inRec.timestamp,
      });
    }
  }

  const groupMap = new Map<string, EventualidadGrupo>();
  for (const it of items) {
    const { key, label } =
      mode === 'week'
        ? getIsoWeekRangeLabel(it.fecha)
        : {
            key: toDateInputValue(it.fecha),
            label:
              toDateInputValue(it.fecha) === todayKey
                ? `Hoy · ${it.fecha.toLocaleDateString('es-MX', { day: '2-digit', month: 'short' })}`
                : it.fecha.toLocaleDateString('es-MX', {
                    weekday: 'short',
                    day: '2-digit',
                    month: 'short',
                  }),
          };

    const g = groupMap.get(key) ?? {
      key,
      label,
      items: [],
      retardos: 0,
      anticipados: 0,
      sinCheckout: 0,
      auditorias: 0,
    };
    g.items.push(it);
    if (it.tipo === 'RETARDO') g.retardos += 1;
    if (it.tipo === 'ANTICIPADO') g.anticipados += 1;
    if (it.tipo === 'SIN_CHECKOUT') g.sinCheckout += 1;
    if (it.tipo === 'AUDITORIA_60S') g.auditorias += 1;
    groupMap.set(key, g);
  }

  return Array.from(groupMap.values())
    .sort((a, b) => b.key.localeCompare(a.key))
    .map((g) => ({
      ...g,
      items: g.items.sort((a, b) => b.fecha.getTime() - a.fecha.getTime()),
    }));
}
