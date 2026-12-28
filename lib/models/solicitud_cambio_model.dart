import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a change request submitted by a Supervisor that requires
/// Administrator authorization before being applied to `obras` or `empleados`.
class SolicitudCambioModel {
  static const String tipoObraConfig = 'OBRA_CONFIG';
  static const String tipoEmpleadoCrear = 'EMPLEADO_CREAR';
  static const String tipoEmpleadoEditar = 'EMPLEADO_EDITAR';
  static const String tipoEmpleadoBiometria = 'EMPLEADO_BIOMETRIA';

  static const String estadoPendiente = 'PENDIENTE';
  static const String estadoAprobada = 'APROBADA';
  static const String estadoRechazada = 'RECHAZADA';

  final String id;
  final String tipo;
  final String obraId;
  final String targetId;
  final String resumen;
  final Map<String, dynamic> datosAnteriores;
  final Map<String, dynamic> datosPropuestos;
  final String solicitadoPor;
  final String estado;
  final DateTime fechaSolicitud;
  final String? resueltoPor;
  final String? notaAdmin;
  final DateTime? fechaResolucion;

  const SolicitudCambioModel({
    required this.id,
    required this.tipo,
    required this.obraId,
    required this.targetId,
    required this.resumen,
    required this.datosAnteriores,
    required this.datosPropuestos,
    required this.solicitadoPor,
    this.estado = estadoPendiente,
    required this.fechaSolicitud,
    this.resueltoPor,
    this.notaAdmin,
    this.fechaResolucion,
  });

  bool get isPendiente => estado == estadoPendiente;
  bool get isAprobada => estado == estadoAprobada;
  bool get isRechazada => estado == estadoRechazada;

  String get tipoLabel {
    switch (tipo) {
      case tipoObraConfig:
        return 'Obra y horario';
      case tipoEmpleadoCrear:
        return 'Alta de trabajador';
      case tipoEmpleadoEditar:
        return 'Edición de trabajador';
      case tipoEmpleadoBiometria:
        return 'Biometría facial';
      default:
        return 'Cambio solicitado';
    }
  }

  SolicitudCambioModel copyWith({
    String? id,
    String? tipo,
    String? obraId,
    String? targetId,
    String? resumen,
    Map<String, dynamic>? datosAnteriores,
    Map<String, dynamic>? datosPropuestos,
    String? solicitadoPor,
    String? estado,
    DateTime? fechaSolicitud,
    String? resueltoPor,
    String? notaAdmin,
    DateTime? fechaResolucion,
  }) {
    return SolicitudCambioModel(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      obraId: obraId ?? this.obraId,
      targetId: targetId ?? this.targetId,
      resumen: resumen ?? this.resumen,
      datosAnteriores: datosAnteriores ?? this.datosAnteriores,
      datosPropuestos: datosPropuestos ?? this.datosPropuestos,
      solicitadoPor: solicitadoPor ?? this.solicitadoPor,
      estado: estado ?? this.estado,
      fechaSolicitud: fechaSolicitud ?? this.fechaSolicitud,
      resueltoPor: resueltoPor ?? this.resueltoPor,
      notaAdmin: notaAdmin ?? this.notaAdmin,
      fechaResolucion: fechaResolucion ?? this.fechaResolucion,
    );
  }

  factory SolicitudCambioModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic raw, DateTime fallback) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      if (raw is String) return DateTime.tryParse(raw) ?? fallback;
      return fallback;
    }

    Map<String, dynamic> parseMap(dynamic raw) {
      if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), v));
      }
      return <String, dynamic>{};
    }

    return SolicitudCambioModel(
      id: id,
      tipo: (map['tipo'] ?? tipoObraConfig).toString(),
      obraId: (map['obraId'] ?? 'obra_01').toString(),
      targetId: (map['targetId'] ?? '').toString(),
      resumen: (map['resumen'] ?? '').toString(),
      datosAnteriores: parseMap(map['datosAnteriores']),
      datosPropuestos: parseMap(map['datosPropuestos']),
      solicitadoPor: (map['solicitadoPor'] ?? 'Supervisor').toString(),
      estado: (map['estado'] ?? estadoPendiente).toString(),
      fechaSolicitud: parseDate(map['fechaSolicitud'], DateTime.now()),
      resueltoPor: map['resueltoPor']?.toString(),
      notaAdmin: map['notaAdmin']?.toString(),
      fechaResolucion: map['fechaResolucion'] != null
          ? parseDate(map['fechaResolucion'], DateTime.now())
          : null,
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'tipo': tipo,
      'obraId': obraId,
      'targetId': targetId,
      'resumen': resumen,
      'datosAnteriores': datosAnteriores,
      'datosPropuestos': datosPropuestos,
      'solicitadoPor': solicitadoPor,
      'estado': estado,
      'fechaSolicitud': Timestamp.fromDate(fechaSolicitud),
      if (resueltoPor != null) 'resueltoPor': resueltoPor,
      if (notaAdmin != null) 'notaAdmin': notaAdmin,
      if (fechaResolucion != null)
        'fechaResolucion': Timestamp.fromDate(fechaResolucion!),
    };
  }
}
