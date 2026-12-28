import * as XLSX from 'xlsx';
import type { EnrichedAsistencia, FilterState } from '../types';
import type { DashboardMetrics, GroupSummary } from './analytics';

function formatDate(d: Date): string {
  const dd = String(d.getDate()).padStart(2, '0');
  const mm = String(d.getMonth() + 1).padStart(2, '0');
  const yyyy = d.getFullYear();
  return `${dd}/${mm}/${yyyy}`;
}

function formatTime(d: Date): string {
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  const ss = String(d.getSeconds()).padStart(2, '0');
  return `${hh}:${mm}:${ss}`;
}

export function exportReportToExcel(params: {
  records: EnrichedAsistencia[];
  metrics: DashboardMetrics;
  byCuadrilla: GroupSummary[];
  byAgent: GroupSummary[];
  byObra: GroupSummary[];
  filters: FilterState;
  exportedBy: string;
  includeBiometry?: boolean;
}): void {
  const {
    records,
    metrics,
    byCuadrilla,
    byAgent,
    byObra,
    filters,
    exportedBy,
    includeBiometry = false,
  } = params;

  const wb = XLSX.utils.book_new();

  // Sheet 1: Resumen Ejecutivo
  const summaryRows = [
    ['CONSTRUCTCHECK — REPORTE ANALÍTICO DE ASISTENCIA'],
    ['Generado por', exportedBy],
    ['Fecha de generación', `${formatDate(new Date())} ${formatTime(new Date())}`],
    [
      'Rango aplicado',
      filters.preset === 'all'
        ? 'Todo el historial'
        : `${filters.startDate || 'Inicio'} a ${filters.endDate || 'Hoy'}`,
    ],
    ['Filtro Obra', filters.obraId === 'ALL' ? 'Todas las obras' : filters.obraId],
    ['Filtro Cuadrilla', filters.cuadrilla === 'ALL' ? 'Todas' : filters.cuadrilla],
    ['Filtro Tipo', filters.tipo === 'ALL' ? 'Entradas y Salidas' : filters.tipo],
    [],
    ['INDICADOR CLAVE (KPI)', 'VALOR'],
    ['Total de Registros', metrics.totalRegistros],
    ['Total Entradas', metrics.totalEntradas],
    ['Total Salidas', metrics.totalSalidas],
    ['Agentes / Trabajadores Únicos', metrics.agentesActivos],
    ['Porcentaje de Puntualidad (%)', `${metrics.puntualidadPct}%`],
    ['Total Retardos (>10 min)', metrics.totalRetardos],
    ...(includeBiometry
      ? [['Confianza Biométrica Promedio (%)', `${metrics.confianzaPromedio}%`]]
      : []),
    ['Distancia GPS Promedio (m)', `${metrics.distanciaPromedio} m`],
    ['Registros Editados (Auditoría)', metrics.editadosAuditoria],
  ];
  const wsSummary = XLSX.utils.aoa_to_sheet(summaryRows);
  wsSummary['!cols'] = [{ wch: 36 }, { wch: 36 }];
  XLSX.utils.book_append_sheet(wb, wsSummary, 'Resumen_Ejecutivo');

  // Sheet 2: Detalle Completo de Asistencias
  const detailRows = records.map((r) => ({
    Fecha: formatDate(r.timestamp),
    Hora: formatTime(r.timestamp),
    Agente: r.empleadoNombre,
    Puesto: r.puesto,
    Cuadrilla: r.cuadrilla,
    Obra: r.obraNombre,
    Tipo: r.tipo,
    Puntualidad:
      r.tipo === 'SALIDA'
        ? 'N/A'
        : r.esRetardo
          ? `RETARDO (+${r.minutosRetardo} min)`
          : 'A TIEMPO',
    'Distancia GPS (m)': r.distanciaMetros,
    ...(includeBiometry ? { 'Confianza Facial (%)': r.confianzaFacial } : {}),
    'Estado Sync': r.estadoSync,
    'Revisión Excepcional': r.requiereAuditoria
      ? (r.estadoAuditoria ?? 'PENDIENTE_AUDITORIA')
      : 'Normal',
    'Editado Por': r.editadoPor ?? '',
    'Motivo Auditoría': r.motivoAuditoria ?? r.motivoExcepcion ?? '',
  }));
  const wsDetail = XLSX.utils.json_to_sheet(
    detailRows.length > 0
      ? detailRows
      : [{ Mensaje: 'Sin registros para los filtros seleccionados' }],
  );
  wsDetail['!cols'] = [
    { wch: 12 },
    { wch: 10 },
    { wch: 26 },
    { wch: 20 },
    { wch: 24 },
    { wch: 24 },
    { wch: 11 },
    { wch: 18 },
    { wch: 16 },
    ...(includeBiometry ? [{ wch: 18 }] : []),
    { wch: 15 },
    { wch: 24 },
    { wch: 32 },
  ];
  XLSX.utils.book_append_sheet(wb, wsDetail, 'Detalle_Asistencias');

  // Sheet 3: Resumen por Cuadrilla
  const cuadrillaRows = byCuadrilla.map((c) => ({
    Cuadrilla: c.name,
    Entradas: c.entradas,
    Salidas: c.salidas,
    Retardos: c.retardos,
    'Total Checadas': c.total,
    'Puntualidad (%)': `${c.puntualidadPct}%`,
    ...(includeBiometry ? { 'Confianza Facial Prom (%)': `${c.confianzaPromedio}%` } : {}),
  }));
  const wsCuadrilla = XLSX.utils.json_to_sheet(
    cuadrillaRows.length > 0 ? cuadrillaRows : [{ Mensaje: 'Sin datos' }],
  );
  wsCuadrilla['!cols'] = [
    { wch: 28 },
    { wch: 12 },
    { wch: 12 },
    { wch: 12 },
    { wch: 15 },
    { wch: 16 },
    ...(includeBiometry ? [{ wch: 24 }] : []),
  ];
  XLSX.utils.book_append_sheet(wb, wsCuadrilla, 'Por_Cuadrilla');

  // Sheet 4: Resumen por Agente
  const agentRows = byAgent.map((a) => ({
    Agente: a.name,
    Entradas: a.entradas,
    Salidas: a.salidas,
    Retardos: a.retardos,
    'Total Checadas': a.total,
    'Puntualidad (%)': `${a.puntualidadPct}%`,
    ...(includeBiometry ? { 'Confianza Facial Prom (%)': `${a.confianzaPromedio}%` } : {}),
  }));
  const wsAgent = XLSX.utils.json_to_sheet(
    agentRows.length > 0 ? agentRows : [{ Mensaje: 'Sin datos' }],
  );
  wsAgent['!cols'] = [
    { wch: 28 },
    { wch: 12 },
    { wch: 12 },
    { wch: 12 },
    { wch: 15 },
    { wch: 16 },
    ...(includeBiometry ? [{ wch: 24 }] : []),
  ];
  XLSX.utils.book_append_sheet(wb, wsAgent, 'Por_Agente');

  // Sheet 5: Resumen por Obra
  const obraRows = byObra.map((o) => ({
    Obra: o.name,
    Entradas: o.entradas,
    Salidas: o.salidas,
    Retardos: o.retardos,
    'Total Checadas': o.total,
    'Puntualidad (%)': `${o.puntualidadPct}%`,
    ...(includeBiometry ? { 'Confianza Facial Prom (%)': `${o.confianzaPromedio}%` } : {}),
  }));
  const wsObra = XLSX.utils.json_to_sheet(
    obraRows.length > 0 ? obraRows : [{ Mensaje: 'Sin datos' }],
  );
  wsObra['!cols'] = [
    { wch: 28 },
    { wch: 12 },
    { wch: 12 },
    { wch: 12 },
    { wch: 15 },
    { wch: 16 },
    { wch: 24 },
  ];
  XLSX.utils.book_append_sheet(wb, wsObra, 'Por_Obra');

  const stamp = new Date().toISOString().slice(0, 10);
  XLSX.writeFile(wb, `ConstructCheck_Reporte_${stamp}.xlsx`);
}
