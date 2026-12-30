# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Local (Windows)
- **Versión vigente (`pubspec.yaml`):** `3.10.0+53` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo en este turno:**
  - **Acceso directo a Obra exacta (App y Web):** Tocar cualquier obra desde el Hub Admin (`AdminHubScreen` / `AdminHubView`) ahora abre directamente esa obra seleccionada (`/admin/avances?obraId=...` y `onOpenObra(obraId)` en `App.tsx`).
  - **Módulo de Validación de Avances Admin ↔ Supervisor con cálculo automático de %:** Se extendió `AvanceObraModel` / `AvanceObra` con `SubtareaAvanceModel` (`subtareas` con fecha límite, contador en vivo, foto/nota de evidencia y estado `pendiente | evidencia_enviada | validada | rechazada`). Las tareas nuevas inician en **0 %** sin sliders manuales: el Supervisor sube evidencias por línea (no puede alterar el % por su cuenta) y el porcentaje se recalcula automáticamente al validar cada línea el Admin.
  - **Tarjetas colapsadas por default + Chat en botón/modal:** En App Admin (`admin_avances_screen.dart`), App Supervisor (`supervisor_screen.dart`) y Web (`ModulesSuite.tsx`), cada tarea se muestra colapsada (solo nombre, `%` y chevron) y el chat Admin ↔ Supervisor pasó a un botón junto a `Nueva tarea` / `Presupuesto` que abre un modal/drawer **100 % sólido y opaco**.
  - **Verificación y entrega:** `dart analyze lib test tool` (0 errores), `flutter test` (32/32), `npm run build` + deploy a Firebase Hosting (`https://constructcheck-uvm.web.app`), capturas verificadas en `docs/screenshots/2026-12-30/v3.10.0/` y compilación del APK `ConstructCheck-v3.10.0.apk`.
- **Pendiente / Siguiente paso esperado:**
  - Sin cambios locales sueltos; listo para retomar desde Local o Nube tras `git pull origin main`.
