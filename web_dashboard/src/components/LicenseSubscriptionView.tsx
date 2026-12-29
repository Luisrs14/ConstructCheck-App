import { useState } from 'react';
import { Building2, Calendar, CheckCircle2, CreditCard, ShieldCheck, Users } from 'lucide-react';
import type { CompanyLicense, WebUser } from '../types';
import { computeMexicoSubscriptionPricing, MEXICO_IVA_RATE } from '../utils/security';

interface LicenseSubscriptionViewProps {
  user: WebUser;
  license: CompanyLicense;
  activeEmployeesCount: number;
}

interface B2BPlanOption {
  id: 'starter' | 'pro' | 'enterprise';
  name: string;
  maxEmployees: number;
  basePriceMxn: number;
  summary: string;
  features: string[];
}

const B2B_PLANS: B2BPlanOption[] = [
  {
    id: 'starter',
    name: 'Plan Starter Obra',
    maxEmployees: 35,
    basePriceMxn: 1290,
    summary: 'Para contratistas y obras pequeñas (hasta 35 trabajadores activos).',
    features: [
      'Asistencia facial 3D + geocerca inteligente',
      'Hasta 35 colaboradores activos',
      'Exportación Excel (5 hojas) y cumplimiento LFPDPPP',
    ],
  },
  {
    id: 'pro',
    name: 'Plan Pro Constructora',
    maxEmployees: 150,
    basePriceMxn: 2490,
    summary: 'Para constructoras multi-obra con nómina, activos y gastos.',
    features: [
      'Multi-obra ilimitada + flujo de aprobaciones Supervisor → Admin',
      'Hasta 150 colaboradores activos',
      'Nómina, tiempo extra, activos/combustible y comprobación de gastos',
    ],
  },
  {
    id: 'enterprise',
    name: 'Plan Enterprise Corporativo',
    maxEmployees: 500,
    basePriceMxn: 5990,
    summary: 'Para grupos constructores con operación nacional y SLA dedicado.',
    features: [
      'Aislamiento multi-empresa + hasta 500 colaboradores activos',
      'Soporte prioritario y facturación CFDI 4.0',
      'Auditoría extendida y acompañamiento LFPDPPP',
    ],
  },
];

export function LicenseSubscriptionView({
  user,
  license,
  activeEmployeesCount,
}: LicenseSubscriptionViewProps) {
  const [selectedPlanId, setSelectedPlanId] = useState<'starter' | 'pro' | 'enterprise'>(
    license.licensePlan === 'starter' || license.licensePlan === 'enterprise'
      ? license.licensePlan
      : 'pro',
  );
  const [billingCycle, setBillingCycle] = useState<'monthly' | 'annual'>('monthly');
  const [notice, setNotice] = useState<string | null>(null);

  const selectedPlan = B2B_PLANS.find((p) => p.id === selectedPlanId) ?? B2B_PLANS[1];
  const rawBase =
    billingCycle === 'annual'
      ? Math.round(selectedPlan.basePriceMxn * 10) // 2 months free on annual B2B contract
      : selectedPlan.basePriceMxn;
  const pricing = computeMexicoSubscriptionPricing(rawBase, MEXICO_IVA_RATE);

  const isExpired = Date.now() > license.expirationDate.getTime();
  const isValid =
    license.isActive &&
    !isExpired &&
    (license.licenseStatus === 'active' || license.licenseStatus === 'trial');
  const seatPct = Math.min(
    100,
    Math.round((activeEmployeesCount / Math.max(1, license.maxEmployees)) * 100),
  );

  return (
    <div className="module-stack">
      {notice && <div className="inline-notice">{notice}</div>}

      {/* Active License Status Card */}
      <section className="card">
        <div className="chart-card-head">
          <div>
            <h3>Estado de Licencia Empresarial B2B</h3>
            <p>
              Validación en tiempo real desde <code>companies/{license.companyId}</code> (solo
              lectura desde cliente)
            </p>
          </div>
          <span className={`badge ${isValid ? 'badge-green' : 'badge-red'}`}>
            {isValid ? 'Licencia Activa' : 'Licencia Inactiva / Vencida'}
          </span>
        </div>

        <div className="kpi-grid">
          <div className="kpi-card">
            <div className="kpi-label">
              <Building2 size={14} aria-hidden="true" /> Empresa / Plan
            </div>
            <div className="kpi-value" style={{ fontSize: 18 }}>
              {license.nombre}
            </div>
            <div className="kpi-sub">Plan actual: {license.licensePlan.toUpperCase()}</div>
          </div>
          <div className="kpi-card">
            <div className="kpi-label">
              <Users size={14} aria-hidden="true" /> Colaboradores Activos
            </div>
            <div className="kpi-value num">
              {activeEmployeesCount} / {license.maxEmployees}
            </div>
            <div className="kpi-sub">{seatPct}% de capacidad utilizada</div>
          </div>
          <div className="kpi-card">
            <div className="kpi-label">
              <Calendar size={14} aria-hidden="true" /> Vigencia
            </div>
            <div className="kpi-value num" style={{ fontSize: 18 }}>
              {license.expirationDate.toLocaleDateString('es-MX', {
                day: '2-digit',
                month: 'short',
                year: 'numeric',
              })}
            </div>
            <div className="kpi-sub">
              {isExpired ? 'Renovación requerida' : 'Operación autorizada'}
            </div>
          </div>
        </div>
      </section>

      {/* Transparent Mexico B2B Pricing + IVA 16% Breakdown */}
      <section className="card">
        <div className="chart-card-head">
          <div>
            <h3>Resumen de Suscripción B2B (México · MXN + IVA 16%)</h3>
            <p>
              Desglose fiscal transparente previo a cualquier contratación o renovación (exclusivo
              del portal web corporativo)
            </p>
          </div>
          <div className="preset-group">
            <button
              type="button"
              className={`preset-tab ${billingCycle === 'monthly' ? 'active' : ''}`}
              onClick={() => setBillingCycle('monthly')}
            >
              Mensual
            </button>
            <button
              type="button"
              className={`preset-tab ${billingCycle === 'annual' ? 'active' : ''}`}
              onClick={() => setBillingCycle('annual')}
            >
              Anual (2 meses gratis)
            </button>
          </div>
        </div>

        <div className="cards-grid" style={{ marginBottom: 16 }}>
          {B2B_PLANS.map((plan) => {
            const active = plan.id === selectedPlanId;
            return (
              <article
                key={plan.id}
                className="panel-card"
                style={{
                  cursor: 'pointer',
                  borderColor: active ? 'var(--color-accent)' : undefined,
                  boxShadow: active ? '0 0 0 1px var(--color-accent)' : undefined,
                }}
                onClick={() => setSelectedPlanId(plan.id)}
              >
                <div className="card-head-row">
                  <h4>{plan.name}</h4>
                  <span className={`badge ${active ? 'badge-green' : 'badge-info'}`}>
                    Hasta {plan.maxEmployees} emp.
                  </span>
                </div>
                <p className="muted-sm">{plan.summary}</p>
                <div className="num" style={{ fontSize: 20, fontWeight: 800, marginTop: 4 }}>
                  ${plan.basePriceMxn.toLocaleString('es-MX')} MXN
                  <span className="muted-sm" style={{ fontWeight: 500 }}>
                    {' '}
                    / mes + IVA
                  </span>
                </div>
                <ul
                  style={{
                    margin: '6px 0 0',
                    paddingLeft: 18,
                    fontSize: 12.5,
                    color: 'var(--color-ink-2)',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: 4,
                  }}
                >
                  {plan.features.map((f) => (
                    <li key={f}>{f}</li>
                  ))}
                </ul>
              </article>
            );
          })}
        </div>

        {/* Fiscal Breakdown Box */}
        <div
          className="panel-card"
          style={{
            background: 'var(--color-paper-2)',
            gap: 10,
          }}
        >
          <div className="card-head-row">
            <h4 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <CreditCard size={16} aria-hidden="true" /> Desglose fiscal — {selectedPlan.name} (
              {billingCycle === 'annual' ? 'Facturación anual' : 'Facturación mensual'})
            </h4>
            <span className="badge badge-info">CFDI 4.0 disponible</span>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(170px, 1fr))',
              gap: 10,
            }}
          >
            <div className="ot-time-box">
              <span className="ot-time-label">Subtotal (Precio base)</span>
              <strong className="ot-time-val num">
                ${pricing.basePriceMxn.toLocaleString('es-MX', { minimumFractionDigits: 2 })} MXN
              </strong>
            </div>
            <div className="ot-time-box">
              <span className="ot-time-label">IVA (16%)</span>
              <strong className="ot-time-val num">
                ${pricing.ivaAmountMxn.toLocaleString('es-MX', { minimumFractionDigits: 2 })} MXN
              </strong>
            </div>
            <div className="ot-time-box ot-time-box-accent">
              <span className="ot-time-label">Total neto a pagar</span>
              <strong className="ot-time-val num">
                ${pricing.totalMxn.toLocaleString('es-MX', { minimumFractionDigits: 2 })} MXN
              </strong>
            </div>
          </div>

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 12,
              flexWrap: 'wrap',
              marginTop: 4,
            }}
          >
            <span className="muted-sm" style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
              <ShieldCheck size={14} aria-hidden="true" /> Sin cargos ocultos · Se requiere
              confirmación expresa antes de cualquier cobro.
            </span>
            <button
              type="button"
              className="btn btn-primary"
              onClick={() =>
                setNotice(
                  `Cotización B2B generada para ${user.email}: ${selectedPlan.name} (${billingCycle === 'annual' ? 'Anual' : 'Mensual'}) — Subtotal $${pricing.basePriceMxn.toLocaleString('es-MX')} + IVA 16% $${pricing.ivaAmountMxn.toLocaleString('es-MX')} = Total $${pricing.totalMxn.toLocaleString('es-MX')} MXN. Activa tu pasarela web (Stripe/Conekta) para completar el cobro en producción.`,
                )
              }
            >
              <CheckCircle2 size={15} aria-hidden="true" /> Solicitar activación / renovación B2B
            </button>
          </div>
        </div>
      </section>
    </div>
  );
}
