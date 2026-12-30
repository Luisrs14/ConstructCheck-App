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
const LOCAL_ENV_FILE = path.join(WEB_ROOT, '.env.screenshots.local');

// Always omit the embedded Android Emulator tab from all Web captures
const EXCLUDED_TAB_PATTERN = /emulador|emulator|app-preview/i;
const MIN_ADMIN_SCREENS_PER_THEME = 4;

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

function loadLocalScreenshotEnv() {
  if (!fs.existsSync(LOCAL_ENV_FILE)) return {};
  const result = {};
  const raw = fs.readFileSync(LOCAL_ENV_FILE, 'utf8').replace(/^\uFEFF/, '');
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.replace(/^\uFEFF/, '').trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    const key = trimmed.slice(0, eq).trim();
    const val = trimmed.slice(eq + 1).trim().replace(/^['"]|['"]$/g, '');
    result[key] = val;
  }
  return result;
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
    all: false,
    themes: ['light', 'dark'],
    viewports: ['desktop', 'mobile'],
    random: 0,
    outDir: DEFAULT_OUT_DIR,
    fullPage: false,
  };

  for (const arg of argv) {
    if (arg === '--local') opts.local = true;
    else if (arg === '--all') opts.all = true;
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
  const current = await page.evaluate(() => document.documentElement.dataset.mode || 'light');
  if (current === theme) {
    await page.waitForTimeout(150);
    return;
  }

  // Try multi-option segmented switcher first if present
  const labelMap = { light: /light/i, dark: /dusk|dark/i };
  const segBtn = page
    .locator('.theme-segmented-btn')
    .filter({ hasText: labelMap[theme] || theme })
    .first();
  if (await segBtn.isVisible().catch(() => false)) {
    await segBtn.click();
    await page.waitForTimeout(250);
    return;
  }

  // Try 2-mode toggle button (toggles light <-> dark)
  const toggleBtn = page.locator('.theme-toggle-btn').first();
  if (await toggleBtn.isVisible().catch(() => false)) {
    await toggleBtn.click();
    await page.waitForTimeout(250);
    const afterClick = await page.evaluate(() => document.documentElement.dataset.mode || 'light');
    if (afterClick === theme) return;
  }

  // Direct DOM + localStorage fallback (never reload on live Firestore streams)
  await page.evaluate((t) => {
    localStorage.setItem('cc_theme_mode', t);
    document.documentElement.dataset.mode = t;
  }, theme);
  await page.waitForTimeout(250);
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  const localEnv = loadLocalScreenshotEnv();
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

    const email = (process.env.CC_WEB_EMAIL || localEnv.CC_WEB_EMAIL || '').trim();
    const password = (process.env.CC_WEB_PASSWORD || localEnv.CC_WEB_PASSWORD || '').trim();
    const hasCreds = Boolean(email && password);
    let savedCount = 0;

    for (const vpName of opts.viewports) {
      const viewport = VIEWPORT_MAP[vpName];
      const context = await browser.newContext({
        viewport,
        deviceScaleFactor: 2,
      });
      const page = await context.newPage();

      await page.goto(opts.url, { waitUntil: 'domcontentloaded', timeout: 30000 });
      await page.waitForSelector('#email, .sidebar-nav', { timeout: 20000 }).catch(() => {});
      await page.waitForTimeout(900);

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

      // 2. Capture Admin dashboard screens (>= 4 different screens per theme, NEVER Android Emulator)
      if (hasCreds) {
        await applyTheme(page, opts.themes[0]);
        await page.fill('#email', email);
        await page.fill('#password', password);
        await page.click('button[type="submit"]');
        await page.waitForSelector('.sidebar-nav .nav-item', { timeout: 20000 });
        await page.waitForTimeout(1200);

        // Dismiss mandatory legal consent modal if displayed (checks ALL required checkboxes)
        const consentDialog = page.locator('[aria-label="Consentimiento legal LFPDPPP"]');
        if (await consentDialog.isVisible().catch(() => false)) {
          const boxes = consentDialog.locator('input[type="checkbox"]');
          const boxCount = await boxes.count();
          for (let b = 0; b < boxCount; b++) {
            await boxes.nth(b).check().catch(() => {});
          }
          const acceptBtn = consentDialog.locator('button.btn-primary').first();
          if (await acceptBtn.isVisible().catch(() => false)) {
            await acceptBtn.click().catch(() => {});
            await consentDialog.waitFor({ state: 'hidden', timeout: 10000 }).catch(() => {});
            await page.waitForTimeout(500);
          }
        }

        // Collect all non-emulator sidebar tabs
        const navButtons = page.locator('.sidebar-nav .nav-item');
        const totalTabs = await navButtons.count();
        const eligibleTabs = [];
        for (let i = 0; i < totalTabs; i++) {
          const rawText = (await navButtons.nth(i).innerText().catch(() => '')) || '';
          const label = rawText.split('\n')[0].trim();
          if (EXCLUDED_TAB_PATTERN.test(label)) {
            continue; // Always omit Android Emulator
          }
          eligibleTabs.push({ idx: i, label: label || `tab_${i}` });
        }

        // Enforce at least 4 different Admin screens per theme (even when --random is used)
        let selectedTabs = eligibleTabs;
        if (opts.random > 0) {
          const count = Math.min(
            eligibleTabs.length,
            Math.max(MIN_ADMIN_SCREENS_PER_THEME, opts.random),
          );
          selectedTabs = [...eligibleTabs].sort(() => Math.random() - 0.5).slice(0, count);
        }

        for (const theme of opts.themes) {
          const dir = path.join(opts.outDir, vpName, theme);
          fs.mkdirSync(dir, { recursive: true });
          await applyTheme(page, theme);

          // In --all mode ("Y"), capture ALL non-emulator Admin screens in EVERY theme.
          // In quick mode ("N"), guarantee at least 4 distinct Admin screens on secondary theme.
          const tabsForTheme =
            !opts.all && theme !== opts.themes[0] && opts.random === 0
              ? selectedTabs.slice(0, Math.max(MIN_ADMIN_SCREENS_PER_THEME, 4))
              : selectedTabs;

          for (const { idx, label } of tabsForTheme) {
            if (vpName === 'mobile') {
              const menuBtn = page.locator('.topbar .menu-toggle');
              if (await menuBtn.isVisible().catch(() => false)) {
                await menuBtn.click();
                await page.waitForTimeout(250);
              }
            }
            await navButtons.nth(idx).click();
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
        '\nNota: Para capturar también las 4+ pantallas internas del Admin en la Web (omitiendo el Emulador),\n' +
          'crea el archivo local (ignorado en Git) web_dashboard\\.env.screenshots.local con:\n' +
          '  CC_WEB_EMAIL=admin@constructcheck.mx\n' +
          '  CC_WEB_PASSWORD=TU_PASSWORD\n' +
          'o pásalas como variables de entorno antes de ejecutar.',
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
