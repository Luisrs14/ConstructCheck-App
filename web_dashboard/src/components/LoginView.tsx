import { useState, type FormEvent } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Code2,
  HardHat,
  Lock,
  Moon,
  Sun,
} from 'lucide-react';
import { signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { auth, normalizeEmail, resolveWebRole } from '../firebase';

interface LoginViewProps {
  themeMode: 'light' | 'dark';
  onToggleTheme: () => void;
  onOpenLegal?: (page: 'privacidad' | 'terminos') => void;
}

export function LoginView({ themeMode, onToggleTheme, onOpenLegal }: LoginViewProps) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [emailTouched, setEmailTouched] = useState(false);
  const [passwordTouched, setPasswordTouched] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Video 2 State #9: Real-time inline field validation with exact fix hint
  const trimmedEmail = normalizeEmail(email);
  const hasBasicEmailFormat = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmedEmail);
  const resolvedRole = hasBasicEmailFormat ? resolveWebRole(trimmedEmail) : null;

  const emailInlineError = (() => {
    if (!emailTouched && !email) return null;
    if (!trimmedEmail) return 'Ingresa tu correo corporativo.';
    if (!trimmedEmail.includes('@') || !hasBasicEmailFormat) {
      return 'Agrega un dominio válido, ej. admin@constructcheck.mx';
    }
    if (!resolvedRole) {
      return 'Solo cuentas admin@ o dev@ tienen acceso a este portal.';
    }
    return null;
  })();

  const emailValid = Boolean(trimmedEmail && hasBasicEmailFormat && resolvedRole);

  const passwordInlineError = (() => {
    if (!passwordTouched) return null;
    if (!password) return 'Ingresa tu contraseña.';
    if (password.length < 6) return 'La contraseña debe tener al menos 6 caracteres.';
    return null;
  })();

  const passwordValid = password.length >= 6;

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setEmailTouched(true);
    setPasswordTouched(true);
    setError(null);

    if (!emailValid || !passwordValid) {
      return;
    }

    setLoading(true);
    try {
      const cred = await signInWithEmailAndPassword(auth, trimmedEmail, password);
      const role = resolveWebRole(cred.user.email);
      if (!role) {
        await signOut(auth);
        setError('Tu cuenta no cuenta con permisos de Administrador o Desarrollador.');
      }
    } catch (err: unknown) {
      const code = (err as { code?: string })?.code ?? '';
      if (
        code === 'auth/invalid-credential' ||
        code === 'auth/wrong-password' ||
        code === 'auth/user-not-found'
      ) {
        setError('Correo o contraseña incorrectos. Verifica tus datos e intenta de nuevo.');
      } else if (code === 'auth/too-many-requests') {
        setError('Demasiados intentos fallidos. Espera unos minutos antes de reintentar.');
      } else {
        setError('Sin conexión con Firebase. Revisa tu red e intenta de nuevo.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="login-shell">
      <div className="login-theme-corner">
        <button
          type="button"
          className="theme-toggle-btn"
          onClick={onToggleTheme}
          aria-label="Cambiar tema visual"
        >
          {themeMode === 'dark' ? (
            <>
              <Moon size={14} aria-hidden="true" /> Dusk
            </>
          ) : (
            <>
              <Sun size={14} aria-hidden="true" /> Cosmic Light
            </>
          )}
        </button>
      </div>

      <div className="login-card">
        <div className="login-brand">
          <div className="brand-icon">
            <HardHat size={24} aria-hidden="true" />
          </div>
          <div>
            <h1>ConstructCheck</h1>
            <p>Admin y Dev</p>
          </div>
        </div>

        {error && (
          <div className="alert-error ui-error-inline" role="alert">
            <AlertCircle size={16} aria-hidden="true" />
            <span>{error}</span>
          </div>
        )}

        <form onSubmit={handleSubmit} noValidate>
          <div className="form-group">
            <label htmlFor="email">Correo</label>
            <div className="input-validated-wrap">
              <input
                id="email"
                type="email"
                className={`input ${emailInlineError ? 'input-error' : emailValid ? 'input-valid' : ''}`}
                placeholder="admin@constructcheck.mx"
                value={email}
                onChange={(e) => {
                  setEmail(e.target.value);
                  if (error) setError(null);
                }}
                onBlur={() => setEmailTouched(true)}
                required
                autoComplete="username"
                aria-invalid={Boolean(emailInlineError)}
              />
              {emailValid && (
                <CheckCircle2
                  size={16}
                  className="input-status-icon is-valid"
                  aria-hidden="true"
                />
              )}
              {emailInlineError && (
                <AlertCircle
                  size={16}
                  className="input-status-icon is-error"
                  aria-hidden="true"
                />
              )}
            </div>
            {emailInlineError && (
              <div className="field-error-hint" role="alert">
                {emailInlineError}
              </div>
            )}
          </div>

          <div className="form-group">
            <label htmlFor="password">Contraseña</label>
            <div className="input-validated-wrap">
              <input
                id="password"
                type="password"
                className={`input ${passwordInlineError ? 'input-error' : passwordValid ? 'input-valid' : ''}`}
                placeholder="••••••••"
                value={password}
                onChange={(e) => {
                  setPassword(e.target.value);
                  if (error) setError(null);
                }}
                onBlur={() => setPasswordTouched(true)}
                required
                autoComplete="current-password"
                aria-invalid={Boolean(passwordInlineError)}
              />
              {passwordValid && (
                <CheckCircle2
                  size={16}
                  className="input-status-icon is-valid"
                  aria-hidden="true"
                />
              )}
              {passwordInlineError && (
                <AlertCircle
                  size={16}
                  className="input-status-icon is-error"
                  aria-hidden="true"
                />
              )}
            </div>
            {passwordInlineError && (
              <div className="field-error-hint" role="alert">
                {passwordInlineError}
              </div>
            )}
          </div>

          <div className="quick-chips">
            <button
              type="button"
              className="chip-btn"
              onClick={() => {
                setEmail('admin@constructcheck.mx');
                setEmailTouched(true);
              }}
            >
              <Lock size={13} aria-hidden="true" /> Admin
            </button>
            <button
              type="button"
              className="chip-btn"
              onClick={() => {
                setEmail('dev@constructcheck.mx');
                setEmailTouched(true);
              }}
            >
              <Code2 size={13} aria-hidden="true" /> Dev
            </button>
          </div>

          <button type="submit" className="btn btn-primary btn-full" disabled={loading}>
            {loading ? 'Ingresando…' : 'Iniciar sesión'}
          </button>
        </form>

        <div className="login-legal-links">
          <a
            href="/privacidad"
            onClick={(e) => {
              if (onOpenLegal) {
                e.preventDefault();
                onOpenLegal('privacidad');
              }
            }}
          >
            Aviso de Privacidad
          </a>
          <span aria-hidden="true">·</span>
          <a
            href="/terminos"
            onClick={(e) => {
              if (onOpenLegal) {
                e.preventDefault();
                onOpenLegal('terminos');
              }
            }}
          >
            Términos y Condiciones
          </a>
        </div>
      </div>
    </div>
  );
}
