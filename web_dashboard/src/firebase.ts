import { initializeApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';
import type { WebRole } from './types';

const firebaseConfig = {
  apiKey: 'AIzaSyBcEiSy0wdsxOqQXIbvWVIRrWFaeFog3dY',
  authDomain: 'constructcheck-uvm.firebaseapp.com',
  projectId: 'constructcheck-uvm',
  storageBucket: 'constructcheck-uvm.firebasestorage.app',
  messagingSenderId: '652797835597',
  appId: '1:652797835597:web:d6345e5232cd702b155f04',
};

export const app = initializeApp(firebaseConfig);
export const auth = getAuth(app);
export const db = getFirestore(app);

/**
 * Strict RBAC for the Web Analytics & Dev Maintenance Portal.
 * ONLY Admin and Dev accounts are authorized. Supervisor / Anonymous / others are denied.
 */
export function resolveWebRole(email: string | null | undefined): WebRole | null {
  if (!email) return null;
  const normalized = email.trim().toLowerCase();
  if (normalized === 'admin@constructcheck.mx' || normalized.startsWith('admin@')) {
    return 'admin';
  }
  if (normalized === 'dev@constructcheck.mx' || normalized.startsWith('dev@')) {
    return 'dev';
  }
  return null;
}
