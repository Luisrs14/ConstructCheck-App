# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Local (Windows)
- **Versión vigente (`pubspec.yaml`):** `3.11.0+55` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo en este turno:**
  - **Badge de Chat solo para mensajes sin leer del otro rol (App y Web):** Se implementó `unreadChatCountForObra` + `markChatRead` (persistido en `SharedPreferences` en App y `localStorage` en Web) de modo que Admin solo ve contador rojo cuando el Supervisor envía mensajes nuevos y viceversa, limpiándose al abrir o responder el chat.
  - **Toast flotante tipo Windows 11 + Botones `Guardar` y `Deshacer`:** Se sustituyó la barra verde fija en Web por un toast compacto abajo a la derecha (auto-cierre 3.8 s + botón `X` pequeño translúcido), se renombró el botón de nueva línea a **`Guardar`** (App y Web) y se agregó **`Deshacer`** en líneas completadas para revertir y recalcular el % automáticamente.
  - **Bitácora día a día por línea + Completar solo con evidencia (App y Web):** Cada línea (`SubtareaAvanceModel` / `SubtareaAvance`) guarda su `bitacora` cronológica (avances diarios con foto/nota del Supervisor, comentarios del Admin y solicitudes de terminación); el Admin solo puede pulsar **`Completar`** cuando existe evidencia registrada por el Supervisor.
  - **Verificación y entrega:** `dart analyze` (0 errores), `flutter test` (32/32), `npm run build` + deploy Hosting (`https://constructcheck-uvm.web.app`), captura verificada en `docs/screenshots/2026-12-30/v3.11.0/` y APK `ConstructCheck-v3.11.0.apk`.
- **Pendiente / Siguiente paso esperado:**
  - Sin cambios locales sueltos; listo para retomar desde Local o Nube tras `git pull origin main`.
