# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Nube (Remote Agent)
- **Versión vigente (`pubspec.yaml`):** `3.7.1+50` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo recientemente:**
  - **Nube (`4c975b9`):** Se eliminó el tema `Closewise` (solo quedan `Cosmic Light` y `Dusk`) y se corrigió la pantalla en blanco de **Asistencias del Supervisor** (`AttendanceStatusBoard` ahora usa `LayoutBuilder` + `shrinkWrap: true` dentro de `SingleChildScrollView` y permite inspección en modo solo lectura).
  - **Local (`ffe59bf..57ee96d`):** Se agregó el sistema automático de capturas locales (`scripts/capture-all-screenshots.ps1`, `tool/ui_screenshots_test.dart`, `web_dashboard/scripts/capture-screenshots.mjs`, ignorando `docs/screenshots/` y `.env.screenshots.local` en `.gitignore`), más `AppProvider.seedForPreview`, `isExpanded: true` en el dropdown de `AppSidePanel`, `BsCard` sobre `Material`, `fontFamily: 'Epilogue'` en `SmoothSegmentedControl` y guardia `try/catch` en `DevPanelScreen`.
  - **Nube (este commit):** Se formalizó la regla #7 en `AGENTS.md` y se creó este `HANDOFF.md`.
- **Pendiente / Siguiente paso esperado:**
  - Turno en **sesión Local**: el usuario compartirá un video con tips visuales y la sesión local usará las capturas locales para analizar y aplicar mejoras de UI (recordando mantener todas las ventanas emergentes/modales **100 % sólidas y opacas**, sin transparencia).
