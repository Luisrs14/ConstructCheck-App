import { useState, type FormEvent } from 'react';
import { deleteDoc, doc, setDoc } from 'firebase/firestore';
import {
  Briefcase,
  Building2,
  Check,
  Clock,
  Pencil,
  Plus,
  Trash2,
  Users,
  X,
} from 'lucide-react';
import { db } from '../firebase';
import {
  formatTurnoLabel,
  type CatalogosOperacion,
  type Obra,
  type TurnoCatalogo,
  type WebUser,
} from '../types';

interface CatalogosOperacionPanelProps {
  user: WebUser;
  catalogos: CatalogosOperacion;
  obras: Obra[];
}

type CatalogSubTab = 'turnos' | 'puestos' | 'cuadrillas' | 'obras';

export function CatalogosOperacionPanel({
  user,
  catalogos,
  obras,
}: CatalogosOperacionPanelProps) {
  const isAdmin = user.role === 'admin';
  const [subTab, setSubTab] = useState<CatalogSubTab>('turnos');
  const [feedback, setFeedback] = useState<{ kind: 'success' | 'error'; text: string } | null>(
    null,
  );
  const [saving, setSaving] = useState(false);

  // Simple list form (Puestos / Cuadrillas)
  const [newText, setNewText] = useState('');
  const [editingIdx, setEditingIdx] = useState<number | null>(null);
  const [editingVal, setEditingVal] = useState('');

  // Turno modal/form state
  const [turnoEditingId, setTurnoEditingId] = useState<string | null>(null);
  const [turnoNombre, setTurnoNombre] = useState('');
  const [turnoDias, setTurnoDias] = useState('Lunes a Sábado');
  const [turnoEntrada, setTurnoEntrada] = useState('08:00');
  const [turnoSalida, setTurnoSalida] = useState('17:00');

  // Obra form state
  const [obraEditingId, setObraEditingId] = useState<string | null>(null);
  const [obraIdInput, setObraIdInput] = useState('');
  const [obraNombre, setObraNombre] = useState('');
  const [obraLat, setObraLat] = useState('20.5881');
  const [obraLng, setObraLng] = useState('-100.3899');
  const [obraRadio, setObraRadio] = useState('100');
  const [obraTurnoId, setObraTurnoId] = useState(catalogos.turnos[0]?.id ?? '');

  const notify = (kind: 'success' | 'error', text: string) => {
    setFeedback({ kind, text });
    window.setTimeout(() => {
      setFeedback((curr) => (curr?.text === text ? null : curr));
    }, 3600);
  };

  const persistCatalogos = async (next: CatalogosOperacion, successMsg: string) => {
    if (!isAdmin) {
      notify('error', 'Solo el Administrador puede modificar los catálogos oficiales.');
      return;
    }
    setSaving(true);
    try {
      await setDoc(doc(db, 'catalogos', 'operacion'), {
        puestos: next.puestos,
        cuadrillas: next.cuadrillas,
        turnos: next.turnos,
        actualizadoEn: new Date().toISOString(),
        actualizadoPor: user.email,
      });
      notify('success', successMsg);
    } catch (err) {
      notify(
        'error',
        `No se pudo guardar el catálogo (${err instanceof Error ? err.message : 'Permisos'}).`,
      );
    } finally {
      setSaving(false);
    }
  };

  // -------------------- TURNOS CRUD --------------------

  const resetTurnoForm = () => {
    setTurnoEditingId(null);
    setTurnoNombre('');
    setTurnoDias('Lunes a Sábado');
    setTurnoEntrada('08:00');
    setTurnoSalida('17:00');
  };

  const handleSaveTurno = async (e: FormEvent) => {
    e.preventDefault();
    if (!turnoNombre.trim()) return;
    const item: TurnoCatalogo = {
      id: turnoEditingId ?? `turno_${Date.now()}`,
      nombre: turnoNombre.trim(),
      dias: turnoDias.trim() || 'Lunes a Sábado',
      horaEntrada: turnoEntrada || '08:00',
      horaSalida: turnoSalida || '17:00',
    };
    const nextTurnos = turnoEditingId
      ? catalogos.turnos.map((t) => (t.id === turnoEditingId ? item : t))
      : [...catalogos.turnos, item];
    await persistCatalogos(
      { ...catalogos, turnos: nextTurnos },
      turnoEditingId ? `Turno "${item.nombre}" actualizado.` : `Turno "${item.nombre}" agregado.`,
    );
    resetTurnoForm();
  };

  const handleDeleteTurno = async (turno: TurnoCatalogo) => {
    if (catalogos.turnos.length <= 1) return;
    if (!window.confirm(`¿Eliminar el turno oficial "${turno.nombre}"?`)) return;
    await persistCatalogos(
      { ...catalogos, turnos: catalogos.turnos.filter((t) => t.id !== turno.id) },
      `Turno "${turno.nombre}" eliminado.`,
    );
  };

  // -------------------- PUESTOS & CUADRILLAS CRUD --------------------

  const currentListKey: 'puestos' | 'cuadrillas' =
    subTab === 'cuadrillas' ? 'cuadrillas' : 'puestos';
  const currentList = catalogos[currentListKey];

  const handleAddSimpleItem = async (e: FormEvent) => {
    e.preventDefault();
    const val = newText.trim();
    if (!val) return;
    if (currentList.some((x) => x.toLowerCase() === val.toLowerCase())) {
      notify('error', `"${val}" ya existe en el catálogo.`);
      return;
    }
    const nextList = [...currentList, val];
    await persistCatalogos(
      { ...catalogos, [currentListKey]: nextList },
      `"${val}" agregado al catálogo.`,
    );
    setNewText('');
  };

  const handleSaveSimpleEdit = async (idx: number) => {
    const val = editingVal.trim();
    if (!val) return;
    const nextList = [...currentList];
    nextList[idx] = val;
    await persistCatalogos(
      { ...catalogos, [currentListKey]: nextList },
      `Elemento actualizado a "${val}".`,
    );
    setEditingIdx(null);
    setEditingVal('');
  };

  const handleDeleteSimpleItem = async (idx: number, label: string) => {
    if (currentList.length <= 1) return;
    if (!window.confirm(`¿Eliminar "${label}" del catálogo?`)) return;
    const nextList = currentList.filter((_, i) => i !== idx);
    await persistCatalogos(
      { ...catalogos, [currentListKey]: nextList },
      `"${label}" eliminado.`,
    );
  };

  // -------------------- OBRAS CRUD --------------------

  const resetObraForm = () => {
    setObraEditingId(null);
    setObraIdInput('');
    setObraNombre('');
    setObraLat('20.5881');
    setObraLng('-100.3899');
    setObraRadio('100');
    setObraTurnoId(catalogos.turnos[0]?.id ?? '');
  };

  const startEditObra = (o: Obra) => {
    setObraEditingId(o.id);
    setObraIdInput(o.id);
    setObraNombre(o.nombre);
    setObraLat(String(o.latitud));
    setObraLng(String(o.longitud));
    setObraRadio(String(o.radioMetros));
    const matched = catalogos.turnos.find(
      (t) => t.horaEntrada === o.horaEntrada && t.horaSalida === o.horaSalida,
    );
    setObraTurnoId(matched?.id ?? catalogos.turnos[0]?.id ?? '');
  };

  const handleSaveObra = async (e: FormEvent) => {
    e.preventDefault();
    if (!isAdmin) {
      notify('error', 'Solo el Administrador puede crear, editar o eliminar obras.');
      return;
    }
    if (!obraNombre.trim()) return;
    const latNum = Number(obraLat);
    const lngNum = Number(obraLng);
    const radioNum = Math.max(30, Math.min(1000, Number(obraRadio) || 100));
    if (!Number.isFinite(latNum) || !Number.isFinite(lngNum)) {
      notify('error', 'Coordenadas inválidas.');
      return;
    }
    const chosenTurno =
      catalogos.turnos.find((t) => t.id === obraTurnoId) ?? catalogos.turnos[0];
    const targetId =
      obraEditingId ??
      (obraIdInput.trim() || `obra_${String(obras.length + 1).padStart(2, '0')}`);

    setSaving(true);
    try {
      await setDoc(
        doc(db, 'obras', targetId),
        {
          id: targetId,
          nombre: obraNombre.trim(),
          latitud: Number(latNum.toFixed(6)),
          longitud: Number(lngNum.toFixed(6)),
          radioMetros: Math.round(radioNum),
          horaEntrada: chosenTurno?.horaEntrada ?? '08:00',
          horaSalida: chosenTurno?.horaSalida ?? '17:00',
        },
        { merge: true },
      );
      notify(
        'success',
        obraEditingId
          ? `Obra "${obraNombre.trim()}" actualizada.`
          : `Obra "${obraNombre.trim()}" creada.`,
      );
      resetObraForm();
    } catch (err) {
      notify(
        'error',
        `No se pudo guardar la obra (${err instanceof Error ? err.message : 'Permisos'}).`,
      );
    } finally {
      setSaving(false);
    }
  };

  const handleDeleteObra = async (o: Obra) => {
    if (!isAdmin || obras.length <= 1) return;
    if (!window.confirm(`¿Eliminar permanentemente la obra "${o.nombre}"?`)) return;
    setSaving(true);
    try {
      await deleteDoc(doc(db, 'obras', o.id));
      notify('success', `Obra "${o.nombre}" eliminada.`);
      if (obraEditingId === o.id) resetObraForm();
    } catch (err) {
      notify(
        'error',
        `No se pudo eliminar la obra (${err instanceof Error ? err.message : 'Permisos'}).`,
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="cat-panel">
      {feedback && (
        <div className={feedback.kind === 'success' ? 'alert-success' : 'alert-error'}>
          {feedback.text}
        </div>
      )}

      {!isAdmin && (
        <div className="sdlc-sync-banner">
          <div className="sdlc-sync-info">
            <span>
              Vista de consulta: solo el <strong>Administrador</strong> puede crear, editar o eliminar turnos, puestos, cuadrillas y obras oficiales.
            </span>
          </div>
        </div>
      )}

      <div className="card">
        <div className="preset-row">
          <div className="preset-group" role="tablist" aria-label="Catálogos de operación">
            <button
              type="button"
              role="tab"
              aria-selected={subTab === 'turnos'}
              className={`preset-tab ${subTab === 'turnos' ? 'active' : ''}`}
              onClick={() => {
                setSubTab('turnos');
                setEditingIdx(null);
              }}
            >
              <Clock size={14} aria-hidden="true" /> Turnos ({catalogos.turnos.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={subTab === 'puestos'}
              className={`preset-tab ${subTab === 'puestos' ? 'active' : ''}`}
              onClick={() => {
                setSubTab('puestos');
                setEditingIdx(null);
                setNewText('');
              }}
            >
              <Briefcase size={14} aria-hidden="true" /> Puestos ({catalogos.puestos.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={subTab === 'cuadrillas'}
              className={`preset-tab ${subTab === 'cuadrillas' ? 'active' : ''}`}
              onClick={() => {
                setSubTab('cuadrillas');
                setEditingIdx(null);
                setNewText('');
              }}
            >
              <Users size={14} aria-hidden="true" /> Cuadrillas ({catalogos.cuadrillas.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={subTab === 'obras'}
              className={`preset-tab ${subTab === 'obras' ? 'active' : ''}`}
              onClick={() => {
                setSubTab('obras');
                setEditingIdx(null);
              }}
            >
              <Building2 size={14} aria-hidden="true" /> Obras ({obras.length})
            </button>
          </div>
        </div>

        {/* ==================== 1. TURNOS OFICIALES ==================== */}
        {subTab === 'turnos' && (
          <div className="cat-section">
            <p className="cell-muted">
              Los turnos definidos aquí se sincronizan automáticamente con RH, Obras y lo que el Supervisor puede proponer al Administrador.
            </p>

            {isAdmin && (
              <form className="cat-turno-form" onSubmit={(e) => void handleSaveTurno(e)}>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-turno-nombre">Nombre del turno</label>
                  <input
                    id="cat-turno-nombre"
                    className="input"
                    placeholder="Ej. Matutino"
                    value={turnoNombre}
                    onChange={(e) => setTurnoNombre(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-turno-dias">Días laborales</label>
                  <input
                    id="cat-turno-dias"
                    className="input"
                    placeholder="Ej. Lunes a Sábado"
                    value={turnoDias}
                    onChange={(e) => setTurnoDias(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-turno-ent">Entrada</label>
                  <input
                    id="cat-turno-ent"
                    type="time"
                    className="input"
                    value={turnoEntrada}
                    onChange={(e) => setTurnoEntrada(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-turno-sal">Salida</label>
                  <input
                    id="cat-turno-sal"
                    type="time"
                    className="input"
                    value={turnoSalida}
                    onChange={(e) => setTurnoSalida(e.target.value)}
                    required
                  />
                </div>
                <div className="cat-form-btns">
                  <button type="submit" className="btn btn-primary" disabled={saving}>
                    <Plus size={15} aria-hidden="true" />
                    {turnoEditingId ? 'Actualizar' : 'Agregar'}
                  </button>
                  {turnoEditingId && (
                    <button type="button" className="btn btn-outline" onClick={resetTurnoForm}>
                      Cancelar
                    </button>
                  )}
                </div>
              </form>
            )}

            <div className="cat-list">
              {catalogos.turnos.map((t) => (
                <div key={t.id} className="cat-row">
                  <div>
                    <div className="cell-strong">{t.nombre}</div>
                    <div className="cell-muted">
                      {t.dias} · {t.horaEntrada} – {t.horaSalida}
                    </div>
                  </div>
                  {isAdmin && (
                    <div className="row-actions">
                      <button
                        type="button"
                        className="icon-btn"
                        aria-label={`Editar ${t.nombre}`}
                        onClick={() => {
                          setTurnoEditingId(t.id);
                          setTurnoNombre(t.nombre);
                          setTurnoDias(t.dias);
                          setTurnoEntrada(t.horaEntrada);
                          setTurnoSalida(t.horaSalida);
                        }}
                      >
                        <Pencil size={15} aria-hidden="true" />
                      </button>
                      {catalogos.turnos.length > 1 && (
                        <button
                          type="button"
                          className="icon-btn"
                          aria-label={`Eliminar ${t.nombre}`}
                          onClick={() => void handleDeleteTurno(t)}
                        >
                          <Trash2 size={15} aria-hidden="true" />
                        </button>
                      )}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* ==================== 2. PUESTOS / 3. CUADRILLAS ==================== */}
        {(subTab === 'puestos' || subTab === 'cuadrillas') && (
          <div className="cat-section">
            <p className="cell-muted">
              {subTab === 'puestos'
                ? 'Define los puestos permitidos en la obra para evitar duplicados o errores al dar de alta trabajadores.'
                : 'Administra las cuadrillas oficiales disponibles en los selectores de RH, Supervisor y Reportes.'}
            </p>

            {isAdmin && (
              <form className="cat-inline-form" onSubmit={(e) => void handleAddSimpleItem(e)}>
                <input
                  type="text"
                  className="input"
                  placeholder={
                    subTab === 'puestos'
                      ? 'Nuevo puesto (ej. Soldador Estructural)…'
                      : 'Nueva cuadrilla (ej. Cuadrilla D · Acabados)…'
                  }
                  value={newText}
                  onChange={(e) => setNewText(e.target.value)}
                  required
                />
                <button type="submit" className="btn btn-primary" disabled={saving}>
                  <Plus size={15} aria-hidden="true" /> Agregar
                </button>
              </form>
            )}

            <div className="cat-list">
              {currentList.map((item, idx) => (
                <div key={`${item}_${idx}`} className="cat-row">
                  {editingIdx === idx ? (
                    <div className="cat-edit-inline">
                      <input
                        type="text"
                        className="input"
                        value={editingVal}
                        onChange={(e) => setEditingVal(e.target.value)}
                        autoFocus
                      />
                      <button
                        type="button"
                        className="btn btn-primary"
                        disabled={saving}
                        onClick={() => void handleSaveSimpleEdit(idx)}
                      >
                        <Check size={15} aria-hidden="true" />
                      </button>
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => setEditingIdx(null)}
                      >
                        <X size={15} aria-hidden="true" />
                      </button>
                    </div>
                  ) : (
                    <>
                      <span className="cell-strong">{item}</span>
                      {isAdmin && (
                        <div className="row-actions">
                          <button
                            type="button"
                            className="icon-btn"
                            aria-label={`Editar ${item}`}
                            onClick={() => {
                              setEditingIdx(idx);
                              setEditingVal(item);
                            }}
                          >
                            <Pencil size={15} aria-hidden="true" />
                          </button>
                          {currentList.length > 1 && (
                            <button
                              type="button"
                              className="icon-btn"
                              aria-label={`Eliminar ${item}`}
                              onClick={() => void handleDeleteSimpleItem(idx, item)}
                            >
                              <Trash2 size={15} aria-hidden="true" />
                            </button>
                          )}
                        </div>
                      )}
                    </>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* ==================== 4. OBRAS (CRUD COMPLETO) ==================== */}
        {subTab === 'obras' && (
          <div className="cat-section">
            <p className="cell-muted">
              Crea, edita o elimina obras oficiales con su turno asignado. Para mover el pin visualmente en el mapa usa el módulo <strong>Obra y Geocerca</strong>.
            </p>

            {isAdmin && (
              <form className="cat-obra-form" onSubmit={(e) => void handleSaveObra(e)}>
                {!obraEditingId && (
                  <div className="form-group form-group-compact">
                    <label htmlFor="cat-obra-id">ID de obra</label>
                    <input
                      id="cat-obra-id"
                      className="input"
                      placeholder={`obra_0${obras.length + 1}`}
                      value={obraIdInput}
                      onChange={(e) => setObraIdInput(e.target.value)}
                    />
                  </div>
                )}
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-obra-nombre">Nombre de la obra</label>
                  <input
                    id="cat-obra-nombre"
                    className="input"
                    placeholder="Ej. Torre Norte"
                    value={obraNombre}
                    onChange={(e) => setObraNombre(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-obra-turno">Turno oficial</label>
                  <select
                    id="cat-obra-turno"
                    className="input"
                    value={obraTurnoId}
                    onChange={(e) => setObraTurnoId(e.target.value)}
                  >
                    {catalogos.turnos.map((t) => (
                      <option key={t.id} value={t.id}>
                        {formatTurnoLabel(t)}
                      </option>
                    ))}
                  </select>
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-obra-radio">Radio (m)</label>
                  <input
                    id="cat-obra-radio"
                    type="number"
                    min={30}
                    max={1000}
                    className="input num"
                    value={obraRadio}
                    onChange={(e) => setObraRadio(e.target.value)}
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-obra-lat">Latitud</label>
                  <input
                    id="cat-obra-lat"
                    type="number"
                    step="0.000001"
                    className="input num"
                    value={obraLat}
                    onChange={(e) => setObraLat(e.target.value)}
                    required
                  />
                </div>
                <div className="form-group form-group-compact">
                  <label htmlFor="cat-obra-lng">Longitud</label>
                  <input
                    id="cat-obra-lng"
                    type="number"
                    step="0.000001"
                    className="input num"
                    value={obraLng}
                    onChange={(e) => setObraLng(e.target.value)}
                    required
                  />
                </div>
                <div className="cat-form-btns">
                  <button type="submit" className="btn btn-primary" disabled={saving}>
                    <Plus size={15} aria-hidden="true" />
                    {obraEditingId ? 'Guardar obra' : 'Crear obra'}
                  </button>
                  {obraEditingId && (
                    <button type="button" className="btn btn-outline" onClick={resetObraForm}>
                      Cancelar
                    </button>
                  )}
                </div>
              </form>
            )}

            <div className="cat-list">
              {obras.map((o) => (
                <div key={o.id} className="cat-row">
                  <div>
                    <div className="cell-strong">
                      {o.nombre} <span className="mono-code">{o.id}</span>
                    </div>
                    <div className="cell-muted">
                      Turno {o.horaEntrada}–{o.horaSalida} · Radio {o.radioMetros} m ·{' '}
                      {o.latitud.toFixed(5)}, {o.longitud.toFixed(5)}
                    </div>
                  </div>
                  {isAdmin && (
                    <div className="row-actions">
                      <button
                        type="button"
                        className="icon-btn"
                        aria-label={`Editar ${o.nombre}`}
                        onClick={() => startEditObra(o)}
                      >
                        <Pencil size={15} aria-hidden="true" />
                      </button>
                      {obras.length > 1 && (
                        <button
                          type="button"
                          className="icon-btn"
                          aria-label={`Eliminar ${o.nombre}`}
                          onClick={() => void handleDeleteObra(o)}
                        >
                          <Trash2 size={15} aria-hidden="true" />
                        </button>
                      )}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
