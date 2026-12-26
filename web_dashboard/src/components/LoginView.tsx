import { useState, type FormEvent } from 'react';
import { signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { Code2, HardHat, Lock, ShieldCheck } from 'lucide-react';
import { auth, resolveWebRole } from '../firebase';

export function LoginView() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setLoading(true);

    try {
      const normalized = email.trim().toLowerCase();
      const expectedRole = resolveWebRole(normalized);
      if (!expectedRole) {
        setError(
          'Acceso denegado: este portal web es exclusivo para perfiles Admin (admin@...) y Dev (dev@...).',
        );
        setLoading(false);
        return;
      }

      const cred = await signInWithEmailAndPassword(auth, normalized, password);
      const role = resolveWebRole(cred.user.email);
      if (!role) {
        await signOut(auth);
        setError('Tu cuenta no tiene permisos de Administrador ni Desarrollador.');
      }
    } catch (err: unknown) {
      const code = (err as { code?: string })?.code ?? '';
      if (code === 'auth/invalid-credential' || code === 'auth/wrong-password' || code === 'auth/user-not-found') {
        setError('Correo o contraseña incorrectos en Firebase Auth.');
      } else if (code === 'auth/too-many-requests') {
        setError('Demasiados intentos fallidos. Espera unos minutos.');
      } else {
        setError('No se pudo autenticar con Firebase. Verifica tus credenciales y conexión.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="login-shell">
      <div className="login-card">
        <div className="login-brand">
          <div className="brand-icon">
            <HardHat size={24} aria-hidden="true" />
          </div>
          <div>
            <h1>ConstructCheck Web</h1>
            <p>Analítica y Portal de Mantenimiento</p>
          </div>
        </div>

        <div className="rbac-notice">
          <ShieldCheck size={18} className="rbac-notice-icon" aria-hidden="true" />
          <span>
            Acceso restringido únicamente a <strong>Administrador</strong> y{' '}
            <strong>Desarrollador (Dev)</strong> mediante Firebase Auth (<code>constructcheck-uvm</code>).
          </span>
        </div>

        {error && <div className="alert-error">{error}</div>}

        <form onSubmit={handleSubmit}>
          <div className="form-group">
            <label htmlFor="email">Correo electrónico corporativo</label>
            <input
              id="email"
              type="email"
              className="input"
              placeholder="admin@constructcheck.mx o dev@constructcheck.mx"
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
              <Lock size={13} /> admin@constructcheck.mx
            </button>
            <button
              type="button"
              className="chip-btn"
              onClick={() => setEmail('dev@constructcheck.mx')}
            >
              <Code2 size={13} /> dev@constructcheck.mx
            </button>
          </div>

          <button type="submit" className="btn btn-primary btn-full" disabled={loading}>
            {loading ? 'Validando credenciales…' : 'Iniciar Sesión en Portal Web'}
          </button>
        </form>
      </div>
    </div>
  );
}
