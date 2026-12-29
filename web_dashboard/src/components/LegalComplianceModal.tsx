import { useState } from 'react';
import { createPortal } from 'react-dom';
import { deleteUser } from 'firebase/auth';
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  where,
} from 'firebase/firestore';
import {
  CheckCircle2,
  FileText,
  ShieldCheck,
  Trash2,
  X,
} from 'lucide-react';
import { auth, db, DEFAULT_COMPANY_ID } from '../firebase';
import {
  LEGAL_LAST_UPDATED,
  LEGAL_POLICY_VERSION,
  LEGAL_TERMS_VERSION,
  PRIVACY_NOTICE_BODY,
  PRIVACY_NOTICE_TITLE,
  TERMS_BODY,
  TERMS_TITLE,
} from '../data/legalTextsMx';
import type { WebUser } from '../types';

export function getConsentStorageKey(uid: string): string {
  return `cc_legal_consent_${uid}_${LEGAL_POLICY_VERSION}`;
}

export function hasStoredConsent(uid: string): boolean {
  try {
    return localStorage.getItem(getConsentStorageKey(uid)) === 'accepted';
  } catch {
    return false;
  }
}

interface PublicLegalPageProps {
  mode: 'privacidad' | 'terminos';
  onBackToLogin: () => void;
}

/**
 * Public SEO-indexable Legal page rendered at `/privacidad` and `/terminos`
 * (required for Google Play Store privacy policy URL & LFPDPPP transparency).
 */
export function PublicLegalPage({ mode, onBackToLogin }: PublicLegalPageProps) {
  const [tab, setTab] = useState<'privacidad' | 'terminos'>(mode);

  return (
    <div className="login-shell" style={{ alignItems: 'flex-start', paddingTop: 32, paddingBottom: 48 }}>
      <article className="card" style={{ maxWidth: 820, width: '100%', padding: 28 }}>
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
            gap: 12,
            flexWrap: 'wrap',
            marginBottom: 16,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <ShieldCheck size={22} aria-hidden="true" />
            <div>
              <h1 style={{ margin: 0, fontSize: 20 }}>
                {tab === 'privacidad' ? PRIVACY_NOTICE_TITLE : TERMS_TITLE}
              </h1>
              <p className="muted-sm">
                ConstructCheck · Versión {LEGAL_POLICY_VERSION} · {LEGAL_LAST_UPDATED}
              </p>
            </div>
          </div>
          <button type="button" className="btn btn-outline" onClick={onBackToLogin}>
            Ir al acceso
          </button>
        </div>

        <div className="preset-group" style={{ marginBottom: 16 }}>
          <button
            type="button"
            className={`preset-tab ${tab === 'privacidad' ? 'active' : ''}`}
            onClick={() => {
              setTab('privacidad');
              window.history.replaceState({}, '', '/privacidad');
            }}
          >
            Aviso de Privacidad Integral
          </button>
          <button
            type="button"
            className={`preset-tab ${tab === 'terminos' ? 'active' : ''}`}
            onClick={() => {
              setTab('terminos');
              window.history.replaceState({}, '', '/terminos');
            }}
          >
            Términos y Condiciones
          </button>
        </div>

        <pre
          style={{
            whiteSpace: 'pre-wrap',
            fontFamily: 'inherit',
            fontSize: 13.5,
            lineHeight: 1.65,
            margin: 0,
            color: 'var(--color-ink)',
          }}
        >
          {tab === 'privacidad' ? PRIVACY_NOTICE_BODY : TERMS_BODY}
        </pre>
      </article>
    </div>
  );
}

interface MandatoryWebConsentModalProps {
  user: WebUser;
  companyId?: string;
  onAccepted: () => void;
}

/**
 * First-use mandatory consent modal for Web Admin/Dev sessions (LFPDPPP).
 * Both checkboxes start unchecked by default and record UTC serverTimestamp in `legal_consents`.
 */
export function MandatoryWebConsentModal({
  user,
  companyId = DEFAULT_COMPANY_ID,
  onAccepted,
}: MandatoryWebConsentModalProps) {
  const [privacyChecked, setPrivacyChecked] = useState(false);
  const [biometricChecked, setBiometricChecked] = useState(false);
  const [viewer, setViewer] = useState<'privacidad' | 'terminos' | null>(null);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleAccept = async () => {
    if (!privacyChecked || !biometricChecked || saving) return;
    setSaving(true);
    setError(null);
    try {
      await addDoc(collection(db, 'legal_consents'), {
        uid: user.uid,
        companyId,
        userRole: user.role,
        privacyPolicyVersion: LEGAL_POLICY_VERSION,
        termsVersion: LEGAL_TERMS_VERSION,
        privacyAccepted: true,
        biometricConsentAccepted: true,
        acceptedAt: serverTimestamp(),
        timezoneOffsetMinutes: -new Date().getTimezoneOffset(),
        platform: 'web',
      });
      localStorage.setItem(getConsentStorageKey(user.uid), 'accepted');
      onAccepted();
    } catch {
      setError('No se pudo registrar tu consentimiento en Firestore. Intenta de nuevo.');
      setSaving(false);
    }
  };

  return createPortal(
    <div className="test-confirm-backdrop" role="dialog" aria-modal="true" aria-label="Consentimiento legal LFPDPPP">
      <div className="test-confirm-modal ot-detail-modal" style={{ maxWidth: 560 }}>
        <div className="test-confirm-head">
          <div className="test-confirm-title-wrap">
            <span className="test-confirm-icon">
              <ShieldCheck size={18} aria-hidden="true" />
            </span>
            <div>
              <h3>Privacidad y Cumplimiento LFPDPPP</h3>
              <div className="cell-muted" style={{ fontSize: 12 }}>
                Versión {LEGAL_POLICY_VERSION} · Aceptación obligatoria de primer uso
              </div>
            </div>
          </div>
        </div>

        <div className="test-confirm-body">
          <p className="muted-sm">
            Antes de operar el panel administrativo, revisa y confirma expresamente el Aviso de
            Privacidad Integral y los Términos y Condiciones de Uso (incluyendo la responsabilidad
            patronal de la empresa cliente sobre nómina y datos biométricos).
          </p>

          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setViewer(viewer === 'privacidad' ? null : 'privacidad')}
            >
              <FileText size={14} aria-hidden="true" />{' '}
              {viewer === 'privacidad' ? 'Ocultar Privacidad' : 'Leer Aviso de Privacidad'}
            </button>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setViewer(viewer === 'terminos' ? null : 'terminos')}
            >
              <FileText size={14} aria-hidden="true" />{' '}
              {viewer === 'terminos' ? 'Ocultar Términos' : 'Leer Términos y Condiciones'}
            </button>
          </div>

          {viewer && (
            <pre
              style={{
                maxHeight: 200,
                overflowY: 'auto',
                whiteSpace: 'pre-wrap',
                fontFamily: 'inherit',
                fontSize: 12,
                lineHeight: 1.5,
                padding: 12,
                borderRadius: 10,
                border: '1px solid var(--color-rule-2)',
                background: 'var(--color-paper-2)',
                margin: 0,
              }}
            >
              {viewer === 'privacidad' ? PRIVACY_NOTICE_BODY : TERMS_BODY}
            </pre>
          )}

          <label className="legal-checkbox-row">
            <input
              type="checkbox"
              checked={privacyChecked}
              disabled={saving}
              onChange={(e) => setPrivacyChecked(e.target.checked)}
            />
            <span>
              He leído y acepto el <strong>Aviso de Privacidad Integral</strong> y los{' '}
              <strong>Términos y Condiciones de Uso</strong> de ConstructCheck.
            </span>
          </label>

          <label className="legal-checkbox-row">
            <input
              type="checkbox"
              checked={biometricChecked}
              disabled={saving}
              onChange={(e) => setBiometricChecked(e.target.checked)}
            />
            <span>
              Confirmo el consentimiento expreso para el tratamiento de{' '}
              <strong>datos biométricos faciales 3D y geolocalización puntual</strong> conforme a la
              LFPDPPP de México.
            </span>
          </label>

          {error && <div className="test-confirm-warn">{error}</div>}
        </div>

        <div className="test-confirm-actions">
          <button
            type="button"
            className="btn btn-primary"
            disabled={!privacyChecked || !biometricChecked || saving}
            onClick={() => void handleAccept()}
          >
            <CheckCircle2 size={15} aria-hidden="true" />{' '}
            {saving ? 'Registrando...' : 'Aceptar y continuar'}
          </button>
        </div>
      </div>
    </div>,
    document.body,
  );
}

interface AccountLegalModalProps {
  user: WebUser;
  open: boolean;
  onClose: () => void;
}

/**
 * In-app modal for viewing Privacy Policy, Terms & Conditions, and triggering
 * Google Play / LFPDPPP self-service "Eliminar mi cuenta y datos".
 */
export function AccountLegalModal({ user, open, onClose }: AccountLegalModalProps) {
  const [tab, setTab] = useState<'privacidad' | 'terminos' | 'eliminar'>('privacidad');
  const [confirmWord, setConfirmWord] = useState('');
  const [deleting, setDeleting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!open) return null;

  const handleDeleteAccount = async () => {
    if (confirmWord.trim().toUpperCase() !== 'ELIMINAR' || deleting) return;
    const current = auth.currentUser;
    if (!current) return;
    setDeleting(true);
    setError(null);
    try {
      // 1. Anonymize/mark user document
      await setDoc(
        doc(db, 'users', current.uid),
        {
          displayName: 'Usuario eliminado',
          anonymized: true,
          active: false,
          deletedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      ).catch(() => {});

      // 2. Delete caller's own consent logs
      const q = query(collection(db, 'legal_consents'), where('uid', '==', current.uid));
      const snap = await getDocs(q).catch(() => null);
      if (snap) {
        for (const d of snap.docs) {
          await deleteDoc(d.ref).catch(() => {});
        }
      }

      localStorage.removeItem(getConsentStorageKey(current.uid));

      // 3. Delete Firebase Auth account
      await deleteUser(current);
      onClose();
    } catch (e) {
      const code = (e as { code?: string })?.code ?? '';
      setError(
        code === 'auth/requires-recent-login'
          ? 'Por seguridad, cierra sesión, vuelve a iniciar sesión y repite la eliminación.'
          : 'No se pudo completar la eliminación ahora. Intenta nuevamente.',
      );
      setDeleting(false);
    }
  };

  return createPortal(
    <div
      className="test-confirm-backdrop"
      role="dialog"
      aria-modal="true"
      aria-label="Privacidad, Términos y Cuenta"
      onClick={() => !deleting && onClose()}
    >
      <div
        className="test-confirm-modal ot-detail-modal"
        style={{ maxWidth: 640 }}
        onClick={(e) => e.stopPropagation()}
      >
        <div className="test-confirm-head">
          <div className="test-confirm-title-wrap">
            <span className="test-confirm-icon">
              <ShieldCheck size={18} aria-hidden="true" />
            </span>
            <div>
              <h3>Privacidad, Legal y Cuenta</h3>
              <div className="cell-muted" style={{ fontSize: 12 }}>
                {user.email} · Versión {LEGAL_POLICY_VERSION}
              </div>
            </div>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} aria-label="Cerrar">
            <X size={16} aria-hidden="true" />
          </button>
        </div>

        <div className="test-confirm-body">
          <div className="preset-group">
            <button
              type="button"
              className={`preset-tab ${tab === 'privacidad' ? 'active' : ''}`}
              onClick={() => setTab('privacidad')}
            >
              Privacidad
            </button>
            <button
              type="button"
              className={`preset-tab ${tab === 'terminos' ? 'active' : ''}`}
              onClick={() => setTab('terminos')}
            >
              Términos
            </button>
            <button
              type="button"
              className={`preset-tab ${tab === 'eliminar' ? 'active' : ''}`}
              onClick={() => setTab('eliminar')}
            >
              Eliminar cuenta
            </button>
          </div>

          {tab === 'eliminar' ? (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <p className="muted-sm">
                Esta acción eliminará permanentemente tu cuenta de autenticación (
                <strong>{user.email}</strong>) y anonimizará tus datos personales y registros de
                consentimiento asociados conforme a la LFPDPPP y la política de Google Play.
              </p>
              <input
                type="text"
                className="input"
                placeholder="Escribe ELIMINAR para confirmar"
                value={confirmWord}
                disabled={deleting}
                onChange={(e) => setConfirmWord(e.target.value)}
              />
              {error && <div className="test-confirm-warn">{error}</div>}
              <button
                type="button"
                className="btn btn-outline ot-btn-reject"
                disabled={confirmWord.trim().toUpperCase() !== 'ELIMINAR' || deleting}
                onClick={() => void handleDeleteAccount()}
              >
                <Trash2 size={15} aria-hidden="true" />{' '}
                {deleting ? 'Eliminando...' : 'Eliminar mi cuenta y datos'}
              </button>
            </div>
          ) : (
            <pre
              style={{
                maxHeight: 340,
                overflowY: 'auto',
                whiteSpace: 'pre-wrap',
                fontFamily: 'inherit',
                fontSize: 12.5,
                lineHeight: 1.6,
                padding: 12,
                borderRadius: 10,
                border: '1px solid var(--color-rule-2)',
                background: 'var(--color-paper-2)',
                margin: 0,
              }}
            >
              {tab === 'privacidad' ? PRIVACY_NOTICE_BODY : TERMS_BODY}
            </pre>
          )}
        </div>
      </div>
    </div>,
    document.body,
  );
}
