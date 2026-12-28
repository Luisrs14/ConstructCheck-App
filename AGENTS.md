# ConstructCheck — Contexto y Reglas para Agentes (Local & Cloud Remote Agents)

Este archivo se carga automáticamente en **Antigravity Remote Agents (Nube)** y sesiones locales para conservar todo el contexto, arquitectura y preferencias del proyecto **ConstructCheck: Sistema Móvil de Control de Asistencia**.

## 1. Resumen del Proyecto
- **App Móvil:** Flutter 3.50 / Dart 3.14 (`com.uvm.constructcheck`), versión actual `2.8.0+21` (`pubspec.yaml`).
- **Backend Firebase:** Proyecto `constructcheck-uvm` (Cloud Firestore con persistencia offline + Firebase Auth Email/Password y Anonymous + `firestore.rules` versionado en la raíz). No mostrar la sigla "UVM" en textos visibles de la interfaz ni la palabra "Capataz" (ahora es **Supervisor**).
  - Colecciones principales: `obras` (`obra_01` = `"Residencial El Marqués"`), `empleados` (con ficha RH extendida), `asistencias`, `solicitudes_cambio` (flujo de aprobación Supervisor → Admin), `activos`, `gastos_tickets`, `avances_obra`, `dev_tickets`, `dev_sprints`.
  - Usuarios demo: `admin@constructcheck.mx` (Admin), `supervisor@constructcheck.mx` (Supervisor, con fallback transparente a `capataz@constructcheck.mx`), `dev@constructcheck.mx` (Dev), PIN local de obra `123456` (hash SHA-256).
- **Dashboard Web (Admin & Dev):** React + Vite + TypeScript en `web_dashboard/`, desplegado en Firebase Hosting en `https://constructcheck-uvm.web.app` (Index Hub de módulos: Aprobaciones de Supervisor, Reportes con Recharts y exportación a Excel `.xlsx` en 5 hojas, Recursos Humanos, Activos y Maquinaria, Gastos y Tickets, Avances de Obra, portal Admin↔Dev `dev_tickets`, y módulos **exclusivos de Dev**: `Sprints y SDLC` en `dev_sprints` y **`Emulador Android`** en `AndroidEmulatorView.tsx` ejecutando el build real de Flutter Web en `/app-preview/` con `--pwa-strategy=none` y deploy automático vía `.github/workflows/deploy-web-preview.yml`).
- **Repositorio GitHub:** `https://github.com/Luisrs14/ConstructCheck-App.git` (rama principal `main`).

## 2. Arquitectura y Funcionalidades Actuales (`v2.8.0`)
- **Diseño Visual Moderno Unificado (Dual-Mode `Cosmic Light` + Hallmark `Dusk` + Transiciones Smooth):** Tanto la app móvil (`lib/theme/app_theme.dart`, `lib/widgets/smooth_segmented_control.dart`, `lib/router/app_router.dart`) como el Dashboard Web cuentan con selector de tema persistente entre **Cosmic Light** y **Dusk**, transiciones fluidas en cambios de perfil, pestañas y navegación.
- **Modo Producción por Defecto + Panel Lateral Minimalista (`lib/widgets/app_side_panel.dart`):** Por defecto la app inicia en **Modo Producción** (ocultando GPS simulado, hints de PIN y cuentas demo). En `AppSidePanel` el interruptor **"Opciones de prueba"** es una configuración global fija en la parte inferior y el cierre de sesión es un único botón minimalista sin sección redundante de navegación.
- **RBAC Estricto 1:1 + Cierre Automático de Sesión (`lib/services/auth_service.dart` + `lib/providers/app_provider.dart` + `lib/main.dart`):** Cada credencial abre únicamente su perfil (`Admin` no entra a `/supervisor` ni viceversa). Cambiar de perfil, volver al inicio o cerrar/reabrir la app cierra automáticamente la sesión privilegiada y regresa al menú de inicio de sesión (`/`).
- **Flujo de Aprobación Supervisor → Admin (`lib/models/solicitud_cambio_model.dart`, `lib/screens/supervisor_screen.dart`, `lib/screens/admin_aprobaciones_screen.dart`, `web_dashboard/src/components/AprobacionesView.tsx`):** El Supervisor no modifica directamente coordenadas, radio, horarios ni registros de trabajadores; sus cambios se envían a `solicitudes_cambio` y el estado vigente aprobado permanece intacto hasta que el Administrador los aprueba.
- **Panel de Asistencias Semáforo por Trabajador (`lib/widgets/attendance_status_board.dart`):** Compartido por Supervisor (solo lectura) y Admin (con edición/auditoría), agrupa por nombre del trabajador mostrando Check-In y Check-Out en verde (a tiempo), naranja (tarde/fuera de horario) o rojo (sin registro).
- **Accesibilidad con Teclado (`lib/widgets/keyboard_safe_action_bar.dart`):** Aparece sobre el teclado virtual cuando éste se despliega (evitando duplicidad cuando el teclado está cerrado).
- **Navegación (`lib/router/app_router.dart`):**
  - `/` (`HomeScreen`): Index limpio de **Inicio de Sesión por perfil** (**Trabajador**, **Supervisor**, **Admin**) con apertura del panel lateral únicamente desde el botón de hamburguesa.
  - `/kiosco` (`KioscoScreen`): **Carrusel horizontal de Check-In** (con alternador a lista y buscador rápido).
  - `/kiosco/escaner/:empleadoId` (`EscanerScreen`): Validación facial 3D + geocerca.
  - `/kiosco/comprobante` (`ComprobanteScreen`): Comprobante digital auditable con retorno automático de 4 s al quiosco.
  - `/login?rol=supervisor|admin` (`LoginScreen`): Ruta directa de login con validación estricta de rol.
  - `/supervisor` (`SupervisorScreen`): 3 secciones (**Personal**, **Obra**, **Asistencias** semáforo) con solicitudes enviadas a aprobación del Admin.
  - `/admin` (`AdminHubScreen`): Index Hub de módulos conectados: `/admin/aprobaciones` (`AdminAprobacionesScreen`), `/admin/asistencias` (`AdminScreen`), `/admin/rh` (`AdminRhScreen`), `/admin/activos` (`AdminActivosScreen`), `/admin/gastos` (`GastosTicketsScreen`), `/admin/avances` (`AdminAvancesScreen`).
- **Motor Biométrico Facial (`lib/services/face_detection_service.dart` + `lib/widgets/face_enrollment_sheet.dart`):**
  - **Enrolamiento de 5 fotos:** Frente (principal `t0`) + Arriba + Abajo + Izquierda + Derecha (`t1..t4`), guardadas en Firestore como mapa plano `faceTemplatesMap` (Firestore no permite arrays anidados).
  - **Reto activo 3D anti-suplantación:** 4 direcciones aleatorias no repetibles (`RandomDirectional3dTracker`) con flecha que se desvanece suavemente, pausa de **1.33 s** (`transitionDelayMs = 1330`) entre flechas, sin reinicios por cambio de `trackingId` (solo resetea tras >10 s sin rostro), más validación de paralaje proyectivo 3D y malla 468 puntos (`google_mlkit_face_mesh_detection`).
  - **Match 1:1 promediado:** Tras las 4 direcciones entra en `holdStillFrontal`, promedia 5 frames frontales limpios y compara priorizando `t0` + `t1..t4` con guardia cruzada contra otros perfiles registrados.
  - **Pantalla minimalista:** Solo nombre del trabajador + instrucción principal + aro de luz continuo + veredicto fijo con botón **Reintentar** + contingencia auditada tras **60 segundos** (con foto evidencia).

## 3. Reglas Técnicas y Preferencias del Usuario (OBLIGATORIAS)
1. **Idioma:** Responder siempre de forma concisa en **español**.
2. **Flutter 3.50 / Dart 3.14:**
   - Usar `import 'package:material_ui/material_ui.dart';` en archivos de UI (no `package:flutter/material.dart`, que está deprecado en esta versión).
   - `analysis_options.yaml` debe mantener excluido `web_dashboard/**`.
   - Ejecutar `flutter analyze` (0 errores) y `flutter test` (100% verde) antes de cerrar cambios.
3. **Decisiones de producto ya descartadas (NO volver a agregar):**
   - **NO** agregar autenticación por huella dactilar del celular (`local_auth`).
   - **NO** agregar botón de simular rostro / emulador en `EscanerScreen` ni en `FaceEnrollmentSheet`.
   - **SÍ** conservar siempre la contingencia auditada de 60 segundos.
4. **Seguridad y secretos:**
   - Nunca subir `android/key.properties`, `*.jks`, `.firebase/`, `web_dashboard/node_modules/` ni `web_dashboard/dist/`.
   - El APK release firmado con el keystore local (`android/app/constructcheck-release.jks`) solo puede firmarse en la PC local del usuario (en la nube se puede desarrollar, probar, hacer `flutter analyze`/`flutter test` y subir commits a GitHub).
5. **Flujo de entrega en cambios de app móvil:**
   - Subir versión en `pubspec.yaml` (`version: X.Y.Z+N`) y hacer `git commit` + `git push origin main` sin preguntar.
   - Si estás en la PC local de Windows: compilar `flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols`, copiar a `build\app\outputs\flutter-apk\ConstructCheck-vX.Y.Z.apk` y entregar siempre al final el comando PowerShell:
     ```powershell
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r "build\app\outputs\flutter-apk\ConstructCheck-vX.Y.Z.apk"
     ```
