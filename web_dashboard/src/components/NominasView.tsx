import { useMemo, useState } from 'react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Legend,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import * as XLSX from 'xlsx';
import {
  ChevronRight,
  Clock,
  DollarSign,
  FileSpreadsheet,
  HardHat,
  Timer,
} from 'lucide-react';
import type {
  Asistencia,
  Empleado,
  Obra,
  SolicitudTiempoExtra,
  WebUser,
} from '../types';
import { toDateInputValue } from '../utils/analytics';
import { OvertimeDetailModal } from './OvertimeDetailModal';

interface NominasViewProps {
  user: WebUser;
  obras: Obra[];
  empleados: Empleado[];
  asistencias: Asistencia[];
  solicitudesTiempoExtra: SolicitudTiempoExtra[];
}

type NominaPeriod = 'week' | 'fortnight' | 'month' | 'custom';

function parseHhmmMin(hhmm: string, fallback: number): number {
  const [hStr, mStr] = hhmm.split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (Number.isNaN(h) || Number.isNaN(m)) return fallback;
  return h * 60 + m;
}

function getPeriodRange(period: NominaPeriod): { start: string; end: string } {
  const now = new Date();
  const end = toDateInputValue(now);
  const startDt = new Date(now);
  if (period === 'week') {
    const day = startDt.getDay();
    const diffToMon = day === 0 ? -6 : 1 - day;
    startDt.setDate(startDt.getDate() + diffToMon);
  } else if (period === 'fortnight') {
    startDt.setDate(startDt.getDate() - 13);
  } else {
    startDt.setDate(startDt.getDate() - 29);
  }
  return { start: toDateInputValue(startDt), end };
}

interface WorkerNominaRow {
  empleado: Empleado;
  obraNombre: string;
  diasTrabajados: number;
  horasNormales: number;
  horasExtraAprobadas: number;
  horasExtraPendientes: number;
  salarioDiario: number;
  pagoBase: number;
  pagoTiempoExtra: number;
  totalPagar: number;
}

export function NominasView({
  user,
  obras,
  empleados,
  asistencias,
  solicitudesTiempoExtra,
}: NominasViewProps) {
  const [period, setPeriod] = useState<NominaPeriod>('week');
  const [startDate, setStartDate] = useState<string>(() => getPeriodRange('week').start);
  const [endDate, setEndDate] = useState<string>(() => getPeriodRange('week').end);
  const [obraFilter, setObraFilter] = useState<string>('ALL');
  const [otStatusFilter, setOtStatusFilter] = useState<'PENDIENTES' | 'TODAS'>('PENDIENTES');
  const [otMinHours, setOtMinHours] = useState<number>(0);
  const [selectedOt, setSelectedOt] = useState<SolicitudTiempoExtra | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);

  const obraMap = useMemo(() => new Map(obras.map((o) => [o.id, o])), [obras]);

  const selectPeriod = (next: NominaPeriod) => {
    setPeriod(next);
    if (next !== 'custom') {
      const r = getPeriodRange(next);
      setStartDate(r.start);
      setEndDate(r.end);
    }
  };

  const filteredAsistencias = useMemo(() => {
    const startMs = startDate ? new Date(`${startDate}T00:00:00`).getTime() : 0;
    const endMs = endDate ? new Date(`${endDate}T23:59:59.999`).getTime() : Number.MAX_SAFE_INTEGER;
    return asistencias.filter((a) => {
      const t = a.timestamp.getTime();
      if (t < startMs || t > endMs) return false;
      if (obraFilter !== 'ALL' && a.obraId !== obraFilter) return false;
      return true;
    });
  }, [asistencias, startDate, endDate, obraFilter]);

  const filteredSolicitudesOt = useMemo(() => {
    return solicitudesTiempoExtra.filter((s) => {
      if (startDate && s.fechaClave < startDate) return false;
      if (endDate && s.fechaClave > endDate) return false;
      if (obraFilter !== 'ALL' && s.obraId !== obraFilter) return false;
      return true;
    });
  }, [solicitudesTiempoExtra, startDate, endDate, obraFilter]);

  const workerRows = useMemo<WorkerNominaRow[]>(() => {
    const targetEmps = empleados.filter(
      (e) => e.activo && (obraFilter === 'ALL' || e.obraId === obraFilter),
    );

    // Group regular attendances per worker per day
    const regByEmpDay = new Map<string, Map<string, { firstIn?: Date; lastOut?: Date }>>();
    for (const a of filteredAsistencias) {
      if (a.esTiempoExtra) continue;
      const dayKey = toDateInputValue(a.timestamp);
      let empDays = regByEmpDay.get(a.empleadoId);
      if (!empDays) {
        empDays = new Map();
        regByEmpDay.set(a.empleadoId, empDays);
      }
      const cur = empDays.get(dayKey) ?? {};
      if (a.tipo === 'ENTRADA') {
        if (!cur.firstIn || a.timestamp < cur.firstIn) cur.firstIn = a.timestamp;
      } else {
        if (!cur.lastOut || a.timestamp > cur.lastOut) cur.lastOut = a.timestamp;
      }
      empDays.set(dayKey, cur);
    }

    // Group overtime requests per worker
    const otApprovedByEmp = new Map<string, number>();
    const otPendingByEmp = new Map<string, number>();
    for (const s of filteredSolicitudesOt) {
      if (s.estado === 'APROBADO') {
        otApprovedByEmp.set(s.empleadoId, (otApprovedByEmp.get(s.empleadoId) ?? 0) + s.horasExtra);
      } else if (s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN') {
        otPendingByEmp.set(s.empleadoId, (otPendingByEmp.get(s.empleadoId) ?? 0) + s.horasExtra);
      }
    }

    return targetEmps
      .map((emp) => {
        const obra = obraMap.get(emp.obraId);
        const shiftMin = Math.max(
          240,
          parseHhmmMin(obra?.horaSalida ?? '17:00', 17 * 60) -
            parseHhmmMin(obra?.horaEntrada ?? '08:00', 8 * 60),
        );
        const shiftHours = shiftMin / 60;

        const daysMap = regByEmpDay.get(emp.id);
        let diasTrabajados = 0;
        let horasNormales = 0;

        if (daysMap) {
          for (const d of daysMap.values()) {
            if (!d.firstIn) continue;
            diasTrabajados += 1;
            if (d.lastOut && d.lastOut > d.firstIn) {
              const rawH = (d.lastOut.getTime() - d.firstIn.getTime()) / (1000 * 60 * 60);
              horasNormales += Math.min(rawH, shiftHours);
            } else {
              // Half-shift credit if missing check-out until audited
              horasNormales += shiftHours * 0.5;
            }
          }
        }

        const horasExtraAprobadas = Number((otApprovedByEmp.get(emp.id) ?? 0).toFixed(2));
        const horasExtraPendientes = Number((otPendingByEmp.get(emp.id) ?? 0).toFixed(2));

        const targetDays = emp.diasLaborablesSemana ?? 6;
        const salarioDiario =
          emp.salarioDiario && emp.salarioDiario > 0
            ? emp.salarioDiario
            : emp.pagoSemanal && emp.pagoSemanal > 0
              ? Number((emp.pagoSemanal / targetDays).toFixed(2))
              : 480;

        const tarifaHora = salarioDiario / 8;
        const pagoBase = Number((diasTrabajados * salarioDiario).toFixed(2));
        // Double pay per overtime hour (LFT estándar)
        const pagoTiempoExtra = Number((horasExtraAprobadas * tarifaHora * 2).toFixed(2));
        const totalPagar = Number((pagoBase + pagoTiempoExtra).toFixed(2));

        return {
          empleado: emp,
          obraNombre: obra?.nombre ?? emp.obraId,
          diasTrabajados,
          horasNormales: Number(horasNormales.toFixed(1)),
          horasExtraAprobadas,
          horasExtraPendientes,
          salarioDiario,
          pagoBase,
          pagoTiempoExtra,
          totalPagar,
        };
      })
      .sort((a, b) => b.totalPagar - a.totalPagar || a.empleado.nombre.localeCompare(b.empleado.nombre));
  }, [empleados, obraFilter, filteredAsistencias, filteredSolicitudesOt, obraMap]);

  const totals = useMemo(() => {
    const nominaBase = workerRows.reduce((acc, r) => acc + r.pagoBase, 0);
    const nominaExtra = workerRows.reduce((acc, r) => acc + r.pagoTiempoExtra, 0);
    const horasNormales = workerRows.reduce((acc, r) => acc + r.horasNormales, 0);
    const horasExtraAprobadas = workerRows.reduce((acc, r) => acc + r.horasExtraAprobadas, 0);
    const pendientesOt = solicitudesTiempoExtra.filter(
      (s) =>
        (obraFilter === 'ALL' || s.obraId === obraFilter) &&
        (s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN'),
    ).length;
    return {
      nominaTotal: nominaBase + nominaExtra,
      nominaBase,
      nominaExtra,
      horasNormales: Number(horasNormales.toFixed(1)),
      horasExtraAprobadas: Number(horasExtraAprobadas.toFixed(1)),
      pendientesOt,
    };
  }, [workerRows, solicitudesTiempoExtra, obraFilter]);

  // Chart 1: Gasto en nómina por obra
  const costByObraChart = useMemo(() => {
    const map = new Map<
      string,
      { obra: string; nominaBase: number; tiempoExtra: number; horasNormales: number; horasExtra: number }
    >();
    for (const r of workerRows) {
      const cur = map.get(r.obraNombre) ?? {
        obra: r.obraNombre,
        nominaBase: 0,
        tiempoExtra: 0,
        horasNormales: 0,
        horasExtra: 0,
      };
      cur.nominaBase = Number((cur.nominaBase + r.pagoBase).toFixed(0));
      cur.tiempoExtra = Number((cur.tiempoExtra + r.pagoTiempoExtra).toFixed(0));
      cur.horasNormales = Number((cur.horasNormales + r.horasNormales).toFixed(1));
      cur.horasExtra = Number((cur.horasExtra + r.horasExtraAprobadas + r.horasExtraPendientes).toFixed(1));
      map.set(r.obraNombre, cur);
    }
    return Array.from(map.values()).sort(
      (a, b) => b.nominaBase + b.tiempoExtra - (a.nominaBase + a.tiempoExtra),
    );
  }, [workerRows]);

  // Chart 2: Top workers with most overtime (approved + pending)
  const topOvertimeWorkers = useMemo(() => {
    return workerRows
      .filter((r) => r.horasExtraAprobadas + r.horasExtraPendientes > 0)
      .map((r) => ({
        nombre: r.empleado.nombre,
        aprobadas: r.horasExtraAprobadas,
        pendientes: r.horasExtraPendientes,
        total: Number((r.horasExtraAprobadas + r.horasExtraPendientes).toFixed(2)),
      }))
      .sort((a, b) => b.total - a.total)
      .slice(0, 8);
  }, [workerRows]);

  const visibleOtRequests = useMemo(() => {
    return solicitudesTiempoExtra
      .filter((s) => {
        if (obraFilter !== 'ALL' && s.obraId !== obraFilter) return false;
        if (s.horasExtra < otMinHours) return false;
        if (otStatusFilter === 'PENDIENTES') {
          return s.estado === 'PENDIENTE_SUPERVISOR' || s.estado === 'PENDIENTE_ADMIN';
        }
        return true;
      })
      .sort((a, b) => b.horasExtra - a.horasExtra);
  }, [solicitudesTiempoExtra, obraFilter, otStatusFilter, otMinHours]);

  const handleExportExcel = () => {
    const rows = workerRows.map((r) => ({
      Trabajador: r.empleado.nombre,
      Puesto: r.empleado.puesto,
      Obra: r.obraNombre,
      'Días Trabajados': r.diasTrabajados,
      'Horas Normales': r.horasNormales,
      'Hrs Extra Aprobadas': r.horasExtraAprobadas,
      'Hrs Extra Pendientes': r.horasExtraPendientes,
      'Salario Diario (MXN)': r.salarioDiario,
      'Pago Base (MXN)': r.pagoBase,
      'Pago Tiempo Extra 2x (MXN)': r.pagoTiempoExtra,
      'Total a Pagar (MXN)': r.totalPagar,
    }));
    const wb = XLSX.utils.book_new();
    const ws = XLSX.utils.json_to_sheet(rows);
    XLSX.utils.book_append_sheet(wb, ws, 'Nomina');
    XLSX.writeFile(wb, `ConstructCheck_Nomina_${startDate}_${endDate}.xlsx`);
  };

  return (
    <div>
      {feedback && <div className="alert-success">{feedback}</div>}

      {/* Filter Bar */}
      <div className="card filter-panel">
        <div className="preset-row" style={{ marginBottom: 0, paddingBottom: 0, borderBottom: 'none' }}>
          <div className="preset-group" role="tablist" aria-label="Periodo de nómina">
            {(
              [
                ['week', 'Semana actual'],
                ['fortnight', 'Quincena'],
                ['month', 'Último mes'],
                ['custom', 'Personalizado'],
              ] as [NominaPeriod, string][]
            ).map(([k, label]) => (
              <button
                key={k}
                type="button"
                role="tab"
                aria-selected={period === k}
                className={`preset-tab ${period === k ? 'active' : ''}`}
                onClick={() => selectPeriod(k)}
              >
                {label}
              </button>
            ))}
          </div>

          <div className="action-group">
            {period === 'custom' && (
              <>
                <input
                  type="date"
                  className="input input-auto"
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                  aria-label="Desde"
                />
                <input
                  type="date"
                  className="input input-auto"
                  value={endDate}
                  onChange={(e) => setEndDate(e.target.value)}
                  aria-label="Hasta"
                />
              </>
            )}

            <select
              className="input input-auto"
              value={obraFilter}
              onChange={(e) => setObraFilter(e.target.value)}
              aria-label="Filtrar nómina por obra"
            >
              <option value="ALL">Todas las obras ({obras.length})</option>
              {obras.map((o) => (
                <option key={o.id} value={o.id}>
                  {o.nombre}
                </option>
              ))}
            </select>

            <button
              type="button"
              className="btn btn-primary"
              onClick={handleExportExcel}
              disabled={workerRows.length === 0}
            >
              <FileSpreadsheet size={15} aria-hidden="true" /> Excel Nómina
            </button>
          </div>
        </div>
      </div>

      {/* 4 KPI Strip */}
      <div className="nomina-kpi-grid">
        <div className="kpi-card">
          <div className="kpi-header">
            <span>Nómina Estimada</span>
            <DollarSign size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value num">
            ${totals.nominaTotal.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
          </div>
          <div className="kpi-sub">
            Base ${totals.nominaBase.toLocaleString('es-MX', { maximumFractionDigits: 0 })} MXN
          </div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Pago Tiempo Extra</span>
            <Timer size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value kpi-value-success num">
            ${totals.nominaExtra.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
          </div>
          <div className="kpi-sub">{totals.horasExtraAprobadas} h aprobadas (2x)</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Horas Trabajadas</span>
            <Clock size={16} aria-hidden="true" />
          </div>
          <div className="kpi-value num">{totals.horasNormales} h</div>
          <div className="kpi-sub">En {workerRows.length} colaboradores activos</div>
        </div>

        <div className="kpi-card">
          <div className="kpi-header">
            <span>Tiempo Extra en Revisión</span>
            <HardHat size={16} aria-hidden="true" />
          </div>
          <div className={`kpi-value num ${totals.pendientesOt > 0 ? 'kpi-value-danger' : ''}`}>
            {totals.pendientesOt}
          </div>
          <div className="kpi-sub">Pendientes Supervisor / Admin</div>
        </div>
      </div>

      {/* Analytics Charts */}
      <div className="charts-grid" style={{ marginBottom: 16 }}>
        <div className="card">
          <div className="chart-card-head">
            <div>
              <h3>Gasto en Nómina por Obra</h3>
              <p>Comparativo de nómina base vs. pago de tiempo extra (MXN)</p>
            </div>
            <span className="badge badge-blue">{costByObraChart.length} obra(s)</span>
          </div>
          <div className="chart-box">
            {costByObraChart.length === 0 ? (
              <div className="chart-empty">Sin datos de nómina en el periodo seleccionado.</div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={costByObraChart}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                  <XAxis
                    dataKey="obra"
                    tick={{ fontSize: 11 }}
                    tickFormatter={(v: string) => (v.length > 18 ? `${v.slice(0, 18)}…` : v)}
                  />
                  <YAxis tick={{ fontSize: 11 }} />
                  <Tooltip formatter={(val) => `$${Number(val).toLocaleString('es-MX')} MXN`} />
                  <Legend />
                  <Bar dataKey="nominaBase" name="Nómina Base" stackId="a" fill="#0f2942" />
                  <Bar
                    dataKey="tiempoExtra"
                    name="Tiempo Extra"
                    stackId="a"
                    fill="#ea580c"
                    radius={[6, 6, 0, 0]}
                  />
                </BarChart>
              </ResponsiveContainer>
            )}
          </div>
        </div>

        <div className="card">
          <div className="chart-card-head">
            <div>
              <h3>Trabajadores con Más Tiempo Extra</h3>
              <p>Horas extra aprobadas y en revisión en el periodo</p>
            </div>
            <span className="badge badge-amber">Top {topOvertimeWorkers.length}</span>
          </div>
          <div className="chart-box">
            {topOvertimeWorkers.length === 0 ? (
              <div className="chart-empty">Sin horas extra registradas en este periodo.</div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={topOvertimeWorkers} layout="vertical" margin={{ left: 16 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                  <XAxis type="number" tick={{ fontSize: 11 }} />
                  <YAxis
                    type="category"
                    dataKey="nombre"
                    width={130}
                    tick={{ fontSize: 11 }}
                    tickFormatter={(v: string) => (v.length > 17 ? `${v.slice(0, 17)}…` : v)}
                  />
                  <Tooltip formatter={(val) => `${Number(val).toFixed(2)} h`} />
                  <Legend />
                  <Bar dataKey="aprobadas" name="Aprobadas (h)" stackId="ot" fill="#16a34a" />
                  <Bar
                    dataKey="pendientes"
                    name="En revisión (h)"
                    stackId="ot"
                    fill="#f59e0b"
                    radius={[0, 6, 6, 0]}
                  />
                </BarChart>
              </ResponsiveContainer>
            )}
          </div>
        </div>
      </div>

      {/* Overtime Review Queue — Ultra-light (Filter by Obra + Total Overtime Hours -> Smooth Blur Modal) */}
      <div className="card" style={{ marginBottom: 16 }}>
        <div className="chart-card-head">
          <div>
            <h3>Tiempo Extra ({visibleOtRequests.length})</h3>
            <p>Filtra por obra y tiempo extra total; toca un nombre para revisar y resolver</p>
          </div>
          <div className="action-group" style={{ gap: 8 }}>
            <select
              className="input input-auto"
              value={otMinHours}
              onChange={(e) => setOtMinHours(Number(e.target.value))}
              aria-label="Filtrar por tiempo extra mínimo"
            >
              <option value={0}>Todo tiempo extra</option>
              <option value={1}>≥ 1 hora extra</option>
              <option value={2}>≥ 2 horas extra</option>
              <option value={3}>≥ 3 horas extra</option>
            </select>
            <div className="preset-group">
              <button
                type="button"
                className={`preset-tab ${otStatusFilter === 'PENDIENTES' ? 'active' : ''}`}
                onClick={() => setOtStatusFilter('PENDIENTES')}
              >
                Pendientes ({totals.pendientesOt})
              </button>
              <button
                type="button"
                className={`preset-tab ${otStatusFilter === 'TODAS' ? 'active' : ''}`}
                onClick={() => setOtStatusFilter('TODAS')}
              >
                Todas ({solicitudesTiempoExtra.length})
              </button>
            </div>
          </div>
        </div>

        {visibleOtRequests.length === 0 ? (
          <div className="alerts-popover-empty cell-muted">
            Sin registros de tiempo extra para este filtro.
          </div>
        ) : (
          <div className="ot-slim-list">
            {visibleOtRequests.slice(0, 30).map((sol) => {
              const obraName = obraMap.get(sol.obraId)?.nombre ?? sol.obraId;
              return (
                <button
                  key={sol.id}
                  type="button"
                  className="ot-slim-row"
                  onClick={() => setSelectedOt(sol)}
                >
                  <div className="ot-slim-left">
                    <span
                      className={`ot-status-dot ${
                        sol.estado === 'APROBADO'
                          ? 'dot-green'
                          : sol.estado === 'RECHAZADO'
                            ? 'dot-red'
                            : sol.estado === 'PENDIENTE_ADMIN'
                              ? 'dot-blue'
                              : 'dot-amber'
                      }`}
                    />
                    <span className="ot-slim-name">{sol.empleadoNombre}</span>
                    <span className="ot-slim-obra">{obraName}</span>
                  </div>
                  <div className="ot-slim-right">
                    <span className="badge badge-blue num">+{sol.horasExtra.toFixed(2)} h</span>
                    <ChevronRight size={15} className="cell-muted" aria-hidden="true" />
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </div>

      <OvertimeDetailModal
        solicitud={selectedOt}
        obraNombre={selectedOt ? (obraMap.get(selectedOt.obraId)?.nombre ?? selectedOt.obraId) : ''}
        user={user}
        onClose={() => setSelectedOt(null)}
        onResolved={(msg) => setFeedback(msg)}
      />

      {/* Detailed Payroll Table */}
      <div className="card">
        <div className="chart-card-head">
          <div>
            <h3>Detalle de Nómina ({workerRows.length})</h3>
            <p>
              Periodo {startDate} a {endDate} · Tarifa tiempo extra calculada al doble (2x)
            </p>
          </div>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Colaborador</th>
                <th>Obra</th>
                <th>Días</th>
                <th>Hrs Normales</th>
                <th>Tiempo Extra</th>
                <th>Sueldo Diario</th>
                <th>Pago Base</th>
                <th>Pago Extra</th>
                <th>Total a Pagar</th>
              </tr>
            </thead>
            <tbody>
              {workerRows.length === 0 ? (
                <tr>
                  <td colSpan={9} className="cell-empty">
                    Sin colaboradores activos en el filtro seleccionado.
                  </td>
                </tr>
              ) : (
                workerRows.map((r) => (
                  <tr key={r.empleado.id}>
                    <td>
                      <div className="cell-strong">{r.empleado.nombre}</div>
                      <div className="cell-muted">{r.empleado.puesto}</div>
                    </td>
                    <td>{r.obraNombre}</td>
                    <td className="num cell-strong">{r.diasTrabajados}</td>
                    <td className="num">{r.horasNormales} h</td>
                    <td className="cell-nowrap">
                      {r.horasExtraAprobadas > 0 && (
                        <span className="badge badge-green num">+{r.horasExtraAprobadas} h</span>
                      )}
                      {r.horasExtraPendientes > 0 && (
                        <span
                          className="badge badge-amber num"
                          style={{ marginLeft: r.horasExtraAprobadas > 0 ? 4 : 0 }}
                        >
                          {r.horasExtraPendientes} h rev.
                        </span>
                      )}
                      {r.horasExtraAprobadas === 0 && r.horasExtraPendientes === 0 && (
                        <span className="cell-muted">—</span>
                      )}
                    </td>
                    <td className="num cell-muted">
                      ${r.salarioDiario.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
                    </td>
                    <td className="num">
                      ${r.pagoBase.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
                    </td>
                    <td className="num">
                      {r.pagoTiempoExtra > 0
                        ? `$${r.pagoTiempoExtra.toLocaleString('es-MX', { maximumFractionDigits: 0 })}`
                        : '—'}
                    </td>
                    <td className="num cell-strong">
                      ${r.totalPagar.toLocaleString('es-MX', { maximumFractionDigits: 0 })}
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
