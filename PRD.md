# PRD — ConstructCheck (Requisitos del Producto)

**Versión del documento:** 1.0  
**Producto:** ConstructCheck — Control biométrico de asistencia, nómina y operación en obra (App Móvil Android + Portal Web B2B).

---

## 1. Para quién es
- **Trabajador en obra:** Registra su entrada, salida y tiempo extra en segundos mediante reconocimiento facial 3D y geocerca GPS (desde un celular compartido en obra o su celular personal vinculado 1:1).
- **Supervisor de obra:** Da seguimiento diario en campo al personal, solicita altas/ediciones de trabajadores o ajustes de geocerca y revisa eventualidades antes de escalar al Administrador.
- **Administrador de constructora:** Aprueba o rechaza solicitudes del Supervisor, audita asistencias en formato semáforo, gestiona Recursos Humanos, Nóminas, Activos/Maquinaria, Gastos/Tickets, Avances de Obra y Licencia B2B desde App o Web.
- **Equipo de Desarrollo (Dev — solo en Web y Modo Prueba):** Gestiona el PRD, el Backlog priorizado en tablero Kanban, los Sprints uno a la vez, las fases SDLC y el Canal de Soporte Admin ↔ Dev.

## 2. Qué puede hacer cada tipo de usuario
- **Trabajador:** Entrar al carrusel de obra en 1 toque, completar verificación facial 3D (4 direcciones aleatorias) dentro de la geocerca, recibir comprobante digital y, si está autorizado, subir comprobantes de gasto.
- **Supervisor:** Ver asistencias del día en semáforo (verde a tiempo, naranja tarde, rojo faltante), proponer cambios de geocerca/horario/personal (enviados a aprobación del Admin) y comentar eventualidades o salidas tardías.
- **Administrador:** Aprobar/rechazar solicitudes viendo el comparativo `Actual → Propuesto`, administrar obras en mapa interactivo, gestionar RH/turnos/cuadrillas, controlar combustible y bitácora de maquinaria, calcular nómina/horas extra, exportar Excel de 5 hojas y revisar su Licencia B2B.
- **Dev:** Consultar el PRD vivo, mover tarjetas en el tablero Kanban (`Por hacer` → `En curso` → `Terminado`), planificar un sprint a la vez con pasos de prueba, dar seguimiento a las fases SDLC y atender tickets técnicos.

## 3. Reglas de los casos incómodos
1. **Sin internet en obra:** La app guarda registros localmente con cola offline y sincroniza al recuperar señal usando llaves de idempotencia (ventana de 2 minutos) para evitar duplicados.
2. **Doble toque o spam de botones:** Los botones críticos bloquean reenvíos durante el guardado y existe enfriamiento de 45 segundos por trabajador/tipo de registro.
3. **Manipulación del reloj del celular:** Todas las asistencias se sellan con marca de tiempo UTC del servidor (`serverTimestamp`) y registran el desfase horario del dispositivo.
4. **Suplantación con foto o falla de cámara:** El reto 3D anti-suplantación rechaza fotos planas; si hay fallo prolongado de iluminación/rostro, se habilita una contingencia auditada tras 60 segundos con fotografía evidencia obligatoria.
5. **Supervisor modificando datos sensibles:** Ningún cambio del Supervisor altera la geocerca, horarios o plantilla hasta que el Administrador lo aprueba explícitamente.
6. **Privacidad y cuentas (LFPDPPP / Google Play):** Nadie puede activar la cámara sin aceptar previamente el Aviso de Privacidad Integral y el consentimiento biométrico; cualquier usuario puede eliminar o anonimizar su cuenta y datos desde la app o la web.
7. **Límite de licencia B2B:** La empresa solo puede operar con licencia activa y hasta el tope de empleados contratado (`maxEmployees`), sin pasarelas ni enlaces externos de compra dentro del binario Android.

## 4. Por ahora no (Fuera del MVP)
- Autenticación por huella dactilar del dispositivo (`local_auth`).
- Botones de simulación de rostro o desvío biométrico en producción.
- Pasarelas de cobro o enlaces de suscripción dentro de la app móvil Android.
- Chat libre tipo mensajería instantánea entre trabajadores.
- Timbrado fiscal automático CFDI 4.0 conectado directamente a un PAC del SAT.
- Soporte multi-idioma fuera de español México.

## 5. Cómo sé que está lista (Criterios verificables del MVP)
- [x] Un trabajador completa Check-In y Check-Out facial 3D dentro de la geocerca y aparece en verde en Supervisor y Admin.
- [x] El Supervisor solicita un cambio de geocerca o alta de personal y el cambio NO se aplica hasta que el Admin lo aprueba viendo el detalle `Actual → Propuesto`.
- [x] En Web Admin se exporta el reporte de asistencias y nómina a Excel (5 hojas) sin mostrar porcentajes biométricos técnicos.
- [x] El bloqueo de primer uso exige aceptar Privacidad y Consentimiento Biométrico (casillas desmarcadas por defecto) y guarda evidencia en `legal_consents`.
- [x] El flujo "Eliminar mi cuenta y datos" funciona tanto en App como en Web.
- [x] El Panel Dev muestra el tablero Kanban de 3 columnas, el contador "Faltan X para el MVP", el PRD y los pasos SDLC en Web y en App (Modo Prueba).
- [ ] El proyecto comercial definitivo (Firebase + repositorio limpio sin rastro de UVM) tiene App Check activo y pasa la revisión de Google Play Console.
