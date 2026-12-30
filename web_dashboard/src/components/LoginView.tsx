import { useState, type FormEvent } from 'react';
import { signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { Code2, HardHat, Lock, Moon, Sparkles, Sun } from 'lucide-react';
import { auth, normalizeEmail, resolveWebRole } from '../firebase';

export type WebThemeMode = 'light' | 'dark' | 'closewise';

interface LoginViewProps {
  themeMode: WebThemeMode;
  onSelectTheme: (mode: WebThemeMode) => void;
  onOpenLegal?: (page: 'privacidad' | 'terminos') => void;
}

export function LoginView({ themeMode, onSelectTheme, onOpenLegal }: LoginViewProps) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setLoading(true);

    try {
      const normalized = normalizeEmail(email);
      const expectedRole = resolveWebRole(normalized);
      if (!expectedRole) {
        setError('Solo cuentas Admin o Dev tienen acceso.');
        setLoading(false);
        return;
      }

      const cred = await signInWithEmailAndPassword(auth, normalized, password);
      const role = resolveWebRole(cred.user.email);
      if (!role) {
        await signOut(auth);
        setError('Sin permisos para este portal.');
      }
    } catch (err: unknown) {
      const code = (err as { code?: string })?.code ?? '';
      if (
        code === 'auth/invalid-credential' ||
        code === 'auth/wrong-password' ||
        code === 'auth/user-not-found'
      ) {
        setError('Correo o contraseña incorrectos.');
      } else if (code === 'auth/too-many-requests') {
        setError('Demasiados intentos. Espera unos minutos.');
      } else {
        setError('No se pudo conectar. Verifica tu red.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="login-shell">
      <div className="login-theme-corner">
        <div className="theme-switcher-group" role="group" aria-label="Seleccionar tema visual">
          <button
            type="button"
            className={`theme-switcher-pill ${themeMode === 'light' ? 'active' : ''}`}
            onClick={() => onSelectTheme('light')}
          >
            <Sun size={13} aria-hidden="true" /> Light
          </button>
          <button
            type="button"
            className={`theme-switcher-pill ${themeMode === 'dark' ? 'active' : ''}`}
            onClick={() => onSelectTheme('dark')}
          >
            <Moon size={13} aria-hidden="true" /> Dusk
          </button>
          <button
            type="button"
            className={`theme-switcher-pill ${themeMode === 'closewise' ? 'active' : ''}`}
            onClick={() => onSelectTheme('closewise')}
          >
            <Sparkles size={13} aria-hidden="true" /> Closewise
          </button>
        </div>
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

        {error && <div className="alert-error">{error}</div>}

        <form onSubmit={handleSubmit}>
          <div className="form-group">
            <label htmlFor="email">Correo</label>
            <input
              id="email"
              type="email"
              className="input"
              placeholder="admin@constructcheck.mx"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              autoComplete="username"
            />
          </div>

          <div className="form-group">
            <label htmlFor="password">Contraseña</label>
            <input
              id="password"
              type="password"
              className="input"
              placeholder="••••••••"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
              autoComplete="current-password"
            />
          </div>

          <div className="quick-chips">
            <button
              type="button"
              className="chip-btn"
              onClick={() => setEmail('admin@constructcheck.mx')}
            >
              <Lock size={13} aria-hidden="true" /> Admin
            </button>
            <button
              type="button"
              className="chip-btn"
              onClick={() => setEmail('dev@constructcheck.mx')}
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
