param(
    [switch]$Rapido
)

$ErrorActionPreference = "Stop"

Write-Host "==> 1/4 Actualizando repositorio..." -ForegroundColor Cyan
if (Test-Path "web_dashboard\tsconfig.tsbuildinfo") {
    git checkout -- web_dashboard/tsconfig.tsbuildinfo 2>$null
    Remove-Item "web_dashboard\tsconfig.tsbuildinfo" -Force -ErrorAction SilentlyContinue
}
git pull origin main
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: 'git pull origin main' falló. Se detiene la compilación para no instalar una versión vieja." -ForegroundColor Red
    exit 1
}
$commitLine = git log -1 --oneline
Write-Host "    Commit activo: $commitLine" -ForegroundColor DarkGray

# Detectar versión automáticamente desde pubspec.yaml
$pubspec = Get-Content "pubspec.yaml" -Raw
$versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+\+[0-9]+)')
$fullVer = if ($versionMatch.Success) { $versionMatch.Groups[1].Value } else { "latest" }
$ver = $fullVer.Split('+')[0]

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) {
    Write-Error "No se encontró adb.exe en $adb. Verifica tu Android SDK."
}

Write-Host "==> 2/4 Refrescando dependencias Flutter (v$fullVer)..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { exit 1 }

if ($Rapido) {
    Write-Host "==> 3/4 Compilando APK rápido (debug) v$fullVer..." -ForegroundColor Cyan
    flutter build apk --debug
    if ($LASTEXITCODE -ne 0) { exit 1 }
    $apkPath = "build\app\outputs\flutter-apk\app-debug.apk"
} else {
    Write-Host "==> 3/4 Compilando APK final (release) v$fullVer..." -ForegroundColor Cyan
    flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
    if ($LASTEXITCODE -ne 0) { exit 1 }
    $apkPath = "build\app\outputs\flutter-apk\ConstructCheck-v$ver.apk"
    Copy-Item "build\app\outputs\flutter-apk\app-release.apk" $apkPath -Force
}

Write-Host "==> 4/4 Instalando en celular conectado ($apkPath)..." -ForegroundColor Cyan
& $adb install -r $apkPath
if ($LASTEXITCODE -ne 0) { exit 1 }

$installed = & $adb shell dumpsys package com.uvm.constructcheck | Select-String "versionName|versionCode" | Select-Object -First 2
Write-Host "Listo: ConstructCheck v$fullVer instalado en tu celular." -ForegroundColor Green
if ($installed) {
    Write-Host "Verificado en el dispositivo:" -ForegroundColor DarkGray
    $installed | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
}
