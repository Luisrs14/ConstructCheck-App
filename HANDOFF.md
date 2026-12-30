# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Local (Windows)
- **Versión vigente (`pubspec.yaml`):** `3.10.1+54` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo en este turno:**
  - **Fix de guardado de líneas de validación (`firestore.rules` desplegado):** Se agregaron `subtareas` (lista acotada `<= 100`) y `fechaLimite` (fecha opcional) a `isValidAvanceObra` y `'subtareas'` al `allow update` del Supervisor en `firestore.rules`, desplegando reglas + Hosting a `constructcheck-uvm`.
  - **Botón de Chat en barra superior (Web y App):** En Web (`App.tsx`) se ubicó `Chat (N)` en la topbar superior derecha junto a la campanita de notificaciones (al entrar a Obra); en App (`admin_avances_screen.dart` y `supervisor_screen.dart`) se movió el ícono de Chat con badge rojo al `AppBar` superior derecho junto a `+` / sincronizar.
  - **Escritorio expandido por default + botón físico `↵ Enviar`:** En Web escritorio (`>= 820px`) las tarjetas de tareas abren expandidas por default manteniendo su chevron para colapsar (móvil sigue colapsado por default), y cada línea nueva muestra botón físico sólido **`↵ Enviar`** con estado `Guardando…` y aviso inline ante errores.
  - **Verificación y entrega:** `dart analyze` (0 errores), `flutter test` (32/32), `npm run build` + deploy `firestore:rules,hosting`, captura verificada en `docs/screenshots/2026-12-30/v3.10.1/` y APK `ConstructCheck-v3.10.1.apk`.
- **Pendiente / Siguiente paso esperado:**
  - Sin cambios locales sueltos; listo para retomar desde Local o Nube tras `git pull origin main`.
