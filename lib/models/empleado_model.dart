class EmpleadoModel {
  final String id;
  final String nombre;
  final String puesto;
  final String cuadrilla;
  final String obraId;
  final bool activo;
  final bool perfilFacialRegistrado;
  final String? fotoBase64;
  final List<double>? faceDescriptor;
  final DateTime? fechaAlta;

  const EmpleadoModel({
    required this.id,
    required this.nombre,
    required this.puesto,
    required this.cuadrilla,
    required this.obraId,
    this.activo = true,
    this.perfilFacialRegistrado = true,
    this.fotoBase64,
    this.faceDescriptor,
    this.fechaAlta,
  });

  bool get hasFaceDescriptor =>
      faceDescriptor != null && faceDescriptor!.isNotEmpty;

  String get iniciales {
    final parts = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'TR';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory EmpleadoModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime? parsedFecha;
    final rawFecha = map['fechaAlta'];
    if (rawFecha is DateTime) {
      parsedFecha = rawFecha;
    } else if (rawFecha is String) {
      parsedFecha = DateTime.tryParse(rawFecha);
    } else if (rawFecha != null &&
        rawFecha.runtimeType.toString() == 'Timestamp') {
      parsedFecha = (rawFecha as dynamic).toDate() as DateTime?;
    }

    List<double>? parsedDescriptor;
    final rawDescriptor = map['faceDescriptor'];
    if (rawDescriptor is List) {
      parsedDescriptor = rawDescriptor
          .whereType<num>()
          .map((n) => n.toDouble())
          .toList(growable: false);
      if (parsedDescriptor.isEmpty) parsedDescriptor = null;
    }

    return EmpleadoModel(
      id: id,
      nombre: (map['nombre'] as String?) ?? 'Sin nombre',
      puesto: (map['puesto'] as String?) ?? 'Operario',
      cuadrilla: (map['cuadrilla'] as String?) ?? 'General',
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      activo: (map['activo'] as bool?) ?? true,
      perfilFacialRegistrado: (map['perfilFacialRegistrado'] as bool?) ?? true,
      fotoBase64: map['fotoBase64'] as String?,
      faceDescriptor: parsedDescriptor,
      fechaAlta: parsedFecha,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'puesto': puesto,
      'cuadrilla': cuadrilla,
      'obraId': obraId,
      'activo': activo,
      'perfilFacialRegistrado': perfilFacialRegistrado,
      if (fotoBase64 != null) 'fotoBase64': fotoBase64,
      if (faceDescriptor != null) 'faceDescriptor': faceDescriptor,
      'fechaAlta': (fechaAlta ?? DateTime.now()).toIso8601String(),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      ...toMap(),
    };
  }

  factory EmpleadoModel.fromJson(Map<String, dynamic> json) {
    return EmpleadoModel.fromMap(
      (json['id'] as String?) ?? '',
      json,
    );
  }

  EmpleadoModel copyWith({
    String? id,
    String? nombre,
    String? puesto,
    String? cuadrilla,
    String? obraId,
    bool? activo,
    bool? perfilFacialRegistrado,
    String? fotoBase64,
    List<double>? faceDescriptor,
    DateTime? fechaAlta,
  }) {
    return EmpleadoModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      puesto: puesto ?? this.puesto,
      cuadrilla: cuadrilla ?? this.cuadrilla,
      obraId: obraId ?? this.obraId,
      activo: activo ?? this.activo,
      perfilFacialRegistrado:
          perfilFacialRegistrado ?? this.perfilFacialRegistrado,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      faceDescriptor: faceDescriptor ?? this.faceDescriptor,
      fechaAlta: fechaAlta ?? this.fechaAlta,
    );
  }
}
