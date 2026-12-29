/**
 * OWASP Web Security, Sanitization, File Validation & Mexican B2B Tax Utilities.
 * - Preserves Spanish names with apostrophes (O'Connor, D'Angelo), accents (José, Peña),
 *   and diaeresis (Agüero) while stripping XSS/script/HTML injection vectors.
 * - Enforces strict JPEG/PNG MIME + magic-byte validation and 5 MB max upload cap.
 * - Computes transparent B2B subscription pricing with Mexico IVA (16%).
 */

export const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MB
export const ALLOWED_IMAGE_MIMES = new Set(['image/jpeg', 'image/png']);
export const MEXICO_IVA_RATE = 0.16;

export function sanitizeText(raw: string, maxLength = 300): string {
  let clean = raw
    // Strip ASCII control characters (keeping normal whitespace)
    .replace(/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/g, '')
    // Strip script blocks and raw HTML tags
    .replace(/<\s*script[^>]*>[\s\S]*?<\s*\/\s*script\s*>/gi, '')
    .replace(/<[^>]*>/g, '')
    // Strip dangerous URI schemes and inline event handlers
    .replace(/(javascript|vbscript|data\s*:\s*text\/html)\s*:/gi, '')
    .replace(/\bon[a-z]+\s*=/gi, '')
    .replace(/\s{2,}/g, ' ')
    .trim();

  if (clean.length > maxLength) {
    clean = clean.slice(0, maxLength).trim();
  }
  return clean;
}

export function normalizeEmail(raw: string): string {
  return raw.trim().toLowerCase();
}

export async function validateImageFile(file: File): Promise<string | null> {
  if (!file || file.size === 0) {
    return 'El archivo de imagen está vacío.';
  }
  if (file.size > MAX_IMAGE_BYTES) {
    return 'La imagen supera el límite máximo permitido de 5 MB.';
  }
  const mime = (file.type || '').toLowerCase();
  if (!ALLOWED_IMAGE_MIMES.has(mime)) {
    return 'Formato no permitido. Solo se aceptan imágenes JPEG o PNG.';
  }
  // Verify magic bytes (prevents renamed executable / SVG / HTML spoofing)
  const header = new Uint8Array(await file.slice(0, 8).arrayBuffer());
  const isJpeg = header.length >= 3 && header[0] === 0xff && header[1] === 0xd8 && header[2] === 0xff;
  const isPng =
    header.length >= 8 &&
    header[0] === 0x89 &&
    header[1] === 0x50 &&
    header[2] === 0x4e &&
    header[3] === 0x47 &&
    header[4] === 0x0d &&
    header[5] === 0x0a &&
    header[6] === 0x1a &&
    header[7] === 0x0a;
  if (!isJpeg && !isPng) {
    return 'El contenido del archivo no corresponde a una imagen JPEG o PNG válida.';
  }
  return null;
}

export interface SubscriptionPriceBreakdown {
  basePriceMxn: number;
  ivaRate: number;
  ivaAmountMxn: number;
  totalMxn: number;
}

export function computeMexicoSubscriptionPricing(
  basePriceMxn: number,
  ivaRate = MEXICO_IVA_RATE,
): SubscriptionPriceBreakdown {
  const safeBase = Math.max(0, Number(basePriceMxn) || 0);
  const ivaAmountMxn = Number((safeBase * ivaRate).toFixed(2));
  const totalMxn = Number((safeBase + ivaAmountMxn).toFixed(2));
  return {
    basePriceMxn: safeBase,
    ivaRate,
    ivaAmountMxn,
    totalMxn,
  };
}
