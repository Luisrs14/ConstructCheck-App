<#
.SYNOPSIS
  Genera capturas PNG locales (nunca subidas a GitHub) de la App Móvil (Flutter)
  y el Dashboard Web (Playwright), agrupadas automáticamente por día y versión:
  docs\screenshots\<YYYY-MM-DD>\<vX.Y.Z>\mobile\ y ...\web\

  Al iniciar pregunta si deseas capturar TODAS las pantallas (Y) o el resumen rápido actual (N).

.EXAMPLE
  .\scripts\capture-all-screenshots.ps1
  .\scripts\capture-all-screenshots.ps1 -All
  .\scripts\capture-all-screenshots.ps1 -Quick
  .\scripts\capture-all-screenshots.ps1 -Random 4
#>
param(
  [string]$Themes = "cosmicLight,dusk",
  [int]$Random = 0,
  [switch]$All,
  [switch]$Quick,
  [switch]$SkipWeb,
  [switch]$SkipMobile,
  [switch]$LocalWeb
)

$ErrorActionPreference = "Stop"

# Pregunta interactiva (Y/N) salvo que se pase -All, -Quick o -Random explícitamente
$captureAll = $false
if ($All) {
  $captureAll = $true
} elseif ($Quick -or $Random -gt 0) {
  $captureAll = $false
} else {
  $answer = Read-Host "¿Quieres sacar captura de TODAS las pantallas (App + Web en ambos temas)? (Y/N)"
  $normalized = ($answer + "").Trim().ToUpperInvariant()
  $captureAll = ($normalized -eq "Y" -or $normalized -eq "S" -or $normalized -eq "SI" -or $normalized -eq "YES")
}

if ($captureAll) {
  $Themes = "all"
  Write-Host "Modo seleccionado: TODAS las pantallas (Y) — Light y Dusk, sin Emulador Android." -ForegroundColor Green
} else {
  Write-Host "Modo seleccionado: Resumen rápido (N) — mínimo 2 por perfil móvil y 4 Admin web por tema." -ForegroundColor Cyan
}

# Resolver día local (YYYY-MM-DD) y versión desde pubspec.yaml (vX.Y.Z)
$today = Get-Date -Format "yyyy-MM-dd"
$pubspecLine = Select-String -Path "pubspec.yaml" -Pattern "^version:\s*([0-9]+\.[0-9]+\.[0-9]+)" | Select-Object -First 1
$versionTag = if ($pubspecLine) { "v" + $pubspecLine.Matches[0].Groups[1].Value } else { "v0.0.0" }
$sessionDir = Join-Path "docs\screenshots" (Join-Path $today $versionTag)
$mobileOut = ($sessionDir + "\mobile") -replace "\\", "/"
$webOut = (Resolve-Path ".").Path + "\" + $sessionDir + "\web"

Write-Host "Carpeta local de capturas: $sessionDir" -ForegroundColor Yellow

if (-not $SkipMobile) {
  Write-Host "`n[1/2] Capturando pantallas móviles (Flutter)..." -ForegroundColor Cyan
  $flutterArgs = @(
    "test",
    "tool/ui_screenshots_test.dart",
    "--dart-define=THEMES=$Themes",
    "--dart-define=OUT_DIR=$mobileOut"
  )
  if ($captureAll) {
    $flutterArgs += "--dart-define=CAPTURE_ALL=true"
  }
  if ($Random -gt 0) {
    $flutterArgs += "--dart-define=RANDOM=$Random"
  }
  & flutter @flutterArgs
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if (-not $SkipWeb) {
  Write-Host "`n[2/2] Capturando pantallas del Dashboard Web (Playwright)..." -ForegroundColor Cyan
  $webThemes = $Themes -replace "cosmicLight", "light" -replace "dusk", "dark"
  Push-Location "web_dashboard"
  try {
    $webArgs = @(
      "scripts/capture-screenshots.mjs",
      "--themes=$webThemes",
      "--out=$webOut"
    )
    if ($captureAll) { $webArgs += "--all" }
    if ($Random -gt 0) { $webArgs += "--random=$Random" }
    if ($LocalWeb) { $webArgs += "--local" }
    & node @webArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }
}

Write-Host "`nCapturas guardadas localmente en $sessionDir" -ForegroundColor Green
Get-ChildItem -Path $sessionDir -Recurse -Filter "*.png" |
  Select-Object @{Name="Archivo";Expression={$_.FullName.Replace((Get-Location).Path + "\", "")}}, @{Name="KB";Expression={[math]::Round($_.Length / 1KB, 1)}} |
  Format-Table -AutoSize
