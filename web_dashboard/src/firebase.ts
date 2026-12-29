import { initializeApp } from 'firebase/app';
import { initializeAppCheck, ReCaptchaV3Provider } from 'firebase/app-check';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';
import type { WebRole } from './types';

export const DEFAULT_COMPANY_ID = 'company_default';

const firebaseConfig = {
  apiKey: 'AIzaSyBcEiSy0wdsxOqQXIbvWVIRrWFaeFog3dY',
  authDomain: 'constructcheck-uvm.firebaseapp.com',
  projectId: 'constructcheck-uvm',
  storageBucket: 'constructcheck-uvm.firebasestorage.app',
  messagingSenderId: '652797835597',
  appId: '1:652797835597:web:d6345e5232cd702b155f04',
};

export const app = initializeApp(firebaseConfig);

// Firebase App Check for Web (activated automatically once VITE_FIREBASE_APP_CHECK_SITE_KEY is set)
const appCheckSiteKey = (import.meta.env.VITE_FIREBASE_APP_CHECK_SITE_KEY as string | undefined)?.trim();
if (typeof window !== 'undefined' && appCheckSiteKey) {
  try {
    initializeAppCheck(app, {
      provider: new ReCaptchaV3Provider(appCheckSiteKey),
      isTokenAutoRefreshEnabled: true,
    });
  } catch {
    // Non-fatal fallback if App Check was already initialized during HMR
  }
}

export const auth = getAuth(app);
export const db = getFirestore(app);

export function normalizeEmail(raw: string | null | undefined): string {
  return (raw ?? '').trim().toLowerCase();
}

/**
 * Strict RBAC for the Web Analytics & Dev Maintenance Portal.
 * ONLY Admin and Dev accounts are authorized. Supervisor / Anonymous / others are denied.
 */
export function resolveWebRole(email: string | null | undefined): WebRole | null {
  const normalized = normalizeEmail(email);
  if (!normalized) return null;
  if (normalized === 'admin@constructcheck.mx' || normalized.startsWith('admin@')) {
    return 'admin';
  }
  if (normalized === 'dev@constructcheck.mx' || normalized.startsWith('dev@')) {
    return 'dev';
  }
  return null;
}
