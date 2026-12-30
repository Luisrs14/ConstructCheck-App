# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Local (Windows)
- **Versión vigente (`pubspec.yaml`):** `3.9.0+52` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo en este turno:**
  - **Coherencia visual Admin App ↔ Admin Web:** Se rediseñó `AdminHubScreen` (`lib/screens/admin_hub_screen.dart`) con la misma identidad exacta del nuevo panel Web: Hero en vivo (`OPERACIÓN EN VIVO · HOY` con barras de asistencia/avance por obra), tarjeta única de prioridad con acento naranja (`#EA580C`), 2 grupos de filas limpias (`OPERACIÓN EN OBRA` y `PERSONAL, FINANZAS Y CONTROL`) con badges rojos de alerta (`#DC2626`) y banner offline.
  - **Miniatura de mapa Antes vs Después en solicitudes de Geocerca (App y Web):** Se crearon `lib/widgets/geofence_diff_preview.dart` (`flutter_map`) y `web_dashboard/src/components/GeofenceDiffPreview.tsx` (`Leaflet`), integrados en `AdminAprobacionesScreen` y `AprobacionesView` para mostrar lado a lado el mapa **ANTES** (slate) y **DESPUÉS** (naranja) con círculo real de radio en metros, desplazamiento del centro en metros y soporte Dusk.
  - **Verificación y entrega:** `dart analyze lib test tool` (0 errores), `flutter test` (30/30 incluyendo test de `GeofenceDiffPreview`), `npm run build` + deploy a Firebase Hosting (`https://constructcheck-uvm.web.app`), capturas locales verificadas en `docs/screenshots/2026-12-30/v3.9.0/` y compilación del APK `ConstructCheck-v3.9.0.apk`.
- **Pendiente / Siguiente paso esperado:**
  - Sin cambios locales sueltos; listo para retomar desde Local o Nube tras `git pull origin main`.
