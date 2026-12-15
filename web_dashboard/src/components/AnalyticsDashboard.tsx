import { useMemo, useState } from 'react';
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
  CheckCircle2,
  Clock,
  FileSpreadsheet,
  Filter,
  RotateCcw,
  ScanFace,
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

const PIE_COLORS = ['#0f2942', '#ea580c', '#16a34a', '#2563eb', '#d97706', '#7c3aed'];

export function AnalyticsDashboard({
  user,
  obras,
  empleados,
  enrichedAsistencias,
}: AnalyticsDashboardProps) {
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
    () => generateSmartInsights(metrics, byCuadrilla, byAgent, byObra),
    [metrics, byCuadrilla, byAgent, byObra],
  );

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
    });
  };

  return (
    <div>
      {/* Smart Filter Panel */}
      <div className="card filter-panel">
        <div className="preset-row">
          <div className="preset-group">
            {(
              [
                ['today', 'Hoy (Día)'],
                ['week', 'Última Semana'],
                ['month', 'Último Mes'],
                ['all', 'Todo el Historial'],
              ] as [DatePreset, string][]
            ).map(([key, label]) => (
              <button
                key={key}
                type="button"
                className={`preset-btn ${filters.preset === key ? 'active' : ''}`}
                onClick={() => applyPreset(key)}
              >
                {label}
              </button>
            ))}
          </div>

          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
            <button type="button" className="btn btn-outline" onClick={resetFilters}>
              <RotateCcw size={16} /> Limpiar
            </button>
            <button
              type="button"
              className="btn btn-success"
              onClick={handleExportExcel}
              disabled={filteredRecords.length === 0}
            >
              <FileSpreadsheet size={17} /> Exportar Excel (.xlsx)
            </button>
          </div>
        </div>

        <div className="filter-grid">
          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Desde</label>
            <input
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

          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Hasta</label>
            <input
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

          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Obra</label>
            <select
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

          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Cuadrilla</label>
            <select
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

          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Agente / Trabajador</label>
            <select
              className="input"
              value={filters.empleadoId}
              onChange={(e) => setFilters((prev) => ({ ...prev, empleadoId: e.target.value }))}
            >
              <option value="ALL">Todos los agentes ({empleados.length})</option>
              {empleados.map((emp) => (
                <option key={emp.id} value={emp.id}>
                  {emp.nombre}
                </option>
              ))}
            </select>
          </div>

          <div className="form-group" style={{ marginBottom: 0 }}>
            <label>Tipo de Checada</label>
            <select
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

      {/* KPIs */}
      <div className="kpi-grid">
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Registros Filtrados</span>
            <Filter size={17} color="#0f2942" />
          </div>
          <div className="kpi-value">{metrics.totalRegistros}</div>
          <div className="kpi-sub">
            {metrics.totalEntradas} entradas · {metrics.totalSalidas} salidas
          </div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Agentes Activos</span>
            <Users size={17} color="#2563eb" />
          </div>
          <div className="kpi-value">{metrics.agentesActivos}</div>
          <div className="kpi-sub">de {empleados.length} registrados en obra</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Puntualidad</span>
            <Clock size={17} color="#16a34a" />
          </div>
          <div className="kpi-value" style={{ color: '#16a34a' }}>
            {metrics.puntualidadPct}%
          </div>
          <div className="kpi-sub">{metrics.totalRetardos} retardo(s) &gt;10 min</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Confianza Biométrica</span>
            <ScanFace size={17} color="#ea580c" />
          </div>
          <div className="kpi-value">{metrics.confianzaPromedio}%</div>
          <div className="kpi-sub">GPS prom: {metrics.distanciaPromedio} m</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Auditoría Manual</span>
            {metrics.editadosAuditoria > 0 ? (
              <AlertTriangle size={17} color="#dc2626" />
            ) : (
              <CheckCircle2 size={17} color="#16a34a" />
            )}
          </div>
          <div
            className="kpi-value"
            style={{ color: metrics.editadosAuditoria > 0 ? '#dc2626' : '#0f2942' }}
          >
            {metrics.editadosAuditoria}
          </div>
          <div className="kpi-sub">Registros con edición auditada</div>
        </div>
      </div>

      {/* Automatic Executive Insights */}
      <div className="insights-box">
        <div className="insights-title">
          <Sparkles size={17} /> Resumen Inteligente del Periodo Seleccionado
        </div>
        <ul className="insights-list">
          {insights.map((text, i) => (
            <li key={i}>{text}</li>
          ))}
        </ul>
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
              <EmptyChartState />
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={byCuadrilla}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                  <XAxis
                    dataKey="name"
                    tick={{ fontSize: 10.5 }}
                    interval={0}
                    tickFormatter={(v: string) => (v.length > 14 ? `${v.slice(0, 14)}…` : v)}
                  />
                  <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                  <Tooltip />
                  <Legend />
                  <Bar dataKey="entradas" name="Entradas" fill="#0f2942" radius={[6, 6, 0, 0]} />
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
              <h3>Actividad por Agente / Trabajador</h3>
              <p>Top 8 agentes con mayor número de registros</p>
            </div>
            <span className="badge badge-green">{byAgent.length} agentes</span>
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

      {/* Detailed Audit Table */}
      <div className="card">
        <div className="chart-card-head">
          <div>
            <h3>Detalle Auditable de Asistencias ({filteredRecords.length})</h3>
            <p>Datos leídos en tiempo real desde Cloud Firestore · exportables a Excel</p>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Fecha y Hora</th>
                <th>Agente</th>
                <th>Cuadrilla / Puesto</th>
                <th>Obra</th>
                <th>Tipo</th>
                <th>Puntualidad</th>
                <th>Biometría / GPS</th>
                <th>Auditoría</th>
              </tr>
            </thead>
            <tbody>
              {filteredRecords.length === 0 ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', padding: 28, color: '#64748b' }}>
                    Sin registros para los filtros seleccionados.
                  </td>
                </tr>
              ) : (
                filteredRecords.slice(0, 150).map((r) => (
                  <tr key={r.id}>
                    <td style={{ whiteSpace: 'nowrap', fontWeight: 700 }}>
                      {r.timestamp.toLocaleDateString('es-MX')}{' '}
                      <span style={{ color: '#475569' }}>
                        {r.timestamp.toLocaleTimeString('es-MX', {
                          hour: '2-digit',
                          minute: '2-digit',
                        })}
                      </span>
                    </td>
                    <td style={{ fontWeight: 800, color: '#0f2942' }}>{r.empleadoNombre}</td>
                    <td>
                      <div style={{ fontWeight: 700 }}>{r.cuadrilla}</div>
                      <div style={{ fontSize: '0.75rem', color: '#64748b' }}>{r.puesto}</div>
                    </td>
                    <td>{r.obraNombre}</td>
                    <td>
                      <span
                        className={`badge ${r.tipo === 'ENTRADA' ? 'badge-green' : 'badge-orange'}`}
                      >
                        {r.tipo}
                      </span>
                    </td>
                    <td>
                      {r.tipo === 'SALIDA' ? (
                        <span className="badge badge-slate">—</span>
                      ) : r.esRetardo ? (
                        <span className="badge badge-red">+{r.minutosRetardo} min</span>
                      ) : (
                        <span className="badge badge-green">A tiempo</span>
                      )}
                    </td>
                    <td style={{ whiteSpace: 'nowrap' }}>
                      <strong>{r.confianzaFacial.toFixed(1)}%</strong> ·{' '}
                      <span style={{ color: '#64748b' }}>{r.distanciaMetros.toFixed(1)}m</span>
                    </td>
                    <td>
                      {r.requiereAuditoria &&
                      (!r.estadoAuditoria || r.estadoAuditoria === 'PENDIENTE_AUDITORIA') ? (
                        <span className="badge badge-red" title={r.motivoExcepcion}>
                          Pendiente Auditoría (60s)
                        </span>
                      ) : r.requiereAuditoria && r.estadoAuditoria === 'APROBADO' ? (
                        <span className="badge badge-green" title={r.motivoAuditoria}>
                          Excepción Aprobada
                        </span>
                      ) : r.requiereAuditoria && r.estadoAuditoria === 'RECHAZADO' ? (
                        <span className="badge badge-red" title={r.motivoAuditoria}>
                          Excepción Rechazada
                        </span>
                      ) : r.editadoPor ? (
                        <span className="badge badge-amber" title={r.motivoAuditoria}>
                          Editado: {r.motivoAuditoria?.slice(0, 26)}
                        </span>
                      ) : (
                        <span className="badge badge-slate">Original</span>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}

function EmptyChartState() {
  return (
    <div
      style={{
        height: '100%',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        color: '#64748b',
        fontSize: '0.88rem',
        fontWeight: 600,
      }}
    >
      No hay datos suficientes para graficar en este rango.
    </div>
  );
}
