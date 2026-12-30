import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn } from 'node:child_process';
import { chromium } from 'playwright-core';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WEB_ROOT = path.resolve(__dirname, '..');
const REPO_ROOT = path.resolve(WEB_ROOT, '..');
const DEFAULT_URL = 'https://constructcheck-uvm.web.app';

function readAppVersionTag() {
  try {
    const pubspec = fs.readFileSync(path.join(REPO_ROOT, 'pubspec.yaml'), 'utf8');
    const match = pubspec.match(/^version:\s*([0-9]+\.[0-9]+\.[0-9]+)/m);
    if (match) return `v${match[1]}`;
  } catch {
    // fallback
  }
  return 'v0.0.0';
}

function todayLocalIso() {
  const now = new Date();
  const y = String(now.getFullYear()).padStart(4, '0');
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

const DEFAULT_OUT_DIR = path.join(
  REPO_ROOT,
  'docs',
  'screenshots',
  todayLocalIso(),
  readAppVersionTag(),
  'web',
);

const VIEWPORT_MAP = {
  desktop: { width: 1440, height: 900 },
  mobile: { width: 390, height: 844 },
};

function parseArgs(argv) {
  const opts = {
    url: DEFAULT_URL,
    local: false,
    themes: ['light', 'dark'],
    viewports: ['desktop', 'mobile'],
    random: 0,
    outDir: DEFAULT_OUT_DIR,
    fullPage: false,
  };

  for (const arg of argv) {
    if (arg === '--local') opts.local = true;
    else if (arg === '--full-page') opts.fullPage = true;
    else if (arg.startsWith('--url=')) opts.url = arg.slice(6);
    else if (arg.startsWith('--out=')) opts.outDir = path.resolve(arg.slice(6));
    else if (arg.startsWith('--random=')) opts.random = Math.max(0, Number(arg.slice(9)) || 0);
    else if (arg.startsWith('--themes=')) {
      const raw = arg.slice(9).trim().toLowerCase();
      opts.themes =
        raw === 'all'
          ? ['light', 'dark']
          : raw.split(',').map((s) => s.trim()).filter(Boolean);
    } else if (arg.startsWith('--viewports=')) {
      opts.viewports = arg
        .slice(12)
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .filter((v) => v in VIEWPORT_MAP);
    }
  }
  return opts;
}

function findBrowserExecutable() {
  if (process.env.CHROME_PATH && fs.existsSync(process.env.CHROME_PATH)) {
    return process.env.CHROME_PATH;
  }
  const candidates =
    process.platform === 'win32'
      ? [
          path.join(process.env.PROGRAMFILES || 'C:\\Program Files', 'Google\\Chrome\\Application\\chrome.exe'),
          path.join(process.env['PROGRAMFILES(X86)'] || 'C:\\Program Files (x86)', 'Google\\Chrome\\Application\\chrome.exe'),
          path.join(process.env.PROGRAMFILES || 'C:\\Program Files', 'Microsoft\\Edge\\Application\\msedge.exe'),
          path.join(process.env['PROGRAMFILES(X86)'] || 'C:\\Program Files (x86)', 'Microsoft\\Edge\\Application\\msedge.exe'),
        ]
      : process.platform === 'darwin'
        ? [
            '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
            '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
          ]
        : [
            '/usr/bin/google-chrome',
            '/usr/bin/chromium',
            '/usr/bin/chromium-browser',
            '/usr/bin/microsoft-edge',
          ];

  for (const p of candidates) {
    if (fs.existsSync(p)) return p;
  }
  return undefined;
}

function slugify(text) {
  return text
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_|_$/g, '')
    .slice(0, 40);
}

async function waitForServer(url, timeoutMs = 15000) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    try {
      const res = await fetch(url);
      if (res.ok) return;
    } catch {
      // retry
    }
    await new Promise((r) => setTimeout(r, 350));
  }
  throw new Error(`No respondió el servidor local en ${url}`);
}

async function applyTheme(page, theme) {
  const labelMap = { light: 'Cosmic Light', dark: 'Dusk' };
  const btn = page
    .locator('.theme-segmented-btn, .theme-toggle-btn')
    .filter({ hasText: labelMap[theme] || theme })
    .first();
  if (await btn.isVisible().catch(() => false)) {
    await btn.click();
    await page.waitForTimeout(250);
    return;
  }
  await page.evaluate((t) => {
    localStorage.setItem('cc_theme_mode', t);
    document.documentElement.dataset.mode = t;
  }, theme);
  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForTimeout(300);
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  let previewProc = null;

  try {
    if (opts.local) {
      const distIndex = path.join(WEB_ROOT, 'dist', 'index.html');
      if (!fs.existsSync(distIndex)) {
        throw new Error('No existe web_dashboard/dist. Ejecuta primero "npm run build" o quita --local.');
      }
      opts.url = 'http://127.0.0.1:4173';
      previewProc = spawn(
        process.platform === 'win32' ? 'npx.cmd' : 'npx',
        ['vite', 'preview', '--host', '127.0.0.1', '--port', '4173', '--strictPort'],
        { cwd: WEB_ROOT, stdio: 'ignore' },
      );
      await waitForServer(opts.url);
    }

    const executablePath = findBrowserExecutable();
    const browser = await chromium.launch({
      headless: true,
      ...(executablePath ? { executablePath } : { channel: 'chrome' }),
    });

    const email = (process.env.CC_WEB_EMAIL || '').trim();
    const password = (process.env.CC_WEB_PASSWORD || '').trim();
    const hasCreds = Boolean(email && password);
    let savedCount = 0;

    for (const vpName of opts.viewports) {
      const viewport = VIEWPORT_MAP[vpName];
      const context = await browser.newContext({
        viewport,
        deviceScaleFactor: 2,
      });
      const page = await context.newPage();

      await page.goto(opts.url, { waitUntil: 'networkidle', timeout: 30000 });
      await page.waitForTimeout(800);

      // 1. Capture Login screen in each selected theme
      for (const theme of opts.themes) {
        const dir = path.join(opts.outDir, vpName, theme);
        fs.mkdirSync(dir, { recursive: true });
        await applyTheme(page, theme);
        const outPath = path.join(dir, '00_login.png');
        await page.screenshot({ path: outPath, fullPage: opts.fullPage });
        savedCount++;
        console.log(`Captured: ${path.relative(REPO_ROOT, outPath)}`);
      }

      // 2. If credentials provided via env vars, sign in and capture dashboard modules
      if (hasCreds) {
        await applyTheme(page, opts.themes[0]);
        await page.fill('#email', email);
        await page.fill('#password', password);
        await page.click('button[type="submit"]');
        await page.waitForSelector('.sidebar-nav .nav-item', { timeout: 20000 });
        await page.waitForTimeout(1200);

        // Dismiss mandatory legal consent modal if displayed
        const consentCheckbox = page.locator('input[type="checkbox"]').first();
        const consentBtn = page.getByRole('button', { name: /aceptar/i }).first();
        if (await consentBtn.isVisible().catch(() => false)) {
          if (await consentCheckbox.isVisible().catch(() => false)) {
            await consentCheckbox.check().catch(() => {});
          }
          await consentBtn.click().catch(() => {});
          await page.waitForTimeout(500);
        }

        const navButtons = page.locator('.sidebar-nav .nav-item');
        const totalTabs = await navButtons.count();
        let tabIndices = Array.from({ length: totalTabs }, (_, i) => i);
        if (opts.random > 0 && opts.random < tabIndices.length) {
          tabIndices = tabIndices.sort(() => Math.random() - 0.5).slice(0, opts.random);
        }

        for (const theme of opts.themes) {
          const dir = path.join(opts.outDir, vpName, theme);
          fs.mkdirSync(dir, { recursive: true });
          await applyTheme(page, theme);

          // For secondary themes, capture Hub + first 2 modules unless --themes=all
          const indicesForTheme =
            theme !== opts.themes[0] && opts.random === 0 && opts.themes.length < 3
              ? tabIndices.slice(0, 3)
              : tabIndices;

          for (let k = 0; k < indicesForTheme.length; k++) {
            const idx = indicesForTheme[k];
            if (vpName === 'mobile') {
              const menuBtn = page.locator('.topbar .menu-toggle');
              if (await menuBtn.isVisible().catch(() => false)) {
                await menuBtn.click();
                await page.waitForTimeout(250);
              }
            }
            const btn = navButtons.nth(idx);
            const label = ((await btn.innerText().catch(() => `tab_${idx}`)) || `tab_${idx}`)
              .split('\n')[0]
              .trim();
            await btn.click();
            await page.waitForTimeout(900);

            const file = `${String(idx + 1).padStart(2, '0')}_${slugify(label)}.png`;
            const outPath = path.join(dir, file);
            await page.screenshot({ path: outPath, fullPage: opts.fullPage });
            savedCount++;
            console.log(`Captured: ${path.relative(REPO_ROOT, outPath)}`);
          }
        }
      }

      await context.close();
    }

    await browser.close();
    console.log(`\nDone! ${savedCount} web screenshot(s) saved to ${path.relative(REPO_ROOT, opts.outDir)}`);
    if (!hasCreds) {
      console.log(
        'Tip: set $env:CC_WEB_EMAIL and $env:CC_WEB_PASSWORD before running to also capture all authenticated modules.',
      );
    }
  } finally {
    if (previewProc) {
      previewProc.kill();
    }
  }
}

main().catch((err) => {
  console.error('Screenshot capture failed:', err.message);
  process.exit(1);
});
