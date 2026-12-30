import { useEffect, useMemo, useState } from 'react';
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import {
  AlertTriangle,
  Building2,
  CalendarRange,
  CheckCircle2,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Clock,
  FileSpreadsheet,
  PanelRightClose,
  PanelRightOpen,
  RotateCcw,
  Settings2,
  SlidersHorizontal,
  Sparkles,
  Users,
} from 'lucide-react';
import type {
  DatePreset,
  Empleado,
  EnrichedAsistencia,
  FilterState,
  Obra,
  WebUser,
} from '../types';
import {
  buildSmartTimeline,
  computeMetrics,
  filterAsistencias,
  generateSmartInsights,
  getPresetRange,
  groupByField,
} from '../utils/analytics';
import { exportReportToExcel } from '../utils/excelExport';

interface AnalyticsDashboardProps {
  user: WebUser;
  obras: Obra[];
  empleados: Empleado[];
  enrichedAsistencias: EnrichedAsistencia[];
}

const PIE_COLORS = ['#141414', '#0e7c73', '#4b5563', '#0f766e', '#9a6b1f', '#737373'];
const PAGE_SIZE_OPTIONS = [10, 20, 50, 100] as const;

type AsistenciaColKey = 'cuadrilla' | 'obra' | 'tipo' | 'puntualidad' | 'gps' | 'biometria';

const DEFAULT_ASISTENCIA_COLS: Record<AsistenciaColKey, boolean> = {
  cuadrilla: true,
  obra: true,
  tipo: true,
  puntualidad: true,
  gps: false,
  biometria: false,
};

const ASISTENCIA_COL_STORAGE_KEY = 'cc_asistencias_cols_v1';

const PRESET_LABELS: Record<DatePreset, string> = {
  today: 'Hoy',
  week: 'Última Semana',
  month: 'Último Mes',
  all: 'Todo el Historial',
  custom: 'Rango personalizado',
};

export function AnalyticsDashboard({
  user,
  obras,
  empleados,
  enrichedAsistencias,
}: AnalyticsDashboardProps) {
  const isDev = user.role === 'dev';

  const [filters, setFilters] = useState<FilterState>(() => {
    const { startDate, endDate } = getPresetRange('month');
    return {
      preset: 'month',
      startDate,
      endDate,
      obraId: 'ALL',
      cuadrilla: 'ALL',
      empleadoId: 'ALL',
      tipo: 'ALL',
    };
  });

  // Smooth collapsible UI states (clean & uncluttered by default)
  const [showDateRange, setShowDateRange] = useState(false);
  const [showEntityFilters, setShowEntityFilters] = useState(false);
  const [showInsightsPanel, setShowInsightsPanel] = useState(() =>
    typeof window !== 'undefined' ? window.innerWidth >= 1220 : true,
  );
  const [colMenuOpen, setColMenuOpen] = useState(false);
  const [visibleCols, setVisibleCols] = useState<Record<AsistenciaColKey, boolean>>(() => {
    try {
      const saved = localStorage.getItem(ASISTENCIA_COL_STORAGE_KEY);
      if (saved) {
        return { ...DEFAULT_ASISTENCIA_COLS, ...(JSON.parse(saved) as Partial<Record<AsistenciaColKey, boolean>>) };
      }
    } catch {
      // Ignore storage errors
    }
    return DEFAULT_ASISTENCIA_COLS;
  });

  const toggleCol = (key: AsistenciaColKey) => {
    setVisibleCols((prev) => {
      const next = { ...prev, [key]: !prev[key] };
      try {
        localStorage.setItem(ASISTENCIA_COL_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore storage errors
      }
      return next;
    });
  };

  // Pagination state for Asistencias table (10, 20, 50, 100, or all = 0)
  const [pageSize, setPageSize] = useState<number>(20);
  const [currentPage, setCurrentPage] = useState<number>(1);

  const cuadrillas = useMemo(() => {
    const set = new Set<string>();
    empleados.forEach((e) => {
      if (e.cuadrilla) set.add(e.cuadrilla);
    });
    enrichedAsistencias.forEach((a) => {
      if (a.cuadrilla) set.add(a.cuadrilla);
    });
    return Array.from(set).sort();
  }, [empleados, enrichedAsistencias]);

  const filteredRecords = useMemo(
    () => filterAsistencias(enrichedAsistencias, filters),
    [enrichedAsistencias, filters],
  );

  const metrics = useMemo(() => computeMetrics(filteredRecords), [filteredRecords]);
  const timeline = useMemo(
    () => buildSmartTimeline(filteredRecords, filters),
    [filteredRecords, filters],
  );
  const byCuadrilla = useMemo(
    () => groupByField(filteredRecords, (r) => r.cuadrilla),
    [filteredRecords],
  );
  const byObra = useMemo(
    () => groupByField(filteredRecords, (r) => r.obraNombre),
    [filteredRecords],
  );
  const byAgent = useMemo(
    () => groupByField(filteredRecords, (r) => r.empleadoNombre),
    [filteredRecords],
  );
  const insights = useMemo(
    () =>
      generateSmartInsights(metrics, byCuadrilla, byAgent, byObra, {
        includeBiometry: isDev,
      }),
    [metrics, byCuadrilla, byAgent, byObra, isDev],
  );

  const activeEntityFilterCount = useMemo(() => {
    let count = 0;
    if (filters.obraId !== 'ALL') count++;
    if (filters.cuadrilla !== 'ALL') count++;
    if (filters.empleadoId !== 'ALL') count++;
    if (filters.tipo !== 'ALL') count++;
    return count;
  }, [filters]);

  const totalRecords = filteredRecords.length;
  const effectivePageSize = pageSize <= 0 ? Math.max(1, totalRecords) : pageSize;
  const totalPages = Math.max(1, Math.ceil(totalRecords / effectivePageSize));
  const safePage = Math.min(currentPage, totalPages);

  useEffect(() => {
    setCurrentPage(1);
  }, [filters, pageSize]);

  const paginatedRecords = useMemo(() => {
    if (pageSize <= 0) return filteredRecords;
    const startIdx = (safePage - 1) * pageSize;
    return filteredRecords.slice(startIdx, startIdx + pageSize);
  }, [filteredRecords, pageSize, safePage]);

  const visibleRangeLabel = useMemo(() => {
    if (totalRecords === 0) return '0 registros';
    if (pageSize <= 0) return `1–${totalRecords} de ${totalRecords}`;
    const from = (safePage - 1) * pageSize + 1;
    const to = Math.min(safePage * pageSize, totalRecords);
    return `${from}–${to} de ${totalRecords}`;
  }, [totalRecords, pageSize, safePage]);

  const applyPreset = (preset: DatePreset) => {
    const { startDate, endDate } = getPresetRange(preset);
    setFilters((prev) => ({
      ...prev,
      preset,
      startDate,
      endDate,
    }));
  };

  const resetFilters = () => {
    const { startDate, endDate } = getPresetRange('month');
    setFilters({
      preset: 'month',
      startDate,
      endDate,
      obraId: 'ALL',
      cuadrilla: 'ALL',
      empleadoId: 'ALL',
      tipo: 'ALL',
    });
    setShowDateRange(false);
    setShowEntityFilters(false);
  };

  const handleExportExcel = () => {
    exportReportToExcel({
      records: filteredRecords,
      metrics,
      byCuadrilla,
      byAgent,
      byObra,
      filters,
      exportedBy: `${user.email} (${user.role.toUpperCase()})`,
      includeBiometry: isDev,
    });
  };

  return (
    <div className="analytics-page">
      {/* Clean Minimal Filter Toolbar with Smooth Collapsible Drawers */}
      <div className="card analytics-toolbar-card">
        <div className="analytics-toolbar-top">
          <div className="preset-group" role="tablist" aria-label="Periodo de asistencias">
            {(
              [
                ['today', 'Hoy'],
                ['week', 'Última Semana'],
                ['month', 'Último Mes'],
                ['all', 'Todo el Historial'],
              ] as [DatePreset, string][]
            ).map(([key, label]) => (
              <button
                key={key}
                type="button"
                role="tab"
                aria-selected={filters.preset === key}
                className={`preset-tab ${filters.preset === key ? 'active' : ''}`}
                onClick={() => applyPreset(key)}
              >
                {label}
              </button>
            ))}
          </div>

          <div className="analytics-toolbar-controls">
            <button
              type="button"
              className={`btn btn-outline analytics-toggle-btn ${showDateRange || filters.preset === 'custom' ? 'is-open' : ''}`}
              aria-expanded={showDateRange}
              onClick={() => setShowDateRange((prev) => !prev)}
            >
              <CalendarRange size={15} aria-hidden="true" />
              <span>Fechas</span>
              {filters.preset === 'custom' && (
                <span className="analytics-pill-dot" aria-label="Rango personalizado activo" />
              )}
              <ChevronDown
                size={14}
                aria-hidden="true"
                className={`analytics-chevron ${showDateRange ? 'rotated' : ''}`}
              />
            </button>

            <button
              type="button"
              className={`btn btn-outline analytics-toggle-btn ${showEntityFilters || activeEntityFilterCount > 0 ? 'is-open' : ''}`}
              aria-expanded={showEntityFilters}
              onClick={() => setShowEntityFilters((prev) => !prev)}
            >
              <SlidersHorizontal size={15} aria-hidden="true" />
              <span>Filtros</span>
              {activeEntityFilterCount > 0 && (
                <span className="analytics-count-pill">{activeEntityFilterCount}</span>
              )}
              <ChevronDown
                size={14}
                aria-hidden="true"
                className={`analytics-chevron ${showEntityFilters ? 'rotated' : ''}`}
              />
            </button>

            <button
              type="button"
              className={`btn btn-outline analytics-toggle-btn ${showInsightsPanel ? 'is-open' : ''}`}
              aria-expanded={showInsightsPanel}
              onClick={() => setShowInsightsPanel((prev) => !prev)}
              title={showInsightsPanel ? 'Ocultar resumen inteligente' : 'Mostrar resumen inteligente'}
            >
              {showInsightsPanel ? (
                <PanelRightClose size={15} aria-hidden="true" />
              ) : (
                <PanelRightOpen size={15} aria-hidden="true" />
              )}
              <span>Resumen IA</span>
            </button>

            {(activeEntityFilterCount > 0 || filters.preset !== 'month') && (
              <button
                type="button"
                className="btn btn-outline"
                onClick={resetFilters}
                title="Restablecer filtros"
              >
                <RotateCcw size={15} aria-hidden="true" /> Limpiar
              </button>
            )}

            <button
              type="button"
              className="btn btn-primary"
              onClick={handleExportExcel}
              disabled={filteredRecords.length === 0}
            >
              <FileSpreadsheet size={16} aria-hidden="true" /> Excel (.xlsx)
            </button>
          </div>
        </div>

        {/* Collapsible 1: Date Range (hidden by default to eliminate redundancy with "Hoy") */}
        <div className={`smooth-collapse ${showDateRange ? 'open' : ''}`}>
          <div className="smooth-collapse-inner">
            <div className="analytics-collapse-section">
              <div className="analytics-collapse-head">
                <span className="analytics-collapse-label">Rango personalizado de fechas</span>
                <span className="cell-muted">
                  Activo: {PRESET_LABELS[filters.preset]} ({filters.startDate || 'Inicio'} →{' '}
                  {filters.endDate || 'Hoy'})
                </span>
              </div>
              <div className="analytics-date-grid">
                <div className="form-group form-group-compact">
                  <label htmlFor="filter-start">Desde</label>
                  <input
                    id="filter-start"
                    type="date"
                    className="input"
                    value={filters.startDate}
                    onChange={(e) =>
                      setFilters((prev) => ({
                        ...prev,
                        preset: 'custom',
                        startDate: e.target.value,
                      }))
                    }
                  />
                </div>

                <div className="form-group form-group-compact">
                  <label htmlFor="filter-end">Hasta</label>
                  <input
                    id="filter-end"
                    type="date"
                    className="input"
                    value={filters.endDate}
                    onChange={(e) =>
                      setFilters((prev) => ({
                        ...prev,
                        preset: 'custom',
                        endDate: e.target.value,
                      }))
                    }
                  />
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Collapsible 2: Obra, Cuadrilla, Trabajador & Tipo */}
        <div className={`smooth-collapse ${showEntityFilters ? 'open' : ''}`}>
          <div className="smooth-collapse-inner">
            <div className="analytics-collapse-section">
              <div className="analytics-collapse-head">
                <span className="analytics-collapse-label">
                  Filtrar por obra, cuadrilla y trabajador
                </span>
                {activeEntityFilterCount > 0 && (
                  <button
                    type="button"
                    className="btn-link-subtle"
                    onClick={() =>
                      setFilters((prev) => ({
                        ...prev,
                        obraId: 'ALL',
                        cuadrilla: 'ALL',
                        empleadoId: 'ALL',
                        tipo: 'ALL',
                      }))
                    }
                  >
                    Quitar filtros ({activeEntityFilterCount})
                  </button>
                )}
              </div>
              <div className="analytics-entity-grid">
                <div className="form-group form-group-compact">
                  <label htmlFor="filter-obra">Obra</label>
                  <select
                    id="filter-obra"
                    className="input"
                    value={filters.obraId}
                    onChange={(e) => setFilters((prev) => ({ ...prev, obraId: e.target.value }))}
                  >
                    <option value="ALL">Todas las obras ({obras.length})</option>
                    {obras.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.nombre}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group form-group-compact">
                  <label htmlFor="filter-cuadrilla">Cuadrilla</label>
                  <select
                    id="filter-cuadrilla"
                    className="input"
                    value={filters.cuadrilla}
                    onChange={(e) => setFilters((prev) => ({ ...prev, cuadrilla: e.target.value }))}
                  >
                    <option value="ALL">Todas las cuadrillas</option>
                    {cuadrillas.map((c) => (
                      <option key={c} value={c}>
                        {c}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group form-group-compact">
                  <label htmlFor="filter-agente">Trabajador</label>
                  <select
                    id="filter-agente"
                    className="input"
                    value={filters.empleadoId}
                    onChange={(e) =>
                      setFilters((prev) => ({ ...prev, empleadoId: e.target.value }))
                    }
                  >
                    <option value="ALL">Todos los trabajadores ({empleados.length})</option>
                    {empleados.map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.nombre}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group form-group-compact">
                  <label htmlFor="filter-tipo">Tipo de Checada</label>
                  <select
                    id="filter-tipo"
                    className="input"
                    value={filters.tipo}
                    onChange={(e) =>
                      setFilters((prev) => ({
                        ...prev,
                        tipo: e.target.value as FilterState['tipo'],
                      }))
                    }
                  >
                    <option value="ALL">Entradas y Salidas</option>
                    <option value="ENTRADA">Solo Entradas</option>
                    <option value="SALIDA">Solo Salidas</option>
                  </select>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Main Workspace + Smooth Collapsible Right Side Panel (Resumen Inteligente) */}
      <div className={`analytics-workspace ${showInsightsPanel ? 'with-aside' : 'aside-collapsed'}`}>
        <div className="analytics-main">
          {/* Clean 3-Card KPI Strip (Registros & Biometría removed per UX audit) */}
          <div className="analytics-kpi-strip analytics-kpi-strip-3">
            <div className="kpi-card">
              <div className="kpi-header">
                <span>Puntualidad</span>
                <Clock size={16} aria-hidden="true" />
              </div>
              <div className="kpi-value kpi-value-success">{metrics.puntualidadPct}%</div>
              <div className="kpi-sub">{metrics.totalRetardos} retardo(s) fuera de ventana</div>
            </div>

            <div className="kpi-card">
              <div className="kpi-header">
                <span>Activos</span>
                <Users size={16} aria-hidden="true" />
              </div>
              <div className="kpi-value">{metrics.agentesActivos}</div>
              <div className="kpi-sub">de {empleados.length} en obra</div>
            </div>

            <div className="kpi-card">
              <div className="kpi-header">
                <span>Auditoría</span>
                {metrics.editadosAuditoria > 0 ? (
                  <AlertTriangle size={16} aria-hidden="true" />
                ) : (
                  <CheckCircle2 size={16} aria-hidden="true" />
                )}
              </div>
              <div
                className={`kpi-value ${metrics.editadosAuditoria > 0 ? 'kpi-value-danger' : ''}`}
              >
                {metrics.editadosAuditoria}
              </div>
              <div className="kpi-sub">Ediciones auditadas</div>
            </div>
          </div>

          {/* Smart Interactive Charts */}
          <div className="charts-grid">
            {/* Chart 1: Smart Timeline */}
            <div className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Tendencia de Asistencias</h3>
                  <p>{timeline.granularityLabel}</p>
                </div>
                <span className="badge badge-blue">{timeline.data.length} periodos</span>
              </div>
              <div className="chart-box">
                {timeline.data.length === 0 ? (
                  <EmptyChartState />
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <AreaChart data={timeline.data}>
                      <defs>
                        <linearGradient id="gradEntrada" x1="0" y1="0" x2="0" y2="1">
                          <stop offset="5%" stopColor="#16a34a" stopOpacity={0.35} />
                          <stop offset="95%" stopColor="#16a34a" stopOpacity={0.02} />
                        </linearGradient>
                        <linearGradient id="gradSalida" x1="0" y1="0" x2="0" y2="1">
                          <stop offset="5%" stopColor="#ea580c" stopOpacity={0.35} />
                          <stop offset="95%" stopColor="#ea580c" stopOpacity={0.02} />
                        </linearGradient>
                      </defs>
                      <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                      <XAxis dataKey="label" tick={{ fontSize: 11 }} />
                      <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                      <Tooltip />
                      <Legend />
                      <Area
                        type="monotone"
                        dataKey="entradas"
                        name="Entradas"
                        stroke="#16a34a"
                        strokeWidth={2.5}
                        fill="url(#gradEntrada)"
                      />
                      <Area
                        type="monotone"
                        dataKey="salidas"
                        name="Salidas"
                        stroke="#ea580c"
                        strokeWidth={2.5}
                        fill="url(#gradSalida)"
                      />
                    </AreaChart>
                  </ResponsiveContainer>
                )}
              </div>
            </div>

            {/* Chart 2: By Cuadrilla */}
            <div className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Comparativo por Cuadrilla</h3>
                  <p>Entradas, salidas y retardos por frente de trabajo</p>
                </div>
                <span className="badge badge-slate">{byCuadrilla.length} cuadrillas</span>
              </div>
              <div className="chart-box">
                {byCuadrilla.length === 0 ? (
                  <EmptyChartState onReset={resetFilters} />
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={byCuadrilla} margin={{ bottom: 16 }}>
                      <CartesianGrid strokeDasharray="3 3" stroke="var(--color-rule-2)" />
                      <XAxis
                        dataKey="name"
                        tick={{ fontSize: 10, fill: 'var(--color-muted)' }}
                        interval={byCuadrilla.length > 8 ? 'preserveStartEnd' : 0}
                        angle={byCuadrilla.length > 5 ? -28 : 0}
                        textAnchor={byCuadrilla.length > 5 ? 'end' : 'middle'}
                        height={byCuadrilla.length > 5 ? 54 : 28}
                        tickFormatter={(v: string) => (v.length > 11 ? `${v.slice(0, 11)}…` : v)}
                      />
                      <YAxis allowDecimals={false} tick={{ fontSize: 11, fill: 'var(--color-muted)' }} />
                      <Tooltip />
                      <Legend />
                      <Bar dataKey="entradas" name="Entradas" fill="#2563eb" radius={[6, 6, 0, 0]} />
                      <Bar dataKey="salidas" name="Salidas" fill="#ea580c" radius={[6, 6, 0, 0]} />
                      <Bar dataKey="retardos" name="Retardos" fill="#dc2626" radius={[6, 6, 0, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                )}
              </div>
            </div>

            {/* Chart 3: By Agent */}
            <div className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Actividad por Trabajador</h3>
                  <p>Top 8 trabajadores con mayor número de registros</p>
                </div>
                <span className="badge badge-green">{byAgent.length} trabajadores</span>
              </div>
              <div className="chart-box">
                {byAgent.length === 0 ? (
                  <EmptyChartState />
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={byAgent.slice(0, 8)} layout="vertical" margin={{ left: 16 }}>
                      <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                      <XAxis type="number" allowDecimals={false} tick={{ fontSize: 11 }} />
                      <YAxis
                        type="category"
                        dataKey="name"
                        width={120}
                        tick={{ fontSize: 11 }}
                        tickFormatter={(v: string) => (v.length > 16 ? `${v.slice(0, 16)}…` : v)}
                      />
                      <Tooltip />
                      <Legend />
                      <Bar dataKey="entradas" name="Entradas" stackId="a" fill="#16a34a" />
                      <Bar
                        dataKey="salidas"
                        name="Salidas"
                        stackId="a"
                        fill="#ea580c"
                        radius={[0, 6, 6, 0]}
                      />
                    </BarChart>
                  </ResponsiveContainer>
                )}
              </div>
            </div>

            {/* Chart 4: By Obra */}
            <div className="card">
              <div className="chart-card-head">
                <div>
                  <h3>Distribución Multi-Obra</h3>
                  <p>Participación porcentual por proyecto activo</p>
                </div>
                <Building2 size={18} color="#0f2942" />
              </div>
              <div className="chart-box">
                {byObra.length === 0 ? (
                  <EmptyChartState />
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <PieChart>
                      <Pie
                        data={byObra}
                        dataKey="total"
                        nameKey="name"
                        cx="50%"
                        cy="50%"
                        innerRadius={58}
                        outerRadius={95}
                        paddingAngle={3}
                        label={({ name, percent }) =>
                          `${String(name).slice(0, 16)} (${Math.round((percent ?? 0) * 100)}%)`
                        }
                      >
                        {byObra.map((entry, idx) => (
                          <Cell key={entry.name} fill={PIE_COLORS[idx % PIE_COLORS.length]} />
                        ))}
                      </Pie>
                      <Tooltip />
                    </PieChart>
                  </ResponsiveContainer>
                )}
              </div>
            </div>
          </div>

          {/* Detailed Audit Table + Smooth Page-Size Selector, Column Customizer & Green/Orange Audit Dots */}
          <div className="card">
            <div className="chart-card-head">
              <div>
                <h3>Asistencias ({filteredRecords.length})</h3>
                <p className="audit-legend-line">
                  <span>Mostrando {visibleRangeLabel}</span>
                  <span className="audit-legend-sep">·</span>
                  <span className="audit-legend-item">
                    <span className="audit-dot audit-dot-ok" aria-hidden="true" /> Original
                  </span>
                  <span className="audit-legend-item">
                    <span className="audit-dot audit-dot-edited" aria-hidden="true" /> Auditado
                  </span>
                </p>
              </div>
              <div className="table-head-controls">
                <div className="col-picker-wrap">
                  <button
                    type="button"
                    className={`btn btn-outline col-picker-btn ${colMenuOpen ? 'is-open' : ''}`}
                    onClick={() => setColMenuOpen((prev) => !prev)}
                    aria-expanded={colMenuOpen}
                    title="Configurar columnas visibles"
                  >
                    <Settings2 size={15} aria-hidden="true" />
                    <span>Columnas</span>
                  </button>
                  {colMenuOpen && (
                    <div className="col-picker-popover" role="menu" aria-label="Columnas de asistencias">
                      <div className="col-picker-title">Mostrar columnas</div>
                      {(
                        [
                          ['cuadrilla', 'Cuadrilla y Puesto'],
                          ['obra', 'Obra'],
                          ['tipo', 'Tipo'],
                          ['puntualidad', 'Puntualidad'],
                          ['gps', 'Distancia GPS'],
                          ...(isDev ? ([['biometria', 'Biometría (Dev)']] as [AsistenciaColKey, string][]) : []),
                        ] as [AsistenciaColKey, string][]
                      ).map(([colKey, label]) => (
                        <label key={colKey} className="col-picker-option">
                          <input
                            type="checkbox"
                            checked={visibleCols[colKey]}
                            onChange={() => toggleCol(colKey)}
                          />
                          <span>{label}</span>
                        </label>
                      ))}
                    </div>
                  )}
                </div>

                <div className="page-size-bar" role="group" aria-label="Resultados por página">
                  <span className="page-size-label">Ver:</span>
                  {PAGE_SIZE_OPTIONS.map((size) => (
                    <button
                      key={size}
                      type="button"
                      className={`page-size-chip ${pageSize === size ? 'active' : ''}`}
                      onClick={() => setPageSize(size)}
                    >
                      {size}
                    </button>
                  ))}
                  <button
                    type="button"
                    className={`page-size-chip ${pageSize === 0 ? 'active' : ''}`}
                    onClick={() => setPageSize(0)}
                  >
                    Todos
                  </button>
                </div>
              </div>
            </div>

            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>Fecha y Hora</th>
                    <th>Trabajador</th>
                    {visibleCols.cuadrilla && <th>Cuadrilla y Puesto</th>}
                    {visibleCols.obra && <th>Obra</th>}
                    {visibleCols.tipo && <th>Tipo</th>}
                    {visibleCols.puntualidad && <th>Puntualidad</th>}
                    {visibleCols.gps && <th>GPS</th>}
                    {isDev && visibleCols.biometria && <th>Biometría</th>}
                  </tr>
                </thead>
                <tbody>
                  {paginatedRecords.length === 0 ? (
                    <tr>
                      <td
                        colSpan={
                          2 +
                          (visibleCols.cuadrilla ? 1 : 0) +
                          (visibleCols.obra ? 1 : 0) +
                          (visibleCols.tipo ? 1 : 0) +
                          (visibleCols.puntualidad ? 1 : 0) +
                          (visibleCols.gps ? 1 : 0) +
                          (isDev && visibleCols.biometria ? 1 : 0)
                        }
                        className="cell-empty"
                      >
                        Sin registros para los filtros seleccionados.
                      </td>
                    </tr>
                  ) : (
                    paginatedRecords.map((r) => {
                      const wasAudited = Boolean(r.editadoPor || r.requiereAuditoria);
                      const auditTooltip = r.requiereAuditoria
                        ? `Auditado (${r.estadoAuditoria ?? 'Pendiente'}): ${r.motivoAuditoria ?? r.motivoExcepcion ?? 'Contingencia'}`
                        : r.editadoPor
                          ? `Editado en auditoría por ${r.editadoPor}${r.motivoAuditoria ? ` · ${r.motivoAuditoria}` : ''}`
                          : 'Registro original OK';
                      return (
                        <tr key={r.id}>
                          <td className="cell-nowrap cell-strong num">
                            <span
                              className={`audit-dot ${wasAudited ? 'audit-dot-edited' : 'audit-dot-ok'}`}
                              title={auditTooltip}
                              aria-label={wasAudited ? 'Auditado' : 'Original'}
                            />
                            {r.timestamp.toLocaleDateString('es-MX')}{' '}
                            <span className="cell-muted">
                              {r.timestamp.toLocaleTimeString('es-MX', {
                                hour: '2-digit',
                                minute: '2-digit',
                              })}
                            </span>
                          </td>
                          <td className="cell-strong">{r.empleadoNombre}</td>
                          {visibleCols.cuadrilla && (
                            <td>
                              <div className="cell-strong">{r.cuadrilla}</div>
                              <div className="cell-muted">{r.puesto}</div>
                            </td>
                          )}
                          {visibleCols.obra && <td>{r.obraNombre}</td>}
                          {visibleCols.tipo && <td className="cell-nowrap cell-strong">{r.tipo}</td>}
                          {visibleCols.puntualidad && (
                            <td>
                              {r.tipo === 'SALIDA' ? (
                                <span className="cell-muted">N/A</span>
                              ) : r.esRetardo ? (
                                <span className="badge badge-red">+{r.minutosRetardo} min</span>
                              ) : r.esAnticipado ? (
                                <span className="badge badge-amber">
                                  -{r.minutosAnticipado ?? 0} min · Antes
                                </span>
                              ) : (
                                <span className="cell-muted">A tiempo</span>
                              )}
                            </td>
                          )}
                          {visibleCols.gps && (
                            <td className="cell-nowrap num cell-muted">
                              {r.distanciaMetros.toFixed(1)} m
                            </td>
                          )}
                          {isDev && visibleCols.biometria && (
                            <td className="cell-nowrap num cell-strong">
                              {r.confianzaFacial.toFixed(1)}%
                            </td>
                          )}
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>

            {/* Bottom Pagination Footer */}
            {filteredRecords.length > 0 && (
              <div className="table-pagination-footer">
                <div className="pagination-size-wrap">
                  <label htmlFor="asistencias-page-size" className="cell-muted">
                    Resultados por ventana:
                  </label>
                  <select
                    id="asistencias-page-size"
                    className="input input-auto pagination-select"
                    value={pageSize}
                    onChange={(e) => setPageSize(Number(e.target.value))}
                  >
                    {PAGE_SIZE_OPTIONS.map((size) => (
                      <option key={size} value={size}>
                        {size} por página
                      </option>
                    ))}
                    <option value={0}>Todos ({filteredRecords.length})</option>
                  </select>
                </div>

                <div className="pagination-nav">
                  <span className="cell-muted num">
                    {visibleRangeLabel}
                    {pageSize > 0 ? ` · Página ${safePage} de ${totalPages}` : ''}
                  </span>
                  {pageSize > 0 && totalPages > 1 && (
                    <div className="pagination-btns">
                      <button
                        type="button"
                        className="btn btn-outline pagination-btn"
                        disabled={safePage <= 1}
                        onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
                      >
                        <ChevronLeft size={15} aria-hidden="true" /> Anterior
                      </button>
                      <button
                        type="button"
                        className="btn btn-outline pagination-btn"
                        disabled={safePage >= totalPages}
                        onClick={() => setCurrentPage((p) => Math.min(totalPages, p + 1))}
                      >
                        Siguiente <ChevronRight size={15} aria-hidden="true" />
                      </button>
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Collapsible Right Side Panel: Resumen Inteligente */}
        <aside
          className={`analytics-insights-aside ${showInsightsPanel ? 'open' : 'collapsed'}`}
          aria-label="Resumen inteligente del periodo"
          aria-hidden={!showInsightsPanel}
        >
          <div className="card analytics-insights-card">
            <div className="analytics-aside-head">
              <div className="analytics-aside-title">
                <div className="analytics-aside-icon">
                  <Sparkles size={16} aria-hidden="true" />
                </div>
                <div>
                  <h3>Resumen inteligente</h3>
                  <span className="cell-muted">{PRESET_LABELS[filters.preset]}</span>
                </div>
              </div>
              <button
                type="button"
                className="icon-btn"
                aria-label="Colapsar resumen inteligente"
                data-tooltip="Colapsar panel"
                onClick={() => setShowInsightsPanel(false)}
              >
                <PanelRightClose size={16} aria-hidden="true" />
              </button>
            </div>

            <div className="analytics-aside-mini-stats">
              <div className="analytics-mini-stat">
                <span className="cell-muted">Puntualidad</span>
                <strong className="num">{metrics.puntualidadPct}%</strong>
              </div>
              <div className="analytics-mini-stat">
                <span className="cell-muted">Registros</span>
                <strong className="num">{metrics.totalRegistros}</strong>
              </div>
              <div className="analytics-mini-stat">
                <span className="cell-muted">Retardos</span>
                <strong className="num">{metrics.totalRetardos}</strong>
              </div>
            </div>

            <ul className="analytics-aside-list">
              {insights.map((text, i) => (
                <li key={i} className="analytics-aside-item">
                  <span className="analytics-aside-bullet" aria-hidden="true" />
                  <span>{text}</span>
                </li>
              ))}
            </ul>
          </div>
        </aside>
      </div>
    </div>
  );
}

function EmptyChartState({ onReset }: { onReset?: () => void }) {
  return (
    <div className="chart-empty ui-empty-state">
      <div className="ui-empty-title">Sin registros en este rango</div>
      <div className="ui-empty-sub">
        Ajusta las fechas o quita los filtros activos para ver datos.
      </div>
      {onReset && (
        <button type="button" className="btn btn-outline" onClick={onReset}>
          <RotateCcw size={14} aria-hidden="true" /> Ver último mes
        </button>
      )}
    </div>
  );
}
