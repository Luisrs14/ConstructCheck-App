import type {
  AgentProposal,
  DevSprint,
  SdlcStage,
  SdlcStageKey,
  StageOwner,
  StageStatus,
} from '../types';

export const SDLC_STAGE_META: {
  key: SdlcStageKey;
  shortLabel: string;
  label: string;
  defaultOwner: StageOwner;
  placeholder: string;
}[] = [
  {
    key: 'requisitos',
    shortLabel: '1. Requisitos',
    label: 'Levantamiento de Requisitos',
    defaultOwner: 'Luis',
    placeholder: 'Describe el objetivo de negocio, usuarios impactados y criterios de aceptación…',
  },
  {
    key: 'arquitectura',
    shortLabel: '2. Arquitectura',
    label: 'Análisis y Arquitectura',
    defaultOwner: 'Antigravity AI',
    placeholder: 'Modelos Firestore, servicios Flutter/React, contratos de datos y seguridad…',
  },
  {
    key: 'diseno',
    shortLabel: '3. Diseño UI/UX',
    label: 'Diseño UI/UX (Hallmark Ink)',
    defaultOwner: 'Antigravity AI',
    placeholder: 'Flujos de pantalla, Bento Grid, componentes, estados y accesibilidad…',
  },
  {
    key: 'desarrollo',
    shortLabel: '4. Desarrollo',
    label: 'Desarrollo e Implementación',
    defaultOwner: 'Antigravity AI',
    placeholder: 'Archivos modificados, lógica implementada, commits y control de versiones…',
  },
  {
    key: 'pruebas',
    shortLabel: '5. Pruebas QA',
    label: 'Pruebas y QA',
    defaultOwner: 'Antigravity AI',
    placeholder: 'dart analyze, flutter test, sloplint, pruebas en celular físico y casos borde…',
  },
  {
    key: 'despliegue',
    shortLabel: '6. Despliegue',
    label: 'Despliegue y Release',
    defaultOwner: 'Ambos',
    placeholder: 'Firebase Hosting, APK release ofuscado, instalación ADB y push a GitHub…',
  },
];

export const DEV_MODULES = [
  'App Móvil (Flutter)',
  'Biometría Facial 3D',
  'Dashboard Web',
  'Firebase y Seguridad',
  'Offline y Geocerca GPS',
  'Reportes y Nómina',
  'CI/CD y Pruebas',
];

export function buildStagesFromRequirements(
  requisitosNotas: string,
  overrides?: Partial<Record<SdlcStageKey, { estado?: StageStatus; notas?: string; responsable?: StageOwner }>>,
): SdlcStage[] {
  const now = new Date().toISOString();
  return SDLC_STAGE_META.map((meta) => {
    const ov = overrides?.[meta.key];
    const isReq = meta.key === 'requisitos';
    return {
      key: meta.key,
      label: meta.label,
      estado: ov?.estado ?? (isReq ? 'Completado' : 'Pendiente'),
      responsable: ov?.responsable ?? meta.defaultOwner,
      notas: ov?.notas ?? (isReq ? requisitosNotas : ''),
      actualizadoEn: now,
    };
  });
}

export function computeItemProgress(etapas: SdlcStage[]): number {
  if (etapas.length === 0) return 0;
  let score = 0;
  for (const st of etapas) {
    if (st.estado === 'Completado') score += 1;
    else if (st.estado === 'En Progreso') score += 0.5;
  }
  return Math.round((score / etapas.length) * 100);
}

export function computeSprintProgress(sprint: DevSprint): number {
  if (sprint.items.length === 0) return 0;
  const total = sprint.items.reduce((acc, item) => acc + computeItemProgress(item.etapas), 0);
  return Math.round(total / sprint.items.length);
}

export const INITIAL_SPRINTS: DevSprint[] = [
  {
    id: 'sprint_01_base',
    nombre: 'Sprint 1: Base Operativa y Rediseño v2.3.0',
    objetivo:
      'Consolidar control de asistencia offline-first, biometría facial 3D anti-suplantación, portal analítico web y diseño moderno Hallmark Ink.',
    versionMeta: 'v2.3.0',
    estado: 'Completado',
    fechaInicio: '2026-12-13',
    fechaFin: '2026-12-26',
    creadoEn: '2026-12-13T18:00:00.000Z',
    actualizadoEn: '2026-12-26T20:47:00.000Z',
    items: [
      {
        id: 'item_cc_101',
        codigo: 'CC-101',
        titulo: 'Motor Biométrico 3D (5 fotos + 4 direcciones aleatorias)',
        modulo: 'Biometría Facial 3D',
        prioridad: 'Crítica',
        puntos: 13,
        origen: 'Luis',
        versionObjetivo: 'v2.1.0',
        requisitosResumen:
          'Evitar suplantación con fotografías fijas o inclinadas y eliminar falsos rechazos del titular con 5 fotos y flechas aleatorias.',
        criteriosAceptacion:
          '5 fotos en enrolamiento, 4 flechas no repetibles con pausa de 1.33 s sin reinicios por trackingId, match frontal de 5 frames y contingencia auditada de 60 s.',
        creadoEn: '2026-12-14T12:00:00.000Z',
        actualizadoEn: '2026-12-16T05:21:00.000Z',
        etapas: buildStagesFromRequirements(
          'Enrolamiento de 5 fotos (frente principal + 4 direcciones), reto aleatorio de 4 flechas que se desvanecen y match 1:1 promediado.',
          {
            arquitectura: {
              estado: 'Completado',
              notas:
                'RandomDirectional3dTracker + malla 468 puntos + mapa plano faceTemplatesMap en Firestore (t0..t4) + guardia cruzada entre empleados.',
            },
            diseno: {
              estado: 'Completado',
              notas:
                'Escáner minimalista: nombre del trabajador, instrucción principal, flecha con AnimatedOpacity, aro de luz continuo y veredicto fijo con Reintentar.',
            },
            desarrollo: {
              estado: 'Completado',
              notas:
                'Implementado en face_detection_service.dart, face_enrollment_sheet.dart y escaner_screen.dart (commits 9f8e179, a6cc6dc, abe3c34).',
            },
            pruebas: {
              estado: 'Completado',
              notas:
                'Pruebas unitarias de paralaje 3D, rechazo de foto plana 2D, timeout estático y continuidad ante cambio de trackingId (5/5 verde).',
            },
            despliegue: {
              estado: 'Completado',
              notas: 'Validado en dispositivo Android físico y subido a main.',
            },
          },
        ),
      },
      {
        id: 'item_cc_102',
        codigo: 'CC-102',
        titulo: 'Rediseño Unificado Hallmark Ink + Bento Grid + Micro-interacciones',
        modulo: 'App Móvil (Flutter)',
        prioridad: 'Alta',
        puntos: 8,
        origen: 'Luis',
        versionObjetivo: 'v2.3.0',
        requisitosResumen:
          'Modernizar app móvil y dashboard web con estética limpia contemporánea (ReUI, Bento Grid asimétrico, micro-interacciones) validada con Hallmark.',
        criteriosAceptacion:
          'Portal principal de 3 perfiles en Bento Grid, sidebar ligero con alineación óptica 0px, 0 FAIL y 0 WARN en sloplint, 0 errores en Flutter.',
        creadoEn: '2026-12-26T10:30:00.000Z',
        actualizadoEn: '2026-12-26T20:47:00.000Z',
        etapas: buildStagesFromRequirements(
          'Empatar los 5 videos de referencia (ReUI, Bento Grid, micro-interacciones) con Hallmark Ink sin perder funciones existentes.',
          {
            arquitectura: {
              estado: 'Completado',
              notas:
                'Tokens OKLCH compartidos (tokens.css / base.css) + AppTheme Ink + componente TactileScale reutilizable en Flutter.',
            },
            diseno: {
              estado: 'Completado',
              notas:
                'Lienzo claro aireado (#F6F6F4 / #FCFCFB), hairline 1px, acento teal cromático (#0E7C73), Bento Grid asimétrico en Home y Dashboard.',
            },
            desarrollo: {
              estado: 'Completado',
              notas:
                'Actualizados 17 archivos en app Flutter y web_dashboard (commit a69685a).',
            },
            pruebas: {
              estado: 'Completado',
              notas: 'sloplint: 0 FAIL / 0 WARN · dart analyze: 0 problemas · flutter test: 5/5.',
            },
            despliegue: {
              estado: 'Completado',
              notas:
                'Portal web desplegado en Firebase Hosting y ConstructCheck-v2.3.0.apk instalado por ADB.',
            },
          },
        ),
      },
    ],
  },
  {
    id: 'sprint_02_robustez',
    nombre: 'Sprint 2: Robustecimiento Operativo y Auditoría Web',
    objetivo:
      'Cerrar brechas críticas de operación en obra: gestión web de excepciones 60s, cálculo real de horas trabajadas/extra y blindaje de seguridad Firebase.',
    versionMeta: 'v2.4.0',
    estado: 'Activo',
    fechaInicio: '2026-12-27',
    fechaFin: '2027-01-10',
    creadoEn: '2026-12-26T21:15:00.000Z',
    actualizadoEn: '2026-12-26T21:15:00.000Z',
    items: [
      {
        id: 'item_cc_201',
        codigo: 'CC-201',
        titulo: 'Aprobación y rechazo de excepciones 60s con foto desde Dashboard Web',
        modulo: 'Dashboard Web',
        prioridad: 'Alta',
        puntos: 5,
        origen: 'Propuesta AI',
        versionObjetivo: 'v2.4.0',
        requisitosResumen:
          'Permitir que el Admin revise la foto evidencia y apruebe o rechace registros de contingencia 60s directamente desde la web, sin depender solo del celular.',
        criteriosAceptacion:
          'Bandeja filtrable de excepciones pendientes, visor de fotoBase64 evidencia, campo obligatorio de motivo de auditoría y escritura atómica en Firestore.',
        creadoEn: '2026-12-26T21:15:00.000Z',
        actualizadoEn: '2026-12-26T21:15:00.000Z',
        etapas: buildStagesFromRequirements(
          'Revisar y dictaminar (Aprobar / Rechazar) checadas de contingencia 60s con foto evidencia desde el Dashboard Web.',
          {
            arquitectura: {
              estado: 'Pendiente',
              notas:
                'Leer campo fotoEvidenciaBase64 en asistencias y ejecutar updateDoc con estadoAuditoria, motivoAuditoria, editadoPor y fechaEdicion.',
            },
          },
        ),
      },
    ],
  },
];

export const AGENT_PROPOSALS: AgentProposal[] = [
  {
    id: 'prop_horas_extra',
    titulo: 'Cálculo automático de jornadas, horas extra y faltas (Pre-nómina)',
    modulo: 'Reportes y Nómina',
    prioridad: 'Crítica',
    puntos: 8,
    versionSugerida: 'v2.4.0',
    problema:
      'Actualmente se registran Entradas y Salidas individuales, pero el Admin aún debe calcular manualmente horas trabajadas, horas extra y trabajadores ausentes para pagar nómina.',
    solucionPropuesta:
      'Emparejar automáticamente cada Entrada con su Salida por día y trabajador, detectar turnos abiertos sin salida, calcular horas regulares vs. extra y exportar una hoja de Pre-Nómina lista en Excel.',
    impactoArquitectura:
      'Motor determinístico en web_dashboard/src/utils/analytics.ts + nueva hoja "Pre-Nomina" en excelExport.ts + tarjeta Bento de ausentismo del día.',
    criteriosAceptacion:
      '1) Emparejamiento exacto Entrada-Salida por fecha. 2) Alerta de jornadas sin salida cerrada. 3) Hoja Excel de pre-nómina por empleado y obra.',
  },
  {
    id: 'prop_excepciones_web',
    titulo: 'Bandeja Web de Auditoría para Contingencias 60s (con foto evidencia)',
    modulo: 'Dashboard Web',
    prioridad: 'Alta',
    puntos: 5,
    versionSugerida: 'v2.4.0',
    problema:
      'Cuando un trabajador usa la contingencia auditada tras 60s, el registro queda pendiente pero hoy solo se puede resolver desde la app móvil.',
    solucionPropuesta:
      'Agregar una cola de auditoría en el Dashboard Web que muestre la fotografía evidencia capturada, distancia GPS, motivo y botones para Aprobar o Rechazar con nota obligatoria.',
    impactoArquitectura:
      'Exponer fotoEvidenciaBase64 en App.tsx (Asistencia) y componente modal seguro en AnalyticsDashboard.tsx escribiendo directo en Firestore.',
    criteriosAceptacion:
      '1) Badge contador de excepciones pendientes. 2) Visor de foto evidencia. 3) Registro auditable de quién aprobó/rechazó y cuándo.',
  },
  {
    id: 'prop_bitacora_obra',
    titulo: 'Bitácora de Incidentes y Seguridad en Obra (con foto y GPS)',
    modulo: 'App Móvil (Flutter)',
    prioridad: 'Alta',
    puntos: 8,
    versionSugerida: 'v2.5.0',
    problema:
      'El Supervisor controla asistencia, pero incidentes de obra (falta de EPP, clima, retraso de material, accidentes leves) siguen reportándose de forma informal por WhatsApp.',
    solucionPropuesta:
      'Nueva pestaña "Bitácora" en SupervisorScreen para reportar incidencias con categoría, severidad, foto comprimida y coordenadas GPS automáticas, visible en vivo en el Dashboard Web.',
    impactoArquitectura:
      'Nueva colección Firestore "incidentes_obra" con soporte offline nativo, modelo IncidenteModel en Flutter y vista filtrable en Web Dashboard.',
    criteriosAceptacion:
      '1) Captura offline-first desde SupervisorScreen. 2) Foto evidencia comprimida <120 KB. 3) Seguimiento y exportación a Excel desde Web.',
  },
  {
    id: 'prop_rbac_hardening',
    titulo: 'Blindaje RBAC con Firebase Custom Claims y archivo firestore.rules versionado',
    modulo: 'Firebase y Seguridad',
    prioridad: 'Crítica',
    puntos: 5,
    versionSugerida: 'v2.8.0',
    problema:
      'Hoy el rol se infiere por prefijo de correo (admin@ / dev@) en el cliente y las reglas de Firestore no están versionadas dentro del repositorio Git.',
    solucionPropuesta:
      'Versionar firestore.rules auditadas con el subagente especializado en el repositorio y habilitar validación estricta por rol/UID en servidor para obras, empleados, asistencias, solicitudes_cambio, dev_tickets y dev_sprints.',
    impactoArquitectura:
      'Archivo firestore.rules + configuración en firebase.json + script administrativo de Custom Claims (sin exponer credenciales en Git).',
    criteriosAceptacion:
      '1) Ningún usuario anónimo o supervisor puede modificar/borrar asistencias históricas ni leer dev_sprints. 2) Reglas desplegables con firebase deploy --only firestore:rules.',
  },
  {
    id: 'prop_notificaciones_fcm',
    titulo: 'Alertas Push (FCM) en tiempo real para excepciones 60s y retardos críticos',
    modulo: 'Firebase y Seguridad',
    prioridad: 'Media',
    puntos: 8,
    versionSugerida: 'v2.5.0',
    problema:
      'El Administrador solo se entera de una contingencia facial o un retardo masivo cuando abre manualmente la app o el portal web.',
    solucionPropuesta:
      'Integrar Firebase Cloud Messaging + Cloud Function trigger en asistencias/{id} para notificar al Admin cuando requiereAuditoria == true o cuando una cuadrilla supera umbral de retardos.',
    impactoArquitectura:
      'Cloud Functions v2 (onDocumentCreated en asistencias) + registro de token FCM por rol Admin en Firestore.',
    criteriosAceptacion:
      '1) Notificación push en <5 segundos al registrarse una contingencia 60s. 2) Enlace directo al registro en la app.',
  },
  {
    id: 'prop_cicd_github',
    titulo: 'Pipeline CI/CD en GitHub Actions (Flutter Test + Sloplint + Web Build)',
    modulo: 'CI/CD y Pruebas',
    prioridad: 'Media',
    puntos: 3,
    versionSugerida: 'v2.4.0',
    problema:
      'Si editas código desde la nube (Android Remote Agents) o en varias ramas, un cambio roto podría llegar a main sin pasar todas las validaciones automáticas.',
    solucionPropuesta:
      'Configurar .github/workflows/ci.yml que ejecute automáticamente dart analyze, flutter test, Hallmark sloplint y Vite build en cada push y pull request.',
    impactoArquitectura:
      'Workflow GitHub Actions con caché de Flutter y Node 24; cero secretos expuestos y reporte claro en cada commit.',
    criteriosAceptacion:
      '1) Check verde automático en GitHub por cada push. 2) Bloqueo temprano si sloplint detecta FAIL o falla algún test.',
  },
];

export const DEV_SPRINTS_FIRESTORE_RULE = `match /dev_sprints/{sprintId} {
  allow read, write: if request.auth != null
    && request.auth.token.email != null
    && request.auth.token.email.matches('^dev@.*');
}`;
