# BACKLOG — ConstructCheck

Lista priorizada de tareas del proyecto ordenada por importancia y categorizada por **Usuario afectado** (`Trabajador`, `Supervisor`, `Administrador`, `Dev`, `General`) y **Pestaña afectada**. Trabajamos **un sprint a la vez** siguiendo el flujo `Por hacer` → `En curso` → `Terminado`.

---

## Por hacer

- [ ] **CC-11** `[MVP]` `[General > Infraestructura / Firebase]` *(Infraestructura)* Crear proyecto Firebase y repositorio comercial limpios (sin rastro de UVM ni cuentas demo) | Prueba: Verificar `applicationId` limpio, dominio propio y cero referencias legadas.
- [ ] **CC-12** `[MVP]` `[General > Seguridad y Reglas]` *(Firebase y Seguridad)* Activar Play Integrity, reCAPTCHA v3 (App Check) y desplegar `storage.rules` en el proyecto final | Prueba: Validar tráfico legítimo en modo Monitor y activar Enforce en Firestore/Storage.
- [ ] **CC-13** `[MVP]` `[General > Google Play / Despliegue]` *(Google Play)* Completar ficha de Google Play Console (Data Safety, Política de Privacidad, eliminación de cuenta y AAB firmado) | Prueba: Subir `.aab` a prueba interna y pasar verificación automática de Play Console.

<!-- MVP_LINE -->
> **LÍNEA DEL MVP:** Al terminar **CC-13**, ConstructCheck está listo para liberarse con la primera constructora piloto real. Todo lo de abajo entra después del lanzamiento piloto.

- [ ] **CC-14** `[POST-MVP]` `[Administrador > Aprobaciones]` *(Notificaciones)* Notificaciones push nativas FCM en segundo plano para aprobaciones y alertas de combustible | Prueba: Enviar solicitud desde Supervisor con app cerrada y recibir notificación push en Admin.
- [ ] **CC-15** `[POST-MVP]` `[Administrador > Licencia B2B]` *(Licencias B2B)* Onboarding autoguiado para alta de nuevas empresas cliente y aislamiento inicial de sucursales | Prueba: Registrar empresa B2B de prueba y comprobar que no ve datos de otras constructoras.
- [ ] **CC-16** `[POST-MVP]` `[Administrador > Licencia B2B]` *(Finanzas B2B)* Portal de facturación y emisión automática CFDI 4.0 para renovación de suscripciones | Prueba: Generar factura de prueba en entorno sandbox con desglose Base + IVA 16%.
- [ ] **CC-17** `[POST-MVP]` `[Administrador > Asistencias / Reportes]` *(Reportes)* Reporte mensual de rentabilidad por obra (nómina + gastos + mantenimiento de maquinaria) | Prueba: Filtrar una obra en Web y confirmar suma consolidada frente a Excel.

---

## En curso

- [ ] **CC-09** `[MVP]` `[Dev > Tablero Kanban]` *(Panel Dev · Web + App)* Rediseñar Panel Dev con tablero Kanban de 3 columnas, formulario Usuario/Pestaña, comentarios amplios (4000 caracteres), PRD y fases SDLC | Prueba: Abrir Panel Dev en Web y App, crear idea con comentarios largos + Usuario/Pestaña, agrupar por usuario y confirmar sincronización.
- [ ] **CC-10** `[MVP]` `[General > General]` *(QA Campo)* Validar flujo completo `v3.2.0` en dispositivo Android físico (consentimiento LFPDPPP, biometría 3D, aprobaciones y panel Dev móvil) | Prueba: Instalar APK release en celular Android y completar recorrido de los 4 perfiles.

---

## Terminado

- [x] **CC-01** `[MVP]` `[Trabajador > Escáner Facial 3D]` *(Biometría Facial)* Motor facial 3D (5 vistas + 4 direcciones aleatorias + malla 468 + contingencia auditada 60 s) | Prueba: Completar Check-In en dispositivo físico y comprobar rechazo de foto plana.
- [x] **CC-02** `[MVP]` `[Supervisor > Obra / Geocerca]` *(Geocerca GPS)* Mapa interactivo embebido con pin, radio en vivo y ubicación actual en pantalla completa (App + Web) | Prueba: Mover pin en mapa, guardar y comprobar cálculo de distancia en Kiosco.
- [x] **CC-03** `[MVP]` `[General > Seguridad y Reglas]` *(Seguridad / Auth)* RBAC estricto 1:1 (Trabajador, Supervisor, Admin, Dev) con cierre automático al cambiar perfil o salir | Prueba: Intentar entrar con credenciales de Admin en Supervisor y confirmar bloqueo.
- [x] **CC-04** `[MVP]` `[Administrador > Aprobaciones]` *(Aprobaciones)* Flujo Supervisor → Admin con comparativo `Actual → Propuesto` y tiempo extra en modales smooth (App + Web) | Prueba: Enviar cambio desde Supervisor y aprobar desde Admin verificando aplicación inmediata.
- [x] **CC-05** `[MVP]` `[Administrador > Asistencias / Reportes]` *(Asistencias)* Panel semáforo por trabajador (verde/naranja/rojo), tolerancias configurables y exportación Excel de 5 hojas | Prueba: Filtrar asistencias en Web/App y descargar archivo `.xlsx`.
- [x] **CC-06** `[MVP]` `[Administrador > Recursos Humanos]` *(Operación ERP)* Suite conectada de RH, Nóminas, Activos con consumo de combustible, Gastos/Tickets y Avances de Obra | Prueba: Registrar medición de combustible anómala y confirmar alerta en Admin.
- [x] **CC-07** `[MVP]` `[General > Seguridad y Reglas]` *(Seguridad OWASP)* Reglas multi-empresa (`companyId`), sanitización XSS, idempotencia UTC, 0 source maps y fuentes locales | Prueba: Ejecutar `flutter test` y `npm run build` confirmando 0 mapas públicos y 0 fuentes externas.
- [x] **CC-08** `[MVP]` `[Trabajador > Privacidad y Cuenta]` *(Cumplimiento Legal)* Aviso de Privacidad LFPDPPP, consentimiento biométrico obligatorio de primer uso, eliminación de cuenta y Licencia B2B | Prueba: Abrir escáner sin aceptar aviso, confirmar bloqueo, aceptar y probar vistas `/privacidad` y Licencia B2B.
- [x] **CC-17** `[MVP]` `[Trabajador > Comprobante]` *(Trabajador · Comprobante)* Confirmación minimalista de Registro IN/OUT mostrando solo "Registro Correcto" en grande, animación suave y la hora antes de regresar al carrusel | Prueba: Completar un Check-In o Check-Out en Kiosco y verificar que solo aparece la animación de éxito, "Registro Correcto" y la hora sin datos técnicos extra.
- [x] **CC-19** `[MVP]` `[Supervisor > Obra / Geocerca]` *(Supervisor · General)* Eliminar fila Presentes hoy y turno en Personal y Obra; mostrar solo Presentes hoy (sin turno) en Asistencias | Prueba: Recorrer Personal, Obra y Asistencias en Supervisor y confirmar visibilidad limpia.
- [x] **CC-20** `[MVP]` `[Supervisor > Personal]` *(Supervisor · Personal)* Reemplazar CTA principal de Alta de personal por botón compacto Modificaciones con menú unificado de solicitudes | Prueba: Abrir Personal, tocar Modificaciones y verificar Alta, Editar datos, Actualizar rostro y Ajuste de obra.
- [x] **CC-21** `[MVP]` `[Supervisor > Personal]` *(Supervisor · Personal)* Mostrar ficha RH consultiva de cada trabajador (Teléfono, WhatsApp, IMSS, Turno asignado y contacto de emergencia) | Prueba: Tocar cualquier trabajador en Personal y confirmar ficha RH con accesos rápidos de llamada/WhatsApp.
- [x] **CC-22** `[MVP]` `[Supervisor > Obra / Geocerca]` *(Supervisor · Obra)* Quitar CTAs directos de modificación de geocerca/turno en Obra y enfocarla en Subir avances y Solicitar presupuesto | Prueba: Abrir Obra como Supervisor, subir un avance y enviar una solicitud de presupuesto verificando visibilidad en Admin.
