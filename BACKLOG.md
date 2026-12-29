# BACKLOG — ConstructCheck

Lista priorizada de tareas del proyecto ordenada por importancia. Lo más crítico va arriba y trabajamos **un sprint a la vez** siguiendo el flujo `Por hacer` → `En curso` → `Terminado`.

---

## Por hacer

- [ ] **CC-11** `[MVP]` *(Infraestructura)* Crear proyecto Firebase y repositorio comercial limpios (sin rastro de UVM ni cuentas demo) | Prueba: Verificar `applicationId` limpio, dominio propio y cero referencias legadas.
- [ ] **CC-12** `[MVP]` *(Firebase y Seguridad)* Activar Play Integrity, reCAPTCHA v3 (App Check) y desplegar `storage.rules` en el proyecto final | Prueba: Validar tráfico legítimo en modo Monitor y activar Enforce en Firestore/Storage.
- [ ] **CC-13** `[MVP]` *(Google Play)* Completar ficha de Google Play Console (Data Safety, Política de Privacidad, eliminación de cuenta y AAB firmado) | Prueba: Subir `.aab` a prueba interna y pasar verificación automática de Play Console.

<!-- MVP_LINE -->
> **LÍNEA DEL MVP:** Al terminar **CC-13**, ConstructCheck está listo para liberarse con la primera constructora piloto real. Todo lo de abajo entra después del lanzamiento piloto.

- [ ] **CC-14** `[POST-MVP]` *(Notificaciones)* Notificaciones push nativas FCM en segundo plano para aprobaciones y alertas de combustible | Prueba: Enviar solicitud desde Supervisor con app cerrada y recibir notificación push en Admin.
- [ ] **CC-15** `[POST-MVP]` *(Licencias B2B)* Onboarding autoguiado para alta de nuevas empresas cliente y aislamiento inicial de sucursales | Prueba: Registrar empresa B2B de prueba y comprobar que no ve datos de otras constructoras.
- [ ] **CC-16** `[POST-MVP]` *(Finanzas B2B)* Portal de facturación y emisión automática CFDI 4.0 para renovación de suscripciones | Prueba: Generar factura de prueba en entorno sandbox con desglose Base + IVA 16%.
- [ ] **CC-17** `[POST-MVP]` *(Reportes)* Reporte mensual de rentabilidad por obra (nómina + gastos + mantenimiento de maquinaria) | Prueba: Filtrar una obra en Web y confirmar suma consolidada frente a Excel.

---

## En curso

- [ ] **CC-09** `[MVP]` *(Panel Dev · Web + App)* Rediseñar Panel Dev con tablero Kanban de 3 columnas, contador MVP, PRD interactivo, fases SDLC y acceso Dev en Modo Prueba de la App | Prueba: Activar Opciones de Prueba en la App, iniciar sesión como Dev, mover una tarjeta en Kanban y verificar sincronización con Web.
- [ ] **CC-10** `[MVP]` *(QA Campo)* Validar flujo completo `v3.1.0` en dispositivo Android físico (consentimiento LFPDPPP, biometría 3D, aprobaciones y panel Dev móvil) | Prueba: Instalar APK release en celular Android y completar recorrido de los 4 perfiles.

---

## Terminado

- [x] **CC-01** `[MVP]` *(Biometría Facial)* Motor facial 3D (5 vistas + 4 direcciones aleatorias + malla 468 + contingencia auditada 60 s) | Prueba: Completar Check-In en dispositivo físico y comprobar rechazo de foto plana.
- [x] **CC-02** `[MVP]` *(Geocerca GPS)* Mapa interactivo embebido con pin, radio en vivo y ubicación actual en pantalla completa (App + Web) | Prueba: Mover pin en mapa, guardar y comprobar cálculo de distancia en Kiosco.
- [x] **CC-03** `[MVP]` *(Seguridad / Auth)* RBAC estricto 1:1 (Trabajador, Supervisor, Admin) con cierre automático al cambiar perfil o salir | Prueba: Intentar entrar con credenciales de Admin en Supervisor y confirmar bloqueo.
- [x] **CC-04** `[MVP]` *(Aprobaciones)* Flujo Supervisor → Admin con comparativo `Actual → Propuesto` y tiempo extra en modales smooth (App + Web) | Prueba: Enviar cambio desde Supervisor y aprobar desde Admin verificando aplicación inmediata.
- [x] **CC-05** `[MVP]` *(Asistencias)* Panel semáforo por trabajador (verde/naranja/rojo), tolerancias configurables y exportación Excel de 5 hojas | Prueba: Filtrar asistencias en Web/App y descargar archivo `.xlsx`.
- [x] **CC-06** `[MVP]` *(Operación ERP)* Suite conectada de RH, Nóminas, Activos con consumo de combustible, Gastos/Tickets y Avances de Obra | Prueba: Registrar medición de combustible anómala y confirmar alerta en Admin.
- [x] **CC-07** `[MVP]` *(Seguridad OWASP)* Reglas multi-empresa (`companyId`), sanitización XSS, idempotencia UTC, 0 source maps y fuentes locales | Prueba: Ejecutar `flutter test` y `npm run build` confirmando 0 mapas públicos y 0 fuentes externas.
- [x] **CC-08** `[MVP]` *(Cumplimiento Legal)* Aviso de Privacidad LFPDPPP, consentimiento biométrico obligatorio de primer uso, eliminación de cuenta y Licencia B2B | Prueba: Abrir escáner sin aceptar aviso, confirmar bloqueo, aceptar y probar vistas `/privacidad` y Licencia B2B.
