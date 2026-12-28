param(
    [switch]$Rapido
)

$ErrorActionPreference = "Stop"

Write-Host "==> 1/3 Actualizando repositorio..." -ForegroundColor Cyan
git pull origin main

# Detectar versión automáticamente desde pubspec.yaml
$pubspec = Get-Content "pubspec.yaml" -Raw
$versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)')
$ver = if ($versionMatch.Success) { $versionMatch.Groups[1].Value } else { "latest" }

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) {
    Write-Error "No se encontró adb.exe en $adb. Verifica tu Android SDK."
}

if ($Rapido) {
    Write-Host "==> 2/3 Compilando APK rápido (debug) v$ver..." -ForegroundColor Cyan
    flutter build apk --debug
    $apkPath = "build\app\outputs\flutter-apk\app-debug.apk"
} else {
    Write-Host "==> 2/3 Compilando APK final (release) v$ver..." -ForegroundColor Cyan
    flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
    $apkPath = "build\app\outputs\flutter-apk\ConstructCheck-v$ver.apk"
    Copy-Item "build\app\outputs\flutter-apk\app-release.apk" $apkPath -Force
}

Write-Host "==> 3/3 Instalando en celular conectado ($apkPath)..." -ForegroundColor Cyan
& $adb install -r $apkPath

Write-Host "Listo: ConstructCheck v$ver instalado en tu celular." -ForegroundColor Green
