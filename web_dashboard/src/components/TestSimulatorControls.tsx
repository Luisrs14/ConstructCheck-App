import { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import { addDoc, collection, doc, setDoc, Timestamp } from 'firebase/firestore';
import {
  Building2,
  Calendar,
  CheckCircle2,
  FlaskConical,
  Play,
  Shuffle,
  UserPlus,
  X,
} from 'lucide-react';
import { db } from '../firebase';
import type { CatalogosOperacion, Empleado, Obra, WebUser } from '../types';
import { toDateInputValue } from '../utils/analytics';
import {
  buildRandomAttendanceBatch,
  buildRandomWorkersPerObra,
  buildTestScenarioEmpleados,
  buildTestScenarioObras,
} from '../data/testScenarioSeed';

interface TestSimulatorControlsProps {
  user: WebUser;
  obras: Obra[];
  empleados: Empleado[];
  catalogos: CatalogosOperacion;
}

const STORAGE_KEY = 'cc_web_test_mode';

export function TestSimulatorControls({
  user,
  obras,
  empleados,
  catalogos,
}: TestSimulatorControlsProps) {
  const [testMode, setTestMode] = useState<boolean>(() => {
    try {
      return localStorage.getItem(STORAGE_KEY) === 'true';
    } catch {
      return false;
    }
  });
  const [seedModalOpen, setSeedModalOpen] = useState(false);
  const [workersModalOpen, setWorkersModalOpen] = useState(false);
  const [randomModalOpen, setRandomModalOpen] = useState(false);
  const [targetDate, setTargetDate] = useState<string>(() => toDateInputValue(new Date()));
  const [running, setRunning] = useState(false);
  const [feedback, setFeedback] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);

  const toggleTestMode = () => {
    setTestMode((prev) => {
      const next = !prev;
      try {
        localStorage.setItem(STORAGE_KEY, String(next));
      } catch {
        // ignore storage errors
      }
      return next;
    });
  };

  useEffect(() => {
    if (!seedModalOpen && !workersModalOpen && !randomModalOpen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !running) {
        setSeedModalOpen(false);
        setWorkersModalOpen(false);
        setRandomModalOpen(false);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [seedModalOpen, workersModalOpen, randomModalOpen, running]);

  const handleConfirmSeed = async () => {
    if (running) return;
    setRunning(true);
    setFeedback(null);
    try {
      if (user.role !== 'admin') {
        setFeedback({
          kind: 'err',
          text: 'Inicia sesión como Administrador (admin@constructcheck.mx) para crear obras y personal.',
        });
        setSeedModalOpen(false);
        setRunning(false);
        return;
      }
      const obrasSeed = buildTestScenarioObras();
      const empsSeed = buildTestScenarioEmpleados();
      for (const o of obrasSeed) {
        const { id, ...payload } = o;
        await setDoc(doc(db, 'obras', id), payload, { merge: true });
      }
      for (const e of empsSeed) {
        const { id, ...payload } = e;
        await setDoc(
          doc(db, 'empleados', id),
          { ...payload, fechaAlta: Timestamp.now() },
          { merge: true },
        );
      }
      setFeedback({
        kind: 'ok',
        text: `Escenario cargado: ${obrasSeed.length} obras y ${empsSeed.length} colaboradores (7 trab. + 1 sup. c/u).`,
      });
      setSeedModalOpen(false);
    } catch (err) {
      setFeedback({
        kind: 'err',
        text: `No se pudo cargar el escenario: ${err instanceof Error ? err.message : String(err)}`,
      });
    } finally {
      setRunning(false);
    }
  };

  const handleConfirmRandomWorkers = async () => {
    if (running) return;
    setRunning(true);
    setFeedback(null);
    try {
      if (user.role !== 'admin') {
        setFeedback({
          kind: 'err',
          text: 'Inicia sesión como Administrador (admin@constructcheck.mx) para crear empleados.',
        });
        setWorkersModalOpen(false);
        setRunning(false);
        return;
      }
      const workers = buildRandomWorkersPerObra(
        obras,
        7,
        catalogos.puestos,
        catalogos.cuadrillas,
      );
      for (const w of workers) {
        await addDoc(collection(db, 'empleados'), {
          ...w,
          fechaAlta: Timestamp.now(),
        });
      }
      const obrasCount = obras.length > 0 ? obras.length : 1;
      setFeedback({
        kind: 'ok',
        text: `Se crearon ${workers.length} empleados aleatorios (7 por cada una de las ${obrasCount} obra(s)).`,
      });
      setWorkersModalOpen(false);
    } catch (err) {
      setFeedback({
        kind: 'err',
        text: `Error al crear empleados: ${err instanceof Error ? err.message : String(err)}`,
      });
    } finally {
      setRunning(false);
    }
  };

  const handleConfirmRandom = async () => {
    if (running || !targetDate) return;
    setRunning(true);
    setFeedback(null);
    try {
      const batch = buildRandomAttendanceBatch(targetDate, empleados, obras);
      let created = 0;
      for (const a of batch.asistencias) {
        await addDoc(collection(db, 'asistencias'), a);
        created += 1;
      }
      for (const ot of batch.solicitudesExtra) {
        await addDoc(collection(db, 'solicitudes_tiempo_extra'), ot);
      }
      setFeedback({
        kind: 'ok',
        text: `Simulación ${targetDate}: ${created} registros (${batch.normales} normales, ${batch.retardos} retardos, ${batch.auditorias} auditorías, ${batch.tiemposExtra} tiempo extra).`,
      });
      setRandomModalOpen(false);
    } catch (err) {
      setFeedback({
        kind: 'err',
        text: `Error al simular registros: ${err instanceof Error ? err.message : String(err)}`,
      });
    } finally {
      setRunning(false);
    }
  };

  const obrasCount = obras.length > 0 ? obras.length : 1;

  const seedModal = seedModalOpen
    ? createPortal(
        <div
          className="test-confirm-backdrop"
          role="dialog"
          aria-modal="true"
          aria-label="Confirmar carga de escenario de prueba"
          onClick={() => {
            if (!running) setSeedModalOpen(false);
          }}
        >
          <div className="test-confirm-modal" onClick={(e) => e.stopPropagation()}>
            <div className="test-confirm-head">
              <div className="test-confirm-title-wrap">
                <span className="test-confirm-icon">
                  <Building2 size={18} aria-hidden="true" />
                </span>
                <h3>Confirmar carga de escenario</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                disabled={running}
                onClick={() => setSeedModalOpen(false)}
                aria-label="Cerrar"
              >
                <X size={16} aria-hidden="true" />
              </button>
            </div>
            <div className="test-confirm-body">
              <p>
                Se crearán o actualizarán <strong>3 obras distintas</strong>, cada una con{' '}
                <strong>7 trabajadores + 1 Supervisor de Obra</strong> (24 colaboradores en total):
              </p>
              <ul>
                <li>Residencial El Marqués (08:00–17:00)</li>
                <li>Torre Corporativa Juriquilla (07:30–16:30)</li>
                <li>Parque Industrial El Salto (08:00–17:00)</li>
              </ul>
              {user.role !== 'admin' && (
                <div className="test-confirm-warn">
                  Esta acción requiere sesión de <strong>Administrador</strong> para escribir en
                  obras y empleados.
                </div>
              )}
            </div>
            <div className="test-confirm-actions">
              <button
                type="button"
                className="btn btn-outline"
                disabled={running}
                onClick={() => setSeedModalOpen(false)}
              >
                Cancelar
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={running}
                onClick={() => void handleConfirmSeed()}
              >
                <Building2 size={15} aria-hidden="true" />
                {running ? 'Cargando…' : 'Confirmar y cargar'}
              </button>
            </div>
          </div>
        </div>,
        document.body,
      )
    : null;

  const workersModal = workersModalOpen
    ? createPortal(
        <div
          className="test-confirm-backdrop"
          role="dialog"
          aria-modal="true"
          aria-label="Confirmar carga de 7 empleados aleatorios por obra"
          onClick={() => {
            if (!running) setWorkersModalOpen(false);
          }}
        >
          <div className="test-confirm-modal" onClick={(e) => e.stopPropagation()}>
            <div className="test-confirm-head">
              <div className="test-confirm-title-wrap">
                <span className="test-confirm-icon">
                  <UserPlus size={18} aria-hidden="true" />
                </span>
                <h3>Cargar 7 empleados por obra</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                disabled={running}
                onClick={() => setWorkersModalOpen(false)}
                aria-label="Cerrar"
              >
                <X size={16} aria-hidden="true" />
              </button>
            </div>
            <div className="test-confirm-body">
              <p>
                Se agregarán <strong>7 empleados nuevos por cada obra</strong> ({obrasCount}{' '}
                obra(s) = <strong>{obrasCount * 7} empleados</strong>) con datos generados al azar:
              </p>
              <ul>
                <li>Nombres completos únicos aleatorios</li>
                <li>Puestos de obra aleatorios (del catálogo configurado)</li>
                <li>Cuadrillas y salarios diarios realistas aleatorios</li>
              </ul>
              {user.role !== 'admin' && (
                <div className="test-confirm-warn">
                  Esta acción requiere sesión de <strong>Administrador</strong> para registrar
                  empleados en Firebase.
                </div>
              )}
            </div>
            <div className="test-confirm-actions">
              <button
                type="button"
                className="btn btn-outline"
                disabled={running}
                onClick={() => setWorkersModalOpen(false)}
              >
                Cancelar
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={running}
                onClick={() => void handleConfirmRandomWorkers()}
              >
                <UserPlus size={15} aria-hidden="true" />
                {running ? 'Creando…' : 'Confirmar y crear'}
              </button>
            </div>
          </div>
        </div>,
        document.body,
      )
    : null;

  const randomModal = randomModalOpen
    ? createPortal(
        <div
          className="test-confirm-backdrop"
          role="dialog"
          aria-modal="true"
          aria-label="Confirmar simulación Check-In/Out aleatorio"
          onClick={() => {
            if (!running) setRandomModalOpen(false);
          }}
        >
          <div className="test-confirm-modal" onClick={(e) => e.stopPropagation()}>
            <div className="test-confirm-head">
              <div className="test-confirm-title-wrap">
                <span className="test-confirm-icon">
                  <Shuffle size={18} aria-hidden="true" />
                </span>
                <h3>Confirmar simulación Check-In/Out</h3>
              </div>
              <button
                type="button"
                className="icon-btn"
                disabled={running}
                onClick={() => setRandomModalOpen(false)}
                aria-label="Cerrar"
              >
                <X size={16} aria-hidden="true" />
              </button>
            </div>
            <div className="test-confirm-body">
              <p>
                Se generarán registros aleatorios en Firebase para los{' '}
                <strong>{empleados.filter((e) => e.activo !== false).length}</strong> colaboradores
                activos:
              </p>
              <ul>
                <li>~80% Check-In y Check-Out normal a tiempo</li>
                <li>~20% retardos (y alguna falta de salida)</li>
                <li>~10% contingencias 60s para auditoría + casos de tiempo extra</li>
              </ul>

              <label className="test-confirm-date-field">
                <span>
                  <Calendar size={14} aria-hidden="true" />
                  Elige el día a simular
                </span>
                <input
                  type="date"
                  className="input"
                  value={targetDate}
                  disabled={running}
                  onChange={(e) => setTargetDate(e.target.value)}
                />
              </label>
            </div>
            <div className="test-confirm-actions">
              <button
                type="button"
                className="btn btn-outline"
                disabled={running}
                onClick={() => setRandomModalOpen(false)}
              >
                Cancelar
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={running || !targetDate}
                onClick={() => void handleConfirmRandom()}
              >
                <Play size={15} aria-hidden="true" />
                {running ? 'Generando…' : 'Confirmar y generar'}
              </button>
            </div>
          </div>
        </div>,
        document.body,
      )
    : null;

  return (
    <>
      <div className={`sidebar-test-box ${testMode ? 'active' : ''}`}>
        <button
          type="button"
          className="sidebar-test-toggle"
          onClick={toggleTestMode}
          aria-pressed={testMode}
        >
          <span className="sidebar-test-title">
            <FlaskConical size={15} aria-hidden="true" />
            <span>Opciones de prueba</span>
          </span>
          <span className={`test-pill-switch ${testMode ? 'on' : ''}`}>
            <span className="test-pill-knob" />
          </span>
        </button>

        {testMode && (
          <div className="sidebar-test-actions">
            <button
              type="button"
              className="sidebar-test-action-btn"
              onClick={() => {
                setFeedback(null);
                setSeedModalOpen(true);
              }}
            >
              <Building2 size={14} aria-hidden="true" />
              <span>Cargar 3 obras de prueba</span>
            </button>
            <button
              type="button"
              className="sidebar-test-action-btn"
              onClick={() => {
                setFeedback(null);
                setWorkersModalOpen(true);
              }}
            >
              <UserPlus size={14} aria-hidden="true" />
              <span>7 empleados random / obra</span>
            </button>
            <button
              type="button"
              className="sidebar-test-action-btn"
              onClick={() => {
                setFeedback(null);
                setRandomModalOpen(true);
              }}
            >
              <Shuffle size={14} aria-hidden="true" />
              <span>Check-In/Out aleatorio</span>
            </button>

            {feedback && (
              <div
                className={`sidebar-test-feedback ${feedback.kind === 'ok' ? 'ok' : 'err'}`}
                role="status"
              >
                {feedback.kind === 'ok' && <CheckCircle2 size={13} aria-hidden="true" />}
                <span>{feedback.text}</span>
              </div>
            )}
          </div>
        )}
      </div>

      {seedModal}
      {workersModal}
      {randomModal}
    </>
  );
}
