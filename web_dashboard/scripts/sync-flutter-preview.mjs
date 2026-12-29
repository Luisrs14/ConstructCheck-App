import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const webDashboardDir = path.resolve(__dirname, '..');
const repoRoot = path.resolve(webDashboardDir, '..');
const flutterWebOut = path.join(repoRoot, 'build', 'web');
const targetDir = path.join(webDashboardDir, 'public', 'app-preview');

const shouldBuildFlutter = process.argv.includes('--build');

if (shouldBuildFlutter) {
  console.log('Compilando Flutter Web (/app-preview/)...');
  execSync(
    'flutter build web --release --base-href /app-preview/ --pwa-strategy=none',
    {
      cwd: repoRoot,
      stdio: 'inherit',
    },
  );
}

if (!fs.existsSync(flutterWebOut)) {
  console.error(
    `No se encontró ${flutterWebOut}. Ejecuta primero: flutter build web --release --base-href /app-preview/ --pwa-strategy=none`,
  );
  process.exit(1);
}

fs.rmSync(targetDir, { recursive: true, force: true });
fs.mkdirSync(targetDir, { recursive: true });
fs.cpSync(flutterWebOut, targetDir, { recursive: true });
fs.rmSync(path.join(targetDir, 'flutter_service_worker.js'), { force: true });

// Security hardening: strip all public *.map source maps from production Hosting assets
function stripSourceMaps(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      stripSourceMaps(fullPath);
    } else if (entry.name.endsWith('.map')) {
      fs.rmSync(fullPath, { force: true });
    }
  }
}
stripSourceMaps(targetDir);

// Extract version from pubspec.yaml
let version = '2.8.0';
try {
  const pubspec = fs.readFileSync(path.join(repoRoot, 'pubspec.yaml'), 'utf8');
  const match = pubspec.match(/^version:\s*([^\s#]+)/m);
  if (match) version = match[1].trim();
} catch {
  // keep default
}

let commit = 'local';
let branch = 'main';
try {
  commit = execSync('git rev-parse --short HEAD', { cwd: repoRoot })
    .toString()
    .trim();
  branch = execSync('git rev-parse --abbrev-ref HEAD', { cwd: repoRoot })
    .toString()
    .trim();
} catch {
  // ignore if git unavailable
}

const meta = {
  version,
  commit,
  branch,
  builtAt: new Date().toISOString(),
};

fs.writeFileSync(
  path.join(targetDir, 'preview-meta.json'),
  `${JSON.stringify(meta, null, 2)}\n`,
  'utf8',
);

console.log(`Vista previa Flutter sincronizada en ${targetDir} (v${version} @ ${commit}).`);
