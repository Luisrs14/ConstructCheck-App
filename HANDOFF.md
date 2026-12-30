# ConstructCheck — Relevo de Sesiones (Local ↔ Nube)

> Archivo corto actualizado al final de cada turno para que la sesión **Local (Windows)** y la sesión **Remota (Nube)** retomen exactamente donde la otra terminó sin conflictos.

## Último turno completado
- **Fecha:** 2026-12-30
- **Sesión que cierra:** Nube (Remote Agent)
- **Versión vigente (`pubspec.yaml`):** `3.12.0+56` (punto de retorno visual previo en tag `punto-retorno-v3.5.0`)
- **Qué se hizo en este turno:**
  - **Rastreo GPS en vivo para Trabajador (`LocationService.watchLocation` + `AppProvider.startLiveLocationTracking`):** Se reemplazó la lectura única al arrancar la app por stream GPS continuo (`distanceFilter: 2 m`) + auto-actualización de respaldo cada 5 s mientras `KioscoScreen` o `EscanerScreen` están abiertos (con conteo de referencias y limpieza en `dispose()` para no gastar batería en otros perfiles).
  - **Mapa interactivo de geocerca en vivo (`WorkerLiveGeofenceMap` + `GeofenceBanner`):** Integrado en `KioscoScreen` (colapsable y expandible a modal 100 % sólido/opaco): siempre inicia con el **círculo de la geocerca centrado** en el mapa, permite al trabajador arrastrar/hacer zoom libremente sin secuestrar la cámara, muestra un pin diferenciado de persona con etiqueta **`Tú`**, línea conectora de distancia en vivo y botones rápidos para centrar obra, ir a mi ubicación o encuadrar ambos.
  - **Adaptabilidad y pruebas:** `_WorkerCarouselCard` ahora se adapta con `LayoutBuilder` para evitar overflow en pantallas compactas con el mapa abierto; se agregaron pruebas unitarias/widget de `WorkerLiveGeofenceMap` y `GeofenceBanner`.
- **Pendiente / Siguiente paso esperado:**
  - Sin cambios locales sueltos; listo para instalar en celular (`git pull origin main` + `instalar_android.ps1`) o retomar desde Local/Nube.
