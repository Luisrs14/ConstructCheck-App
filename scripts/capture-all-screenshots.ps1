<#
.SYNOPSIS
  Genera capturas PNG automáticas de la App Móvil (Flutter) y el Dashboard Web (Playwright)
  en docs\screenshots\ para revisión visual instantánea.

.EXAMPLE
  .\scripts\capture-all-screenshots.ps1
  .\scripts\capture-all-screenshots.ps1 -Themes all
  .\scripts\capture-all-screenshots.ps1 -Random 4
  $env:CC_WEB_EMAIL="admin@constructcheck.mx"; $env:CC_WEB_PASSWORD="***"; .\scripts\capture-all-screenshots.ps1
#>
param(
  [string]$Themes = "cosmicLight,closewise",
  [int]$Random = 0,
  [switch]$SkipWeb,
  [switch]$SkipMobile,
  [switch]$LocalWeb
)

$ErrorActionPreference = "Stop"

if (-not $SkipMobile) {
  Write-Host "`n[1/2] Capturando pantallas móviles (Flutter)..." -ForegroundColor Cyan
  $flutterArgs = @("test", "tool/ui_screenshots_test.dart", "--dart-define=THEMES=$Themes")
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
    $webArgs = @("scripts/capture-screenshots.mjs", "--themes=$webThemes")
    if ($Random -gt 0) { $webArgs += "--random=$Random" }
    if ($LocalWeb) { $webArgs += "--local" }
    & node @webArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }
}

Write-Host "`nCapturas guardadas en docs\screenshots\" -ForegroundColor Green
Get-ChildItem -Path "docs\screenshots" -Recurse -Filter "*.png" |
  Select-Object @{Name="Archivo";Expression={$_.FullName.Replace((Get-Location).Path + "\", "")}}, @{Name="KB";Expression={[math]::Round($_.Length / 1KB, 1)}} |
  Format-Table -AutoSize
