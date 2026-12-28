class AlertaAdminModel {
  final String id;
  final String tipo; // COMBUSTIBLE_ANOMALO | KILOMETRAJE_ANOMALO | ACTIVO_FALLA | GENERAL
  final String titulo;
  final String mensaje;
  final String severidad; // alta | media | baja
  final String? activoId;
  final String? activoNombre;
  final String? empleadoId;
  final String? empleadoNombre;
  final String? obraId;
  final bool leida;
  final DateTime fecha;
  final String? resueltaPor;
  final DateTime? fechaResolucion;

  const AlertaAdminModel({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    this.severidad = 'alta',
    this.activoId,
    this.activoNombre,
    this.empleadoId,
    this.empleadoNombre,
    this.obraId,
    this.leida = false,
    required this.fecha,
    this.resueltaPor,
    this.fechaResolucion,
  });

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw.runtimeType.toString() == 'Timestamp') {
      return (raw as dynamic).toDate() as DateTime?;
    }
    return null;
  }

  factory AlertaAdminModel.fromMap(String id, Map<String, dynamic> map) {
    return AlertaAdminModel(
      id: id,
      tipo: (map['tipo'] as String?) ?? 'COMBUSTIBLE_ANOMALO',
      titulo: (map['titulo'] as String?) ?? 'Alerta operativa',
      mensaje: (map['mensaje'] as String?) ?? '',
      severidad: (map['severidad'] as String?) ?? 'alta',
      activoId: map['activoId'] as String?,
      activoNombre: map['activoNombre'] as String?,
      empleadoId: map['empleadoId'] as String?,
      empleadoNombre: map['empleadoNombre'] as String?,
      obraId: map['obraId'] as String?,
      leida: (map['leida'] as bool?) ?? false,
      fecha: _parseDate(map['fecha']) ?? DateTime.now(),
      resueltaPor: map['resueltaPor'] as String?,
      fechaResolucion: _parseDate(map['fechaResolucion']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tipo': tipo,
      'titulo': titulo,
      'mensaje': mensaje,
      'severidad': severidad,
      'activoId': ?activoId,
      'activoNombre': ?activoNombre,
      'empleadoId': ?empleadoId,
      'empleadoNombre': ?empleadoNombre,
      'obraId': ?obraId,
      'leida': leida,
      'fecha': fecha.toIso8601String(),
      'resueltaPor': ?resueltaPor,
      'fechaResolucion': ?fechaResolucion?.toIso8601String(),
    };
  }

  AlertaAdminModel copyWith({
    String? id,
    bool? leida,
    String? resueltaPor,
    DateTime? fechaResolucion,
  }) {
    return AlertaAdminModel(
      id: id ?? this.id,
      tipo: tipo,
      titulo: titulo,
      mensaje: mensaje,
      severidad: severidad,
      activoId: activoId,
      activoNombre: activoNombre,
      empleadoId: empleadoId,
      empleadoNombre: empleadoNombre,
      obraId: obraId,
      leida: leida ?? this.leida,
      fecha: fecha,
      resueltaPor: resueltaPor ?? this.resueltaPor,
      fechaResolucion: fechaResolucion ?? this.fechaResolucion,
    );
  }
}
