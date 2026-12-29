class AvanceObraModel {
  static const String estadoPendiente = 'pendiente';
  static const String estadoEnCurso = 'en_curso';
  static const String estadoCompletado = 'completado';

  final String id;
  final String obraId;
  final String titulo;
  final String fasePlaneacion; // Cimentación | Estructura | Albañilería | Instalaciones | Acabados
  final String periodo; // Diario | Semanal | Mensual
  final double porcentajeReal;
  final double porcentajePlaneado;
  final String descripcion;
  final String reportadoPor;
  final String? fotoBase64;
  final String estado; // pendiente | en_curso | completado
  final DateTime fecha;

  const AvanceObraModel({
    required this.id,
    required this.obraId,
    required this.titulo,
    required this.fasePlaneacion,
    this.periodo = 'Diario',
    required this.porcentajeReal,
    required this.porcentajePlaneado,
    required this.descripcion,
    required this.reportadoPor,
    this.fotoBase64,
    String? estado,
    required this.fecha,
  }) : estado = estado ??
            (porcentajeReal >= 100
                ? estadoCompletado
                : porcentajeReal > 0
                    ? estadoEnCurso
                    : estadoPendiente);

  bool get esPendiente => estado == estadoPendiente;
  bool get esEnCurso => estado == estadoEnCurso;
  bool get esCompletado => estado == estadoCompletado;

  AvanceObraModel copyWith({
    String? titulo,
    String? fasePlaneacion,
    String? periodo,
    double? porcentajeReal,
    double? porcentajePlaneado,
    String? descripcion,
    String? fotoBase64,
    String? estado,
  }) {
    final nextPct = porcentajeReal ?? this.porcentajeReal;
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
      estado: estado ?? this.estado,
      fecha: fecha,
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

    final pctReal = (map['porcentajeReal'] as num?)?.toDouble() ?? 0.0;
    final rawEstado = (map['estado'] as String?)?.toLowerCase().trim();
    final resolvedEstado = (rawEstado == estadoPendiente ||
            rawEstado == estadoEnCurso ||
            rawEstado == estadoCompletado)
        ? rawEstado
        : (pctReal >= 100
            ? estadoCompletado
            : pctReal > 0
                ? estadoEnCurso
                : estadoPendiente);

    return AvanceObraModel(
      id: id,
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      titulo: (map['titulo'] as String?) ?? 'Avance de obra',
      fasePlaneacion: (map['fasePlaneacion'] as String?) ?? 'Obra Negra',
      periodo: (map['periodo'] as String?) ?? 'Diario',
      porcentajeReal: pctReal,
      porcentajePlaneado: (map['porcentajePlaneado'] as num?)?.toDouble() ?? 0.0,
      descripcion: (map['descripcion'] as String?) ?? '',
      reportadoPor: (map['reportadoPor'] as String?) ?? 'Administrador',
      fotoBase64: map['fotoBase64'] as String?,
      estado: resolvedEstado,
      fecha: parsedFecha,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'obraId': obraId,
      'titulo': titulo,
      'fasePlaneacion': fasePlaneacion,
      'periodo': periodo,
      'porcentajeReal': porcentajeReal,
      'porcentajePlaneado': porcentajePlaneado,
      'descripcion': descripcion,
      'reportadoPor': reportadoPor,
      'estado': estado,
      'fotoBase64': ?fotoBase64,
      'fecha': fecha.toIso8601String(),
    };
  }
}
