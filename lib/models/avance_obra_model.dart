class AvanceObraModel {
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
    required this.fecha,
  });

  factory AvanceObraModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parsedFecha = DateTime.now();
    final raw = map['fecha'];
    if (raw is String) {
      parsedFecha = DateTime.tryParse(raw) ?? DateTime.now();
    } else if (raw != null && raw.runtimeType.toString() == 'Timestamp') {
      parsedFecha = (raw as dynamic).toDate() as DateTime;
    }

    return AvanceObraModel(
      id: id,
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      titulo: (map['titulo'] as String?) ?? 'Avance de obra',
      fasePlaneacion: (map['fasePlaneacion'] as String?) ?? 'Obra Negra',
      periodo: (map['periodo'] as String?) ?? 'Diario',
      porcentajeReal: (map['porcentajeReal'] as num?)?.toDouble() ?? 0.0,
      porcentajePlaneado: (map['porcentajePlaneado'] as num?)?.toDouble() ?? 0.0,
      descripcion: (map['descripcion'] as String?) ?? '',
      reportadoPor: (map['reportadoPor'] as String?) ?? 'Administrador',
      fotoBase64: map['fotoBase64'] as String?,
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
      'fotoBase64': ?fotoBase64,
      'fecha': fecha.toIso8601String(),
    };
  }
}
