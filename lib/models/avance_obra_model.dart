class BitacoraSubtareaModel {
  static const String tipoAvance = 'AVANCE';
  static const String tipoTerminacion = 'TERMINACION';
  static const String tipoComentario = 'COMENTARIO';
  static const String tipoValidacion = 'VALIDACION';
  static const String tipoCorreccion = 'CORRECCION';

  final String id;
  final DateTime fecha;
  final String autorRol; // 'ADMIN' | 'SUPERVISOR'
  final String autorNombre;
  final String tipo;
  final String nota;
  final String? fotoBase64;

  const BitacoraSubtareaModel({
    required this.id,
    required this.fecha,
    required this.autorRol,
    required this.autorNombre,
    required this.tipo,
    required this.nota,
    this.fotoBase64,
  });

  bool get isAdmin => autorRol.toUpperCase() == 'ADMIN';
  bool get isSupervisor => !isAdmin;
  bool get hasPhoto => fotoBase64 != null && fotoBase64!.isNotEmpty;

  factory BitacoraSubtareaModel.fromMap(
    Map<String, dynamic> map, {
    int index = 0,
  }) {
    return BitacoraSubtareaModel(
      id: (map['id'] as String?)?.trim().isNotEmpty == true
          ? (map['id'] as String).trim()
          : 'bit_$index',
      fecha: SubtareaAvanceModel._parseDate(map['fecha']) ?? DateTime.now(),
      autorRol:
          ((map['autorRol'] as String?)?.toUpperCase() == 'ADMIN')
              ? 'ADMIN'
              : 'SUPERVISOR',
      autorNombre: (map['autorNombre'] as String?)?.trim().isNotEmpty == true
          ? (map['autorNombre'] as String).trim()
          : (((map['autorRol'] as String?)?.toUpperCase() == 'ADMIN')
              ? 'Administrador'
              : 'Supervisor'),
      tipo: (map['tipo'] as String?)?.toUpperCase() ?? tipoAvance,
      nota: (map['nota'] as String?) ?? '',
      fotoBase64: map['fotoBase64'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fecha': fecha.toIso8601String(),
      'autorRol': autorRol,
      'autorNombre': autorNombre,
      'tipo': tipo,
      'nota': nota,
      if (fotoBase64 != null && fotoBase64!.isNotEmpty)
        'fotoBase64': fotoBase64,
    };
  }
}

class SubtareaAvanceModel {
  static const String estadoPendiente = 'pendiente';
  static const String estadoEnCurso = 'en_curso';
  static const String estadoEvidenciaEnviada = 'evidencia_enviada';
  static const String estadoValidada = 'validada';
  static const String estadoRechazada = 'rechazada';

  final String id;
  final String titulo;
  final DateTime fechaLimite;
  final String estado;
  final String? evidenciaFotoBase64;
  final String? evidenciaNota;
  final String? enviadoPor;
  final DateTime? fechaEvidencia;
  final String? notaAdmin;
  final DateTime? fechaValidacion;
  final List<BitacoraSubtareaModel> bitacora;

  const SubtareaAvanceModel({
    required this.id,
    required this.titulo,
    required this.fechaLimite,
    this.estado = estadoPendiente,
    this.evidenciaFotoBase64,
    this.evidenciaNota,
    this.enviadoPor,
    this.fechaEvidencia,
    this.notaAdmin,
    this.fechaValidacion,
    this.bitacora = const [],
  });

  bool get esPendiente => estado == estadoPendiente;
  bool get esEnCurso => estado == estadoEnCurso;
  bool get tieneEvidenciaEnRevision => estado == estadoEvidenciaEnviada;
  bool get esValidada => estado == estadoValidada;
  bool get esRechazada => estado == estadoRechazada;

  /// True when the Supervisor has submitted at least one progress/completion
  /// evidence entry (photo or note), enabling Admin completion/approval.
  bool get tieneEvidencia {
    if (estado == estadoEvidenciaEnviada) return true;
    if (evidenciaFotoBase64 != null && evidenciaFotoBase64!.isNotEmpty) {
      return true;
    }
    if (evidenciaNota != null && evidenciaNota!.trim().isNotEmpty) {
      return true;
    }
    return bitacora.any(
      (b) =>
          b.isSupervisor &&
          (b.hasPhoto || b.nota.trim().isNotEmpty),
    );
  }

  /// Human-readable countdown label against [reference] (defaults to now).
  String countdownLabel([DateTime? reference]) {
    if (esValidada) return 'Completada';
    final now = reference ?? DateTime.now();
    final diff = fechaLimite.difference(now);
    if (diff.isNegative) {
      final abs = diff.abs();
      if (abs.inDays >= 1) return 'Atrasada ${abs.inDays}d';
      if (abs.inHours >= 1) return 'Atrasada ${abs.inHours}h';
      return 'Vencida';
    }
    if (diff.inDays >= 1) {
      final remHours = diff.inHours % 24;
      return remHours > 0
          ? 'Faltan ${diff.inDays}d ${remHours}h'
          : 'Faltan ${diff.inDays}d';
    }
    if (diff.inHours >= 1) {
      return 'Faltan ${diff.inHours}h';
    }
    return 'Vence en ${diff.inMinutes.clamp(1, 59)}m';
  }

  bool isOverdue([DateTime? reference]) {
    if (esValidada) return false;
    return fechaLimite.isBefore(reference ?? DateTime.now());
  }

  SubtareaAvanceModel copyWith({
    String? titulo,
    DateTime? fechaLimite,
    String? estado,
    String? evidenciaFotoBase64,
    String? evidenciaNota,
    String? enviadoPor,
    DateTime? fechaEvidencia,
    String? notaAdmin,
    DateTime? fechaValidacion,
    List<BitacoraSubtareaModel>? bitacora,
  }) {
    return SubtareaAvanceModel(
      id: id,
      titulo: titulo ?? this.titulo,
      fechaLimite: fechaLimite ?? this.fechaLimite,
      estado: estado ?? this.estado,
      evidenciaFotoBase64: evidenciaFotoBase64 ?? this.evidenciaFotoBase64,
      evidenciaNota: evidenciaNota ?? this.evidenciaNota,
      enviadoPor: enviadoPor ?? this.enviadoPor,
      fechaEvidencia: fechaEvidencia ?? this.fechaEvidencia,
      notaAdmin: notaAdmin ?? this.notaAdmin,
      fechaValidacion: fechaValidacion ?? this.fechaValidacion,
      bitacora: bitacora ?? this.bitacora,
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is DateTime) return raw;
    if (raw.runtimeType.toString() == 'Timestamp') {
      return (raw as dynamic).toDate() as DateTime;
    }
    return null;
  }

  factory SubtareaAvanceModel.fromMap(
    Map<String, dynamic> map, {
    int index = 0,
  }) {
    final rawEstado =
        (map['estado'] as String?)?.toLowerCase().trim() ?? estadoPendiente;
    final resolvedEstado = (rawEstado == estadoPendiente ||
            rawEstado == estadoEnCurso ||
            rawEstado == estadoEvidenciaEnviada ||
            rawEstado == estadoValidada ||
            rawEstado == estadoRechazada)
        ? rawEstado
        : estadoPendiente;

    final rawBit = map['bitacora'];
    final parsedBit = <BitacoraSubtareaModel>[];
    if (rawBit is List) {
      for (int i = 0; i < rawBit.length; i++) {
        final item = rawBit[i];
        if (item is Map) {
          parsedBit.add(
            BitacoraSubtareaModel.fromMap(
              Map<String, dynamic>.from(item),
              index: i,
            ),
          );
        }
      }
    }

    return SubtareaAvanceModel(
      id: (map['id'] as String?)?.trim().isNotEmpty == true
          ? (map['id'] as String).trim()
          : 'sub_$index',
      titulo: (map['titulo'] as String?)?.trim().isNotEmpty == true
          ? (map['titulo'] as String).trim()
          : 'Línea de validación ${index + 1}',
      fechaLimite: _parseDate(map['fechaLimite']) ??
          DateTime.now().add(const Duration(days: 3)),
      estado: resolvedEstado,
      evidenciaFotoBase64: map['evidenciaFotoBase64'] as String?,
      evidenciaNota: map['evidenciaNota'] as String?,
      enviadoPor: map['enviadoPor'] as String?,
      fechaEvidencia: _parseDate(map['fechaEvidencia']),
      notaAdmin: map['notaAdmin'] as String?,
      fechaValidacion: _parseDate(map['fechaValidacion']),
      bitacora: parsedBit,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titulo': titulo,
      'fechaLimite': fechaLimite.toIso8601String(),
      'estado': estado,
      if (evidenciaFotoBase64 != null && evidenciaFotoBase64!.isNotEmpty)
        'evidenciaFotoBase64': evidenciaFotoBase64,
      if (evidenciaNota != null && evidenciaNota!.isNotEmpty)
        'evidenciaNota': evidenciaNota,
      if (enviadoPor != null && enviadoPor!.isNotEmpty)
        'enviadoPor': enviadoPor,
      if (fechaEvidencia != null)
        'fechaEvidencia': fechaEvidencia!.toIso8601String(),
      if (notaAdmin != null && notaAdmin!.isNotEmpty) 'notaAdmin': notaAdmin,
      if (fechaValidacion != null)
        'fechaValidacion': fechaValidacion!.toIso8601String(),
      if (bitacora.isNotEmpty)
        'bitacora': bitacora.map((b) => b.toMap()).toList(),
    };
  }
}

class AvanceObraModel {
  static const String estadoPendiente = 'pendiente';
  static const String estadoEnCurso = 'en_curso';
  static const String estadoCompletado = 'completado';

  final String id;
  final String obraId;
  final String titulo;
  final String fasePlaneacion;
  final String periodo;
  final double porcentajeReal;
  final double porcentajePlaneado;
  final String descripcion;
  final String reportadoPor;
  final String? fotoBase64;
  final String estado;
  final DateTime fecha;
  final DateTime? fechaLimite;
  final List<SubtareaAvanceModel> subtareas;

  const AvanceObraModel({
    required this.id,
    required this.obraId,
    required this.titulo,
    required this.fasePlaneacion,
    this.periodo = 'Semanal',
    required this.porcentajeReal,
    this.porcentajePlaneado = 100.0,
    required this.descripcion,
    required this.reportadoPor,
    this.fotoBase64,
    String? estado,
    required this.fecha,
    this.fechaLimite,
    this.subtareas = const [],
  }) : estado = estado ??
            (porcentajeReal >= 100
                ? estadoCompletado
                : porcentajeReal > 0
                    ? estadoEnCurso
                    : estadoPendiente);

  /// Computes automatic percentage and status strictly from validated subtasks.
  static ({double porcentaje, String estado}) computeAutoProgress(
    List<SubtareaAvanceModel> subtareas,
  ) {
    if (subtareas.isEmpty) {
      return (porcentaje: 0.0, estado: estadoPendiente);
    }
    final validated = subtareas.where((s) => s.esValidada).length;
    final hasActivity = subtareas.any(
      (s) => s.tieneEvidenciaEnRevision || s.esEnCurso || s.tieneEvidencia,
    );
    final pct = ((validated / subtareas.length) * 100.0).roundToDouble();
    final estado = validated >= subtareas.length
        ? estadoCompletado
        : (validated > 0 || hasActivity)
            ? estadoEnCurso
            : estadoPendiente;
    return (porcentaje: pct.clamp(0.0, 100.0), estado: estado);
  }

  double get porcentajeCalculado => subtareas.isNotEmpty
      ? computeAutoProgress(subtareas).porcentaje
      : porcentajeReal.clamp(0.0, 100.0);

  String get estadoCalculado => subtareas.isNotEmpty
      ? computeAutoProgress(subtareas).estado
      : estado;

  int get subtareasValidadasCount =>
      subtareas.where((s) => s.esValidada).length;

  int get subtareasEnRevisionCount =>
      subtareas.where((s) => s.tieneEvidenciaEnRevision).length;

  DateTime? get proximaFechaLimite {
    final active = subtareas.where((s) => !s.esValidada).toList();
    if (active.isNotEmpty) {
      active.sort((a, b) => a.fechaLimite.compareTo(b.fechaLimite));
      return active.first.fechaLimite;
    }
    return fechaLimite;
  }

  bool get esPendiente => estadoCalculado == estadoPendiente;
  bool get esEnCurso => estadoCalculado == estadoEnCurso;
  bool get esCompletado => estadoCalculado == estadoCompletado;

  AvanceObraModel copyWith({
    String? titulo,
    String? fasePlaneacion,
    String? periodo,
    double? porcentajeReal,
    double? porcentajePlaneado,
    String? descripcion,
    String? fotoBase64,
    String? estado,
    DateTime? fechaLimite,
    List<SubtareaAvanceModel>? subtareas,
  }) {
    final nextSubs = subtareas ?? this.subtareas;
    final auto = nextSubs.isNotEmpty ? computeAutoProgress(nextSubs) : null;
    final nextPct = auto?.porcentaje ?? porcentajeReal ?? this.porcentajeReal;
    final nextEstado = auto?.estado ?? estado ?? this.estado;
    return AvanceObraModel(
      id: id,
      obraId: obraId,
      titulo: titulo ?? this.titulo,
      fasePlaneacion: fasePlaneacion ?? this.fasePlaneacion,
      periodo: periodo ?? this.periodo,
      porcentajeReal: nextPct,
      porcentajePlaneado: porcentajePlaneado ?? this.porcentajePlaneado,
      descripcion: descripcion ?? this.descripcion,
      reportadoPor: reportadoPor,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      estado: nextEstado,
      fecha: fecha,
      fechaLimite: fechaLimite ?? this.fechaLimite,
      subtareas: nextSubs,
    );
  }

  factory AvanceObraModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parsedFecha = DateTime.now();
    final raw = map['fecha'];
    if (raw is String) {
      parsedFecha = DateTime.tryParse(raw) ?? DateTime.now();
    } else if (raw != null && raw.runtimeType.toString() == 'Timestamp') {
      parsedFecha = (raw as dynamic).toDate() as DateTime;
    }

    final parsedFechaLimite = SubtareaAvanceModel._parseDate(map['fechaLimite']);

    final rawSubs = map['subtareas'];
    final parsedSubs = <SubtareaAvanceModel>[];
    if (rawSubs is List) {
      for (int i = 0; i < rawSubs.length; i++) {
        final item = rawSubs[i];
        if (item is Map) {
          parsedSubs.add(
            SubtareaAvanceModel.fromMap(
              Map<String, dynamic>.from(item),
              index: i,
            ),
          );
        }
      }
    }

    final auto = parsedSubs.isNotEmpty ? computeAutoProgress(parsedSubs) : null;
    final pctReal =
        auto?.porcentaje ?? (map['porcentajeReal'] as num?)?.toDouble() ?? 0.0;
    final rawEstado = (map['estado'] as String?)?.toLowerCase().trim();
    final resolvedEstado = auto?.estado ??
        ((rawEstado == estadoPendiente ||
                rawEstado == estadoEnCurso ||
                rawEstado == estadoCompletado)
            ? rawEstado
            : (pctReal >= 100
                ? estadoCompletado
                : pctReal > 0
                    ? estadoEnCurso
                    : estadoPendiente));

    return AvanceObraModel(
      id: id,
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      titulo: (map['titulo'] as String?) ?? 'Avance de obra',
      fasePlaneacion: (map['fasePlaneacion'] as String?) ?? 'Obra Negra',
      periodo: (map['periodo'] as String?) ?? 'Semanal',
      porcentajeReal: pctReal,
      porcentajePlaneado:
          (map['porcentajePlaneado'] as num?)?.toDouble() ?? 100.0,
      descripcion: (map['descripcion'] as String?) ?? '',
      reportadoPor: (map['reportadoPor'] as String?) ?? 'Administrador',
      fotoBase64: map['fotoBase64'] as String?,
      estado: resolvedEstado,
      fecha: parsedFecha,
      fechaLimite: parsedFechaLimite,
      subtareas: parsedSubs,
    );
  }

  Map<String, dynamic> toMap() {
    final auto = subtareas.isNotEmpty ? computeAutoProgress(subtareas) : null;
    return {
      'obraId': obraId,
      'titulo': titulo,
      'fasePlaneacion': fasePlaneacion,
      'periodo': periodo,
      'porcentajeReal': auto?.porcentaje ?? porcentajeReal,
      'porcentajePlaneado': porcentajePlaneado,
      'descripcion': descripcion,
      'reportadoPor': reportadoPor,
      'estado': auto?.estado ?? estado,
      'fotoBase64': ?fotoBase64,
      'fecha': fecha.toIso8601String(),
      if (fechaLimite != null) 'fechaLimite': fechaLimite!.toIso8601String(),
      'subtareas': subtareas.map((s) => s.toMap()).toList(),
    };
  }
}
