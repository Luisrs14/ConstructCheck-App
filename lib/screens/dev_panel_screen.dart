import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/smooth_segmented_control.dart';

/// Mobile Dev Panel (`/dev`, accessible ONLY when Test Mode is enabled).
/// Mirrors the redesigned Web Dev Studio (Kanban 3 columns + User/Tab grouping +
/// 4000-char comments + MVP line + PRD + SDLC steps + Dev Tickets) WITHOUT
/// the Android Emulator.
class DevPanelScreen extends StatefulWidget {
  const DevPanelScreen({super.key});

  @override
  State<DevPanelScreen> createState() => _DevPanelScreenState();
}

const int _kMaxCommentChars = 4000;

const List<String> _kTargetUsers = [
  'Trabajador',
  'Supervisor',
  'Administrador',
  'Dev',
  'General',
];

const Map<String, List<String>> _kTabsByUser = {
  'Trabajador': [
    'General',
    'Inicio / Login',
    'Kiosco Check-In',
    'Escáner Facial 3D',
    'Comprobante',
    'Gastos',
    'Privacidad y Cuenta',
  ],
  'Supervisor': [
    'General',
    'Personal',
    'Obra / Geocerca',
    'Asistencias Semáforo',
    'Tiempo Extra / Eventualidades',
  ],
  'Administrador': [
    'General',
    'Inicio / Hub',
    'Aprobaciones',
    'Obra / Geocerca',
    'Asistencias / Reportes',
    'Nóminas',
    'Recursos Humanos',
    'Activos y Maquinaria',
    'Gastos y Tickets',
    'Avances de Obra',
    'Licencia B2B',
  ],
  'Dev': [
    'General',
    'Tablero Kanban',
    'PRD',
    'Sprints y SDLC',
    'Canal Dev (Tickets)',
    'Emulador Android',
  ],
  'General': [
    'General',
    'Seguridad y Reglas',
    'Infraestructura / Firebase',
    'Google Play / Despliegue',
    'Tema y Navegación',
  ],
};

({String targetUser, String targetTab}) _inferUserAndTab(
  String title,
  String module,
  String notes,
) {
  final text = '$title $module $notes'.toLowerCase();
  if (text.contains('trabajador') ||
      text.contains('kiosco') ||
      text.contains('escáner') ||
      text.contains('escaner') ||
      text.contains('facial') ||
      text.contains('biometr') ||
      text.contains('comprobante') ||
      text.contains('lfpdppp') ||
      text.contains('privacidad')) {
    if (text.contains('facial') ||
        text.contains('biometr') ||
        text.contains('escáner') ||
        text.contains('escaner')) {
      return (targetUser: 'Trabajador', targetTab: 'Escáner Facial 3D');
    }
    if (text.contains('kiosco') ||
        text.contains('check-in') ||
        text.contains('check in')) {
      return (targetUser: 'Trabajador', targetTab: 'Kiosco Check-In');
    }
    if (text.contains('comprobante')) {
      return (targetUser: 'Trabajador', targetTab: 'Comprobante');
    }
    if (text.contains('privacidad') ||
        text.contains('lfpdppp') ||
        text.contains('cuenta')) {
      return (targetUser: 'Trabajador', targetTab: 'Privacidad y Cuenta');
    }
    return (targetUser: 'Trabajador', targetTab: 'General');
  }

  if (text.contains('supervisor') &&
      !text.contains('aprobaci') &&
      !text.contains('admin')) {
    if (text.contains('geocerca') ||
        text.contains('mapa') ||
        text.contains('obra')) {
      return (targetUser: 'Supervisor', targetTab: 'Obra / Geocerca');
    }
    if (text.contains('personal') || text.contains('alta')) {
      return (targetUser: 'Supervisor', targetTab: 'Personal');
    }
    return (targetUser: 'Supervisor', targetTab: 'General');
  }

  if (text.contains('geocerca') || text.contains('mapa interactivo')) {
    return (targetUser: 'Supervisor', targetTab: 'Obra / Geocerca');
  }

  if (text.contains('dev') ||
      text.contains('kanban') ||
      text.contains('sprint') ||
      text.contains('prd') ||
      text.contains('sdlc') ||
      text.contains('emulador')) {
    if (text.contains('kanban') || text.contains('backlog')) {
      return (targetUser: 'Dev', targetTab: 'Tablero Kanban');
    }
    if (text.contains('prd')) {
      return (targetUser: 'Dev', targetTab: 'PRD');
    }
    return (targetUser: 'Dev', targetTab: 'Sprints y SDLC');
  }

  if (text.contains('admin') ||
      text.contains('aprobaci') ||
      text.contains('nómina') ||
      text.contains('nomina') ||
      text.contains('recursos humanos') ||
      text.contains(' rh') ||
      text.contains('activo') ||
      text.contains('maquinaria') ||
      text.contains('combustible') ||
      text.contains('gasto') ||
      text.contains('avance') ||
      text.contains('licencia') ||
      text.contains('cfdi') ||
      text.contains('excel') ||
      text.contains('reporte') ||
      text.contains('asistencia') ||
      text.contains('notificaci')) {
    if (text.contains('aprobaci') || text.contains('notificaci')) {
      return (targetUser: 'Administrador', targetTab: 'Aprobaciones');
    }
    if (text.contains('nómina') || text.contains('nomina')) {
      return (targetUser: 'Administrador', targetTab: 'Nóminas');
    }
    if (text.contains('licencia') || text.contains('b2b') || text.contains('cfdi')) {
      return (targetUser: 'Administrador', targetTab: 'Licencia B2B');
    }
    if (text.contains('activo') ||
        text.contains('maquinaria') ||
        text.contains('combustible')) {
      return (targetUser: 'Administrador', targetTab: 'Activos y Maquinaria');
    }
    if (text.contains('gasto') || text.contains('ticket')) {
      return (targetUser: 'Administrador', targetTab: 'Gastos y Tickets');
    }
    if (text.contains('avance')) {
      return (targetUser: 'Administrador', targetTab: 'Avances de Obra');
    }
    if (text.contains('excel') ||
        text.contains('reporte') ||
        text.contains('asistencia') ||
        text.contains('semáforo')) {
      return (targetUser: 'Administrador', targetTab: 'Asistencias / Reportes');
    }
    return (targetUser: 'Administrador', targetTab: 'Recursos Humanos');
  }

  if (text.contains('play') || text.contains('aab') || text.contains('apk')) {
    return (targetUser: 'General', targetTab: 'Google Play / Despliegue');
  }
  if (text.contains('firebase') || text.contains('uvm') || text.contains('infra')) {
    return (targetUser: 'General', targetTab: 'Infraestructura / Firebase');
  }
  if (text.contains('regla') ||
      text.contains('seguridad') ||
      text.contains('rbac') ||
      text.contains('owasp') ||
      text.contains('app check')) {
    return (targetUser: 'General', targetTab: 'Seguridad y Reglas');
  }

  return (targetUser: 'General', targetTab: 'General');
}

class _DevBacklogTask {
  final String id;
  final String code;
  final String title;
  final String column; // 'todo' | 'in_progress' | 'done'
  final bool isMvp;
  final String module;
  final String targetUser;
  final String targetTab;
  final String comments;
  final int priorityOrder;

  const _DevBacklogTask({
    required this.id,
    required this.code,
    required this.title,
    required this.column,
    required this.isMvp,
    required this.module,
    required this.targetUser,
    required this.targetTab,
    required this.comments,
    required this.priorityOrder,
  });

  _DevBacklogTask copyWith({
    String? column,
    bool? isMvp,
    String? targetUser,
    String? targetTab,
    String? comments,
    int? priorityOrder,
  }) {
    final nextUser = targetUser ?? this.targetUser;
    final nextTab = targetTab ?? this.targetTab;
    return _DevBacklogTask(
      id: id,
      code: code,
      title: title,
      column: column ?? this.column,
      isMvp: isMvp ?? this.isMvp,
      module: nextTab == 'General' ? nextUser : '$nextUser · $nextTab',
      targetUser: nextUser,
      targetTab: nextTab,
      comments: comments ?? this.comments,
      priorityOrder: priorityOrder ?? this.priorityOrder,
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'title': title,
        'column': column,
        'isMvp': isMvp,
        'module': targetTab == 'General' ? targetUser : '$targetUser · $targetTab',
        'targetUser': targetUser,
        'targetTab': targetTab,
        'comments': comments,
        'testSteps': comments,
        'priorityOrder': priorityOrder,
        'companyId': SecuritySanitizer.defaultCompanyId,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };

  factory _DevBacklogTask.fromDoc(String id, Map<String, dynamic> map) {
    final rawCol = (map['column'] ?? 'todo').toString();
    final col = (rawCol == 'in_progress' || rawCol == 'done') ? rawCol : 'todo';
    final title = (map['title'] ?? '').toString();
    final module = (map['module'] ?? 'General').toString();
    final notes = (map['comments'] ?? map['testSteps'] ?? map['description'] ?? '').toString();
    final inferred = _inferUserAndTab(title, module, notes);
    final rawUser = (map['targetUser'] ?? '').toString();
    final targetUser = _kTargetUsers.contains(rawUser) ? rawUser : inferred.targetUser;
    final rawTab = (map['targetTab'] ?? '').toString().trim();
    final targetTab = rawTab.isNotEmpty ? rawTab : inferred.targetTab;
    return _DevBacklogTask(
      id: id,
      code: (map['code'] ?? id.toUpperCase()).toString(),
      title: title,
      column: col,
      isMvp: map['isMvp'] as bool? ?? true,
      module: module,
      targetUser: targetUser,
      targetTab: targetTab,
      comments: notes,
      priorityOrder: (map['priorityOrder'] as num?)?.toInt() ?? 99,
    );
  }
}

class _DevTicketMini {
  final String id;
  final String titulo;
  final String modulo;
  final String prioridad;
  final String estado;
  final String descripcion;

  const _DevTicketMini({
    required this.id,
    required this.titulo,
    required this.modulo,
    required this.prioridad,
    required this.estado,
    required this.descripcion,
  });
}

class _DevPanelScreenState extends State<DevPanelScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const String _resumePrompt =
      'Lee PRD.md y BACKLOG.md. Dime en qué quedamos, cuántas tareas faltan para el MVP y propón el siguiente sprint. No programes hasta que yo lo apruebe.';

  static const List<_DevBacklogTask> _seedTasks = [
    _DevBacklogTask(
      id: 'cc_01',
      code: 'CC-01',
      title: 'Motor facial 3D (5 vistas + 4 direcciones + contingencia 60 s)',
      column: 'done',
      isMvp: true,
      module: 'Biometría Facial',
      targetUser: 'Trabajador',
      targetTab: 'Escáner Facial 3D',
      comments: 'Completar Check-In en dispositivo físico y comprobar rechazo de foto plana.',
      priorityOrder: 1,
    ),
    _DevBacklogTask(
      id: 'cc_02',
      code: 'CC-02',
      title: 'Mapa interactivo embebido para geocerca (App + Web)',
      column: 'done',
      isMvp: true,
      module: 'Geocerca GPS',
      targetUser: 'Supervisor',
      targetTab: 'Obra / Geocerca',
      comments: 'Mover pin en mapa, guardar y comprobar distancia en Kiosco.',
      priorityOrder: 2,
    ),
    _DevBacklogTask(
      id: 'cc_03',
      code: 'CC-03',
      title: 'RBAC estricto 1:1 + cierre automático de sesión',
      column: 'done',
      isMvp: true,
      module: 'Seguridad / Auth',
      targetUser: 'General',
      targetTab: 'Seguridad y Reglas',
      comments: 'Intentar entrar con Admin en Supervisor y confirmar bloqueo.',
      priorityOrder: 3,
    ),
    _DevBacklogTask(
      id: 'cc_04',
      code: 'CC-04',
      title: 'Flujo Supervisor → Admin con comparativo Actual → Propuesto',
      column: 'done',
      isMvp: true,
      module: 'Aprobaciones',
      targetUser: 'Administrador',
      targetTab: 'Aprobaciones',
      comments: 'Enviar solicitud desde Supervisor y aprobar desde Admin.',
      priorityOrder: 4,
    ),
    _DevBacklogTask(
      id: 'cc_05',
      code: 'CC-05',
      title: 'Asistencias semáforo + Nóminas + Excel 5 hojas',
      column: 'done',
      isMvp: true,
      module: 'Asistencias',
      targetUser: 'Administrador',
      targetTab: 'Asistencias / Reportes',
      comments: 'Filtrar asistencias y descargar Excel sin métricas biométricas.',
      priorityOrder: 5,
    ),
    _DevBacklogTask(
      id: 'cc_06',
      code: 'CC-06',
      title: 'Suite ERP: RH, Activos/combustible, Gastos y Avances',
      column: 'done',
      isMvp: true,
      module: 'Operación ERP',
      targetUser: 'Administrador',
      targetTab: 'Recursos Humanos',
      comments: 'Registrar consumo anómalo de combustible y validar alerta.',
      priorityOrder: 6,
    ),
    _DevBacklogTask(
      id: 'cc_07',
      code: 'CC-07',
      title: 'Seguridad OWASP multi-empresa, XSS, UTC y fuentes locales',
      column: 'done',
      isMvp: true,
      module: 'Seguridad OWASP',
      targetUser: 'General',
      targetTab: 'Seguridad y Reglas',
      comments: 'Correr flutter test y build web verificando 0 mapas públicos.',
      priorityOrder: 7,
    ),
    _DevBacklogTask(
      id: 'cc_08',
      code: 'CC-08',
      title: 'LFPDPPP, consentimiento biométrico, eliminar cuenta y Licencia B2B',
      column: 'done',
      isMvp: true,
      module: 'Cumplimiento Legal',
      targetUser: 'Trabajador',
      targetTab: 'Privacidad y Cuenta',
      comments: 'Abrir escáner sin aceptar aviso y confirmar bloqueo obligatorio.',
      priorityOrder: 8,
    ),
    _DevBacklogTask(
      id: 'cc_09',
      code: 'CC-09',
      title: 'Panel Dev Kanban + comentarios 4000 caracteres + formulario Usuario/Pestaña',
      column: 'in_progress',
      isMvp: true,
      module: 'Panel Dev · Web + App',
      targetUser: 'Dev',
      targetTab: 'Tablero Kanban',
      comments: 'Crear nueva idea con comentarios largos + elegir Usuario y Pestaña; agrupar en Kanban.',
      priorityOrder: 9,
    ),
    _DevBacklogTask(
      id: 'cc_10',
      code: 'CC-10',
      title: 'QA en Android físico (4 perfiles + consentimiento + Kanban)',
      column: 'in_progress',
      isMvp: true,
      module: 'QA Campo',
      targetUser: 'General',
      targetTab: 'General',
      comments: 'Instalar APK v3.2.0 en Android y probar todos los perfiles.',
      priorityOrder: 10,
    ),
    _DevBacklogTask(
      id: 'cc_11',
      code: 'CC-11',
      title: 'Proyecto Firebase y repositorio comercial limpios (sin UVM)',
      column: 'todo',
      isMvp: true,
      module: 'Infraestructura',
      targetUser: 'General',
      targetTab: 'Infraestructura / Firebase',
      comments: 'Crear proyecto limpio y verificar applicationId y dominio propios.',
      priorityOrder: 11,
    ),
    _DevBacklogTask(
      id: 'cc_12',
      code: 'CC-12',
      title: 'Activar Play Integrity, reCAPTCHA v3 (App Check) y storage.rules',
      column: 'todo',
      isMvp: true,
      module: 'Firebase y Seguridad',
      targetUser: 'General',
      targetTab: 'Seguridad y Reglas',
      comments: 'Validar tráfico en Monitor y activar Enforce en Firestore/Storage.',
      priorityOrder: 12,
    ),
    _DevBacklogTask(
      id: 'cc_13',
      code: 'CC-13',
      title: 'Completar Google Play Console (Data Safety, Privacidad y AAB)',
      column: 'todo',
      isMvp: true,
      module: 'Google Play',
      targetUser: 'General',
      targetTab: 'Google Play / Despliegue',
      comments: 'Subir AAB firmado a prueba interna y aprobar verificación.',
      priorityOrder: 13,
    ),
    _DevBacklogTask(
      id: 'cc_14',
      code: 'CC-14',
      title: 'Notificaciones push nativas FCM en segundo plano',
      column: 'todo',
      isMvp: false,
      module: 'Notificaciones',
      targetUser: 'Administrador',
      targetTab: 'Aprobaciones',
      comments: 'Enviar solicitud con app cerrada y recibir push en Admin.',
      priorityOrder: 14,
    ),
    _DevBacklogTask(
      id: 'cc_15',
      code: 'CC-15',
      title: 'Onboarding autoguiado para nuevas empresas B2B',
      column: 'todo',
      isMvp: false,
      module: 'Licencias B2B',
      targetUser: 'Administrador',
      targetTab: 'Licencia B2B',
      comments: 'Crear empresa B2B de prueba y confirmar aislamiento de datos.',
      priorityOrder: 15,
    ),
  ];

  static const List<({String id, String label, bool defaultDone})> _prdChecklist = [
    (
      id: 'prd_chk_1',
      label: 'Check-In/Out facial 3D dentro de geocerca visible en semáforo.',
      defaultDone: true,
    ),
    (
      id: 'prd_chk_2',
      label: 'Cambios del Supervisor pasan por aprobación Admin (Actual → Propuesto).',
      defaultDone: true,
    ),
    (
      id: 'prd_chk_3',
      label: 'Exportación Excel (5 hojas) sin exponer porcentajes biométricos.',
      defaultDone: true,
    ),
    (
      id: 'prd_chk_4',
      label: 'Consentimiento LFPDPPP obligatorio antes de cámara + Eliminar cuenta.',
      defaultDone: true,
    ),
    (
      id: 'prd_chk_5',
      label: 'Panel Dev Kanban + PRD + SDLC funcionando en Web y App (Modo Prueba).',
      defaultDone: true,
    ),
    (
      id: 'prd_chk_6',
      label: 'Proyecto comercial definitivo (sin UVM) con App Check y Play Store.',
      defaultDone: false,
    ),
  ];

  static const List<({String step, String title, String desc})> _sdlcSteps = [
    (
      step: '01',
      title: 'Entrevista & PRD',
      desc: 'Definir usuarios, casos incómodos y qué queda en «Por ahora no».',
    ),
    (
      step: '02',
      title: 'Backlog & Arquitectura',
      desc: 'Cortar tareas chicas priorizadas con la LÍNEA DEL MVP marcada.',
    ),
    (
      step: '03',
      title: 'Diseño UI',
      desc: 'Interfaz minimalista Cosmic Light / Dusk con transiciones smooth.',
    ),
    (
      step: '04',
      title: 'Sprint (1 a la vez)',
      desc: 'Solo 2–3 tarjetas en En curso; ideas nuevas van directo a Por hacer.',
    ),
    (
      step: '05',
      title: 'Pruebas (QA)',
      desc: 'Probar paso a paso en Android físico + flutter test + build Web.',
    ),
    (
      step: '06',
      title: 'Despliegue & MVP',
      desc: 'Liberar al piloto real y reordenar el backlog con su retroalimentación.',
    ),
  ];

  int _sectionIdx = 0; // 0 = Kanban, 1 = PRD, 2 = SDLC, 3 = Tickets
  int _sectionDir = 1;
  int _kanbanColIdx = 0; // 0 = Por hacer, 1 = En curso, 2 = Terminado
  String _userFilter = 'ALL'; // 'ALL' or one of _kTargetUsers
  bool _groupByUser = true;
  List<_DevBacklogTask> _tasks = List.of(_seedTasks);
  Map<String, bool> _prdChecks = {};
  List<_DevTicketMini> _tickets = const [];
  bool _firestoreConnected = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _backlogSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _prdSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ticketsSub;

  @override
  void initState() {
    super.initState();
    _subscribeStreams();
  }

  void _subscribeStreams() {
    final FirebaseFirestore db;
    try {
      db = FirebaseFirestore.instance;
    } catch (_) {
      _firestoreConnected = false;
      return;
    }

    _backlogSub = db.collection('dev_backlog').snapshots().listen(
      (snap) {
        if (!mounted) return;
        setState(() => _firestoreConnected = true);
        if (snap.docs.isEmpty) {
          for (final t in _seedTasks) {
            db.collection('dev_backlog').doc(t.id).set(t.toMap()).catchError((_) {});
          }
          return;
        }
        final loaded = snap.docs
            .map((d) => _DevBacklogTask.fromDoc(d.id, d.data()))
            .where((t) => t.title.trim().isNotEmpty)
            .toList()
          ..sort((a, b) => a.priorityOrder.compareTo(b.priorityOrder));
        if (loaded.isNotEmpty) {
          setState(() => _tasks = loaded);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _firestoreConnected = false);
      },
    );

    _prdSub = db.collection('dev_prd').doc('checklist').snapshots().listen(
      (snap) {
        if (!mounted || !snap.exists) return;
        final raw = snap.data()?['checks'];
        if (raw is Map) {
          setState(() {
            _prdChecks = raw.map(
              (k, v) => MapEntry(k.toString(), v == true),
            );
          });
        }
      },
      onError: (_) {},
    );

    _ticketsSub = db
        .collection('dev_tickets')
        .orderBy('fechaCreacion', descending: true)
        .limit(40)
        .snapshots()
        .listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _tickets = snap.docs.map((d) {
            final data = d.data();
            return _DevTicketMini(
              id: d.id,
              titulo: (data['titulo'] ?? 'Reporte').toString(),
              modulo: (data['modulo'] ?? 'General').toString(),
              prioridad: (data['prioridad'] ?? 'Media').toString(),
              estado: (data['estado'] ?? 'Abierto').toString(),
              descripcion: (data['descripcion'] ?? '').toString(),
            );
          }).toList();
        });
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _backlogSub?.cancel();
    _prdSub?.cancel();
    _ticketsSub?.cancel();
    super.dispose();
  }

  Future<void> _saveTask(_DevBacklogTask task) async {
    setState(() {
      final exists = _tasks.any((t) => t.id == task.id);
      _tasks = exists
          ? _tasks.map((t) => t.id == task.id ? task : t).toList()
          : [..._tasks, task];
      _tasks.sort((a, b) => a.priorityOrder.compareTo(b.priorityOrder));
    });
    try {
      await FirebaseFirestore.instance
          .collection('dev_backlog')
          .doc(task.id)
          .set(task.toMap());
    } catch (_) {
      // Keep local update even if offline
    }
  }

  Future<void> _deleteTask(String id) async {
    setState(() {
      _tasks = _tasks.where((t) => t.id != id).toList();
    });
    try {
      await FirebaseFirestore.instance.collection('dev_backlog').doc(id).delete();
    } catch (_) {}
  }

  Future<void> _togglePrdCheck(String id, bool defaultDone) async {
    final nextVal = !(_prdChecks[id] ?? defaultDone);
    final nextMap = {..._prdChecks, id: nextVal};
    setState(() => _prdChecks = nextMap);
    try {
      await FirebaseFirestore.instance.collection('dev_prd').doc('checklist').set(
        {
          'companyId': SecuritySanitizer.defaultCompanyId,
          'checks': nextMap,
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  Future<void> _cycleTicketStatus(_DevTicketMini ticket) async {
    const order = ['Abierto', 'En Progreso', 'En Revisión', 'Resuelto'];
    final idx = order.indexOf(ticket.estado);
    final next = order[(idx + 1) % order.length];
    try {
      await FirebaseFirestore.instance
          .collection('dev_tickets')
          .doc(ticket.id)
          .update({
        'estado': next,
        'fechaActualizacion': Timestamp.now(),
      });
    } catch (_) {}
  }

  Future<void> _copyFilteredOrPrompt() async {
    final filtered = _userFilter == 'ALL'
        ? _tasks.where((t) => t.column != 'done').toList()
        : _tasks
            .where((t) => t.targetUser == _userFilter && t.column != 'done')
            .toList();

    final text = filtered.isEmpty
        ? _resumePrompt
        : 'Implementa estas tareas${_userFilter == 'ALL' ? '' : ' de $_userFilter'} de mi Backlog:\n\n'
            '${filtered.map((t) {
              final col = t.column == 'todo' ? 'Por hacer' : 'En curso';
              return '- [${t.code}] ($col · ${t.targetUser} › ${t.targetTab}${t.isMvp ? ' · MVP' : ''}) ${t.title}'
                  '${t.comments.trim().isNotEmpty ? '\n  Comentarios: ${t.comments.trim()}' : ''}';
            }).join('\n\n')}';

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          filtered.isEmpty
              ? 'Prompt de sesión copiado.'
              : _userFilter == 'ALL'
                  ? 'Pendientes copiados para pegar en Antigravity.'
                  : 'Tareas de $_userFilter copiadas al portapapeles.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Color _userAccent(String user) {
    switch (user) {
      case 'Trabajador':
        return AppTheme.bsSuccess;
      case 'Supervisor':
        return AppTheme.bsWarning;
      case 'Administrador':
        return AppTheme.bsAccent;
      case 'Dev':
        return const Color(0xFF9333EA);
      default:
        return AppTheme.textSecondary;
    }
  }

  Future<void> _showAddIdeaModal() async {
    final titleCtrl = TextEditingController();
    final commentCtrl = TextEditingController();
    String targetUser = _userFilter == 'ALL' ? 'Trabajador' : _userFilter;
    String targetTab = (_kTabsByUser[targetUser] ?? const ['General']).first;
    String column = 'todo';
    bool isMvp = false;

    final created = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, a1, a2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, sec, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 7 * curved.value,
            sigmaY: 7 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: StatefulBuilder(
                builder: (dialogCtx, setModalState) {
                  final tabOptions = _kTabsByUser[targetUser] ?? const ['General'];
                  return Center(
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        width: MediaQuery.sizeOf(dialogCtx).width * 0.92,
                        constraints: const BoxConstraints(maxWidth: 480),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.borderSubtle),
                          boxShadow: AppTheme.bsShadowHero,
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.add_task_rounded, color: AppTheme.bsAccent),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Anotar idea al Backlog',
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: titleCtrl,
                                maxLength: 180,
                                decoration: const InputDecoration(
                                  labelText: 'Título de la idea o tarea',
                                  hintText: 'Ej. Mostrar aviso si ya hizo Check-In',
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Mini formulario: Usuario afectado + Pestaña afectada
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppTheme.borderSubtle),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'ALCANCE DE LA MEJORA',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    DropdownButtonFormField<String>(
                                      initialValue: targetUser,
                                      decoration: const InputDecoration(
                                        labelText: 'Usuario afectado',
                                      ),
                                      items: _kTargetUsers
                                          .map(
                                            (u) => DropdownMenuItem(
                                              value: u,
                                              child: Text(u),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setModalState(() {
                                          targetUser = v;
                                          targetTab =
                                              (_kTabsByUser[v] ?? const ['General']).first;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    DropdownButtonFormField<String>(
                                      key: ValueKey('add_tab_$targetUser'),
                                      initialValue: tabOptions.contains(targetTab)
                                          ? targetTab
                                          : tabOptions.first,
                                      decoration: const InputDecoration(
                                        labelText: 'Pestaña / Pantalla afectada',
                                      ),
                                      items: tabOptions
                                          .map(
                                            (tab) => DropdownMenuItem(
                                              value: tab,
                                              child: Text(tab),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setModalState(() => targetTab = v);
                                        }
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    DropdownButtonFormField<String>(
                                      initialValue: column,
                                      decoration: const InputDecoration(
                                        labelText: 'Columna inicial',
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'todo',
                                          child: Text('Por hacer (Backlog)'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'in_progress',
                                          child: Text('En curso (Sprint activo)'),
                                        ),
                                      ],
                                      onChanged: (v) =>
                                          setModalState(() => column = v ?? 'todo'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: commentCtrl,
                                maxLength: _kMaxCommentChars,
                                minLines: 4,
                                maxLines: 8,
                                keyboardType: TextInputType.multiline,
                                decoration: const InputDecoration(
                                  labelText: 'Comentarios, detalles y cómo probarla',
                                  hintText:
                                      'Explica con todo detalle qué quieres cambiar, casos especiales y cómo verificarlo...',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 6),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: isMvp,
                                title: Text(
                                  'Indispensable para el MVP',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  'Déjalo desmarcado si puede ir después del piloto.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                onChanged: (v) => setModalState(() => isMvp = v ?? false),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                                    child: const Text('Cancelar'),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(110, 42),
                                      backgroundColor: AppTheme.bsDark,
                                    ),
                                    onPressed: () {
                                      if (titleCtrl.text.trim().isEmpty) return;
                                      Navigator.of(dialogCtx).pop(true);
                                    },
                                    child: const Text('Guardar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (created == true) {
      final cleanTitle = SecuritySanitizer.sanitizeText(titleCtrl.text, maxLength: 180);
      final cleanComments = SecuritySanitizer.sanitizeText(
        commentCtrl.text,
        maxLength: _kMaxCommentChars,
      );
      final maxOrder = _tasks.fold<int>(
        0,
        (acc, t) => t.priorityOrder > acc ? t.priorityOrder : acc,
      );
      final nextNum = _tasks.length + 1;
      final code = 'CC-${nextNum.toString().padLeft(2, '0')}';
      await _saveTask(
        _DevBacklogTask(
          id: 'cc_${DateTime.now().millisecondsSinceEpoch}',
          code: code,
          title: cleanTitle,
          column: column,
          isMvp: isMvp,
          module: targetTab == 'General' ? targetUser : '$targetUser · $targetTab',
          targetUser: targetUser,
          targetTab: targetTab,
          comments: cleanComments.isEmpty
              ? 'Probar la función en App y Web antes de cerrar el sprint.'
              : cleanComments,
          priorityOrder: maxOrder + 1,
        ),
      );
    }
    titleCtrl.dispose();
    commentCtrl.dispose();
  }

  Future<void> _showTaskDetailModal(_DevBacklogTask task) async {
    String editUser = task.targetUser;
    String editTab = task.targetTab;
    final commentCtrl = TextEditingController(text: task.comments);

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, a1, a2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, sec, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 7 * curved.value,
            sigmaY: 7 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: StatefulBuilder(
                builder: (dialogCtx, setModalState) {
                  final tabOptions = _kTabsByUser[editUser] ?? const ['General'];
                  return Center(
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        width: MediaQuery.sizeOf(dialogCtx).width * 0.92,
                        constraints: const BoxConstraints(maxWidth: 480),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.borderSubtle),
                          boxShadow: AppTheme.bsShadowHero,
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  BsBadge(text: task.code, variant: BsVariant.primary),
                                  const SizedBox(width: 6),
                                  BsBadge(
                                    text: task.isMvp ? 'MVP' : 'Post-MVP',
                                    variant: task.isMvp
                                        ? BsVariant.warning
                                        : BsVariant.secondary,
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close_rounded, size: 19),
                                    onPressed: () => Navigator.of(dialogCtx).pop(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                task.title,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                initialValue: editUser,
                                decoration: const InputDecoration(
                                  labelText: 'Usuario afectado',
                                ),
                                items: _kTargetUsers
                                    .map(
                                      (u) => DropdownMenuItem(value: u, child: Text(u)),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setModalState(() {
                                    editUser = v;
                                    editTab = (_kTabsByUser[v] ?? const ['General']).first;
                                  });
                                },
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                key: ValueKey('edit_tab_$editUser'),
                                initialValue: tabOptions.contains(editTab)
                                    ? editTab
                                    : tabOptions.first,
                                decoration: const InputDecoration(
                                  labelText: 'Pestaña / Pantalla afectada',
                                ),
                                items: tabOptions
                                    .map(
                                      (tab) => DropdownMenuItem(
                                        value: tab,
                                        child: Text(tab),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setModalState(() => editTab = v);
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: commentCtrl,
                                maxLength: _kMaxCommentChars,
                                minLines: 4,
                                maxLines: 8,
                                keyboardType: TextInputType.multiline,
                                decoration: const InputDecoration(
                                  labelText: 'Comentarios y pasos de prueba',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (task.column != 'todo')
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.of(dialogCtx).pop();
                                        _saveTask(task.copyWith(column: 'todo'));
                                      },
                                      icon: const Icon(Icons.inbox_outlined, size: 15),
                                      label: const Text('Por hacer'),
                                    ),
                                  if (task.column != 'in_progress')
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.of(dialogCtx).pop();
                                        _saveTask(task.copyWith(column: 'in_progress'));
                                      },
                                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                      label: const Text('En curso'),
                                    ),
                                  if (task.column != 'done')
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 38),
                                        backgroundColor: AppTheme.bsSuccess,
                                      ),
                                      onPressed: () {
                                        Navigator.of(dialogCtx).pop();
                                        _saveTask(task.copyWith(column: 'done'));
                                      },
                                      icon: const Icon(Icons.check_rounded, size: 16),
                                      label: const Text('Terminar'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.bsDanger,
                                    ),
                                    onPressed: () {
                                      Navigator.of(dialogCtx).pop();
                                      _deleteTask(task.id);
                                    },
                                    icon: const Icon(Icons.delete_outline_rounded, size: 15),
                                    label: const Text('Eliminar'),
                                  ),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 40),
                                      backgroundColor: AppTheme.bsDark,
                                    ),
                                    onPressed: () {
                                      final cleanComments = SecuritySanitizer.sanitizeText(
                                        commentCtrl.text,
                                        maxLength: _kMaxCommentChars,
                                      );
                                      Navigator.of(dialogCtx).pop();
                                      _saveTask(
                                        task.copyWith(
                                          targetUser: editUser,
                                          targetTab: editTab,
                                          comments: cleanComments,
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.save_outlined, size: 16),
                                    label: const Text('Guardar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final mvpList = _tasks.where((t) => t.isMvp).toList();
    final doneMvp = mvpList.where((t) => t.column == 'done').length;
    final remainingMvp = (mvpList.length - doneMvp).clamp(0, mvpList.length);
    final pct = mvpList.isEmpty ? 100 : ((doneMvp / mvpList.length) * 100).round();

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/dev'),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.menu_rounded, color: AppTheme.textPrimary),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Panel Dev',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              _firestoreConnected ? 'Sync en vivo · Web + App' : 'Modo local',
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _userFilter == 'ALL'
                ? 'Copiar tareas pendientes'
                : 'Copiar tareas de $_userFilter',
            icon: Icon(Icons.copy_rounded, size: 20, color: AppTheme.textPrimary),
            onPressed: _copyFilteredOrPrompt,
          ),
          IconButton(
            tooltip: 'Anotar idea al Backlog',
            icon: Icon(Icons.add_circle_outline_rounded, size: 22, color: AppTheme.bsAccent),
            onPressed: _showAddIdeaModal,
          ),
          IconButton(
            tooltip: 'Salir',
            icon: Icon(Icons.logout_rounded, size: 20, color: AppTheme.textSecondary),
            onPressed: () async {
              await provider.logoutToKiosco();
              if (context.mounted) context.go('/');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Live MVP Progress Hero Strip
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderSubtle),
              boxShadow: AppTheme.bsShadowSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    BsBadge(
                      text: remainingMvp == 0
                          ? '¡MVP COMPLETO!'
                          : remainingMvp == 1
                              ? 'FALTA 1 PARA EL MVP'
                              : 'FALTAN $remainingMvp PARA EL MVP',
                      variant: remainingMvp == 0 ? BsVariant.success : BsVariant.primary,
                      icon: Icons.flag_rounded,
                    ),
                    const Spacer(),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: pct / 100.0,
                    minHeight: 8,
                    backgroundColor: AppTheme.surfaceBg,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      remainingMvp == 0 ? AppTheme.bsSuccess : AppTheme.bsAccent,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$doneMvp de ${mvpList.length} tareas MVP terminadas · ${_tasks.where((t) => t.column == 'in_progress').length} en curso',
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),

          // 4-Section Segmented Control (NO Android Emulator)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SmoothSegmentedControl(
              selectedIndex: _sectionIdx,
              onChanged: (idx) {
                setState(() {
                  _sectionDir = idx >= _sectionIdx ? 1 : -1;
                  _sectionIdx = idx;
                });
              },
              items: const [
                SmoothSegmentItem(label: 'Kanban', icon: Icons.view_kanban_outlined),
                SmoothSegmentItem(label: 'PRD', icon: Icons.description_outlined),
                SmoothSegmentItem(label: 'SDLC', icon: Icons.layers_outlined),
                SmoothSegmentItem(label: 'Tickets', icon: Icons.bug_report_outlined),
              ],
            ),
          ),

          const SizedBox(height: 10),

          Expanded(
            child: SmoothContentSwitcher(
              direction: _sectionDir,
              child: KeyedSubtree(
                key: ValueKey(_sectionIdx),
                child: switch (_sectionIdx) {
                  0 => _buildKanbanView(),
                  1 => _buildPrdView(),
                  2 => _buildSdlcView(),
                  _ => _buildTicketsView(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanView() {
    const colKeys = ['todo', 'in_progress', 'done'];
    final activeKey = colKeys[_kanbanColIdx];

    final visibleByUser = _userFilter == 'ALL'
        ? _tasks
        : _tasks.where((t) => t.targetUser == _userFilter).toList();

    final todoCount = visibleByUser.where((t) => t.column == 'todo').length;
    final progCount = visibleByUser.where((t) => t.column == 'in_progress').length;
    final doneCount = visibleByUser.where((t) => t.column == 'done').length;

    final colTasks = visibleByUser.where((t) => t.column == activeKey).toList()
      ..sort((a, b) {
        if (activeKey == 'todo' && a.isMvp != b.isMvp) return a.isMvp ? -1 : 1;
        return a.priorityOrder.compareTo(b.priorityOrder);
      });

    final mvpInTodo = activeKey == 'todo'
        ? colTasks.where((t) => t.isMvp).toList()
        : colTasks;
    final postInTodo = activeKey == 'todo'
        ? colTasks.where((t) => !t.isMvp).toList()
        : <_DevBacklogTask>[];

    List<Widget> buildGroupedCards(List<_DevBacklogTask> list) {
      if (!_groupByUser || _userFilter != 'ALL') {
        return [for (final task in list) _buildTaskCard(task)];
      }
      final widgets = <Widget>[];
      for (final u in _kTargetUsers) {
        final group = list.where((t) => t.targetUser == u).toList();
        if (group.isEmpty) continue;
        final accent = _userAccent(u);
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(8),
                border: Border(left: BorderSide(color: accent, width: 3.5)),
              ),
              child: Row(
                children: [
                  Text(
                    u.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${group.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        for (final task in group) {
          widgets.add(_buildTaskCard(task));
        }
      }
      return widgets;
    }

    return Column(
      children: [
        // User filter strip + Group toggle
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _userFilterPill('ALL', 'Todos (${_tasks.length})'),
              for (final u in _kTargetUsers)
                _userFilterPill(
                  u,
                  '$u (${_tasks.where((t) => t.targetUser == u).length})',
                ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: ActionChip(
                  label: Text(
                    _groupByUser ? 'Agrupado ✓' : 'Agrupar',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => setState(() => _groupByUser = !_groupByUser),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _colChip(0, 'Por hacer ($todoCount)', AppTheme.textSecondary),
              const SizedBox(width: 6),
              _colChip(1, 'En curso ($progCount)', AppTheme.bsWarning),
              const SizedBox(width: 6),
              _colChip(2, 'Terminado ($doneCount)', AppTheme.bsSuccess),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
            children: [
              if (colTasks.isEmpty)
                BsCard(
                  bodyPadding: const EdgeInsets.all(24),
                  body: Center(
                    child: Text(
                      'Sin tarjetas en esta columna.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ),
              ...buildGroupedCards(mvpInTodo),
              if (postInTodo.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: AppTheme.bsAccent)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'LÍNEA DEL MVP · POST-PILOTO',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppTheme.bsAccent,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: AppTheme.bsAccent)),
                    ],
                  ),
                ),
                ...buildGroupedCards(postInTodo),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _userFilterPill(String value, String label) {
    final active = _userFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? AppTheme.inkOnDark : AppTheme.textPrimary,
          ),
        ),
        selected: active,
        selectedColor: AppTheme.bsDark,
        backgroundColor: AppTheme.cardBg,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          setState(() => _userFilter = value);
        },
      ),
    );
  }

  Widget _colChip(int idx, String label, Color accent) {
    final active = _kanbanColIdx == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _kanbanColIdx = idx);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.16) : AppTheme.cardBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: active ? accent : AppTheme.borderSubtle,
              width: active ? 1.4 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: active ? accent : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCard(_DevBacklogTask task) {
    final accent = _userAccent(task.targetUser);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TactileScale(
        onTap: () => _showTaskDetailModal(task),
        child: BsCard(
          bodyPadding: const EdgeInsets.all(14),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BsBadge(text: task.code, variant: BsVariant.secondary),
                  const SizedBox(width: 6),
                  BsBadge(
                    text: task.isMvp ? 'MVP' : 'Después',
                    variant: task.isMvp ? BsVariant.primary : BsVariant.secondary,
                  ),
                  const Spacer(),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${task.targetUser} › ${task.targetTab}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                task.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  height: 1.32,
                ),
              ),
              if (task.comments.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  task.comments,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (task.column != 'todo')
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () => _saveTask(
                        task.copyWith(
                          column: task.column == 'done' ? 'in_progress' : 'todo',
                        ),
                      ),
                      child: Text(
                        task.column == 'done' ? '← En curso' : '← Por hacer',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  if (task.column != 'done') ...[
                    const SizedBox(width: 6),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        backgroundColor: task.column == 'todo'
                            ? AppTheme.bsAccent
                            : AppTheme.bsSuccess,
                      ),
                      onPressed: () => _saveTask(
                        task.copyWith(
                          column: task.column == 'todo' ? 'in_progress' : 'done',
                        ),
                      ),
                      child: Text(
                        task.column == 'todo' ? 'En curso →' : 'Terminar ✓',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrdView() {
    final verified = _prdChecklist
        .where((c) => _prdChecks[c.id] ?? c.defaultDone)
        .length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(16),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cómo sé que está lista (MVP)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  BsBadge(
                    text: '$verified/${_prdChecklist.length}',
                    variant: BsVariant.success,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final item in _prdChecklist)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _prdChecks[item.id] ?? item.defaultDone,
                  title: Text(
                    item.label,
                    style: TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
                  ),
                  onChanged: (_) => _togglePrdCheck(item.id, item.defaultDone),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BsCard(
          bodyPadding: const EdgeInsets.all(16),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Por ahora no (Límite de alcance)',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.bsWarning,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '• Sin huella dactilar (local_auth) ni simuladores de rostro.\n'
                '• Sin enlaces de compra dentro de la app Android (Play Billing).\n'
                '• Sin chat libre ni timbrado CFDI automático en el MVP.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSdlcView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(16),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pasos del desarrollo de software (SDLC)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Trabaja un sprint a la vez: 2–3 tarjetas, pruebas y aprobación.',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              for (final st in _sdlcSteps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.bsAccentSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          st.step,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.bsAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              st.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              st.desc,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTicketsView() {
    if (_tickets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Sin tickets en el Canal Dev todavía.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      itemCount: _tickets.length,
      itemBuilder: (context, i) {
        final t = _tickets[i];
        final variant = t.estado == 'Resuelto'
            ? BsVariant.success
            : t.estado == 'En Progreso'
                ? BsVariant.warning
                : BsVariant.primary;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BsCard(
            bodyPadding: const EdgeInsets.all(14),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BsBadge(text: t.estado, variant: variant),
                    const SizedBox(width: 6),
                    BsBadge(text: t.prioridad, variant: BsVariant.secondary),
                    const Spacer(),
                    Text(
                      t.modulo,
                      style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t.titulo,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (t.descripcion.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    t.descripcion,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => _cycleTicketStatus(t),
                    child: const Text('Cambiar estado', style: TextStyle(fontSize: 11.5)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
