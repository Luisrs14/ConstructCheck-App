import '../services/face_detection_service.dart';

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
  final List<List<double>>? faceTemplates;
  final bool huellaVinculada;
  final String? huellaDeviceId;
  final String? huellaTokenHash;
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
    this.faceTemplates,
    this.huellaVinculada = false,
    this.huellaDeviceId,
    this.huellaTokenHash,
    this.fechaAlta,
  });

  /// Returns all valid v2 structural templates (length == 128).
  List<List<double>> get validV2Templates {
    final list = <List<double>>[];
    if (faceTemplates != null) {
      for (final t in faceTemplates!) {
        if (t.length == FaceDetectionService.descriptorLength) {
          list.add(t);
        }
      }
    }
    if (list.isEmpty &&
        faceDescriptor != null &&
        faceDescriptor!.length == FaceDetectionService.descriptorLength) {
      list.add(faceDescriptor!);
    }
    return list;
  }

  bool get hasFaceDescriptor =>
      validV2Templates.isNotEmpty ||
      (faceDescriptor != null && faceDescriptor!.isNotEmpty);

  int get enrolledTemplateCount => validV2Templates.length;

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

    // Stored as Firestore-safe Map<String, List<double>> (Firestore forbids nested arrays)
    List<List<double>>? parsedTemplates;
    final rawTemplates = map['faceTemplatesMap'];
    if (rawTemplates is Map) {
      final templates = <List<double>>[];
      for (final value in rawTemplates.values) {
        if (value is List) {
          final vec = value
              .whereType<num>()
              .map((n) => n.toDouble())
              .toList(growable: false);
          if (vec.isNotEmpty) templates.add(vec);
        }
      }
      if (templates.isNotEmpty) parsedTemplates = templates;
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
      faceTemplates: parsedTemplates,
      huellaVinculada: (map['huellaVinculada'] as bool?) ?? false,
      huellaDeviceId: map['huellaDeviceId'] as String?,
      huellaTokenHash: map['huellaTokenHash'] as String?,
      fechaAlta: parsedFecha,
    );
  }

  Map<String, dynamic> toMap() {
    Map<String, List<double>>? templatesMap;
    if (faceTemplates != null && faceTemplates!.isNotEmpty) {
      templatesMap = {
        for (int i = 0; i < faceTemplates!.length; i++) 't$i': faceTemplates![i],
      };
    }

    return {
      'nombre': nombre,
      'puesto': puesto,
      'cuadrilla': cuadrilla,
      'obraId': obraId,
      'activo': activo,
      'perfilFacialRegistrado': perfilFacialRegistrado,
      if (fotoBase64 != null) 'fotoBase64': fotoBase64,
      if (faceDescriptor != null) 'faceDescriptor': faceDescriptor,
      'faceTemplatesMap': ?templatesMap,
      'huellaVinculada': huellaVinculada,
      'huellaDeviceId': ?huellaDeviceId,
      'huellaTokenHash': ?huellaTokenHash,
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
    List<List<double>>? faceTemplates,
    bool? huellaVinculada,
    String? huellaDeviceId,
    String? huellaTokenHash,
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
      faceTemplates: faceTemplates ?? this.faceTemplates,
      huellaVinculada: huellaVinculada ?? this.huellaVinculada,
      huellaDeviceId: huellaDeviceId ?? this.huellaDeviceId,
      huellaTokenHash: huellaTokenHash ?? this.huellaTokenHash,
      fechaAlta: fechaAlta ?? this.fechaAlta,
    );
  }
}
