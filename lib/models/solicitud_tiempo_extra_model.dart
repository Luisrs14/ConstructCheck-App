import 'package:cloud_firestore/cloud_firestore.dart';

/// Solicitud / detección automática de Tiempo Extra con flujo:
/// `PENDIENTE_SUPERVISOR` -> (Supervisor comenta) -> `PENDIENTE_ADMIN` -> `APROBADO` | `RECHAZADO`.
class SolicitudTiempoExtraModel {
  final String id;
  final String empleadoId;
  final String empleadoNombre;
  final String obraId;
  final String fechaClave; // YYYY-MM-DD
  final double horasExtra;
  final String origen; // EXPLICITO | DETECTADO_SALIDA_TARDIA
  final String estado; // PENDIENTE_SUPERVISOR | PENDIENTE_ADMIN | APROBADO | RECHAZADO
  final String? comentarioSupervisor;
  final String? comentarioAdmin;
  final String? destinatarioComentarioAdmin; // SUPERVISOR | TRABAJADOR
  final String? revisadoPorSupervisor;
  final String? resueltoPorAdmin;
  final String? horaSalidaEsperada;
  final String? horaSalidaReal;
  final String? asistenciaId;
  final DateTime creadoEn;
  final DateTime actualizadoEn;

  const SolicitudTiempoExtraModel({
    required this.id,
    required this.empleadoId,
    required this.empleadoNombre,
    required this.obraId,
    required this.fechaClave,
    required this.horasExtra,
    required this.origen,
    this.estado = 'PENDIENTE_SUPERVISOR',
    this.comentarioSupervisor,
    this.comentarioAdmin,
    this.destinatarioComentarioAdmin,
    this.revisadoPorSupervisor,
    this.resueltoPorAdmin,
    this.horaSalidaEsperada,
    this.horaSalidaReal,
    this.asistenciaId,
    required this.creadoEn,
    required this.actualizadoEn,
  });

  bool get esAprobado => estado == 'APROBADO';
  bool get esRechazado => estado == 'RECHAZADO';
  bool get pendienteSupervisor => estado == 'PENDIENTE_SUPERVISOR';
  bool get pendienteAdmin => estado == 'PENDIENTE_ADMIN';

  static DateTime _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  factory SolicitudTiempoExtraModel.fromMap(String id, Map<String, dynamic> map) {
    return SolicitudTiempoExtraModel(
      id: id,
      empleadoId: (map['empleadoId'] as String?) ?? '',
      empleadoNombre: (map['empleadoNombre'] as String?) ?? 'Trabajador',
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      fechaClave: (map['fechaClave'] as String?) ?? '',
      horasExtra: ((map['horasExtra'] as num?) ?? 0).toDouble(),
      origen: (map['origen'] as String?) ?? 'DETECTADO_SALIDA_TARDIA',
      estado: (map['estado'] as String?) ?? 'PENDIENTE_SUPERVISOR',
      comentarioSupervisor: map['comentarioSupervisor'] as String?,
      comentarioAdmin: map['comentarioAdmin'] as String?,
      destinatarioComentarioAdmin:
          map['destinatarioComentarioAdmin'] as String?,
      revisadoPorSupervisor: map['revisadoPorSupervisor'] as String?,
      resueltoPorAdmin: map['resueltoPorAdmin'] as String?,
      horaSalidaEsperada: map['horaSalidaEsperada'] as String?,
      horaSalidaReal: map['horaSalidaReal'] as String?,
      asistenciaId: map['asistenciaId'] as String?,
      creadoEn: _parseDate(map['creadoEn']),
      actualizadoEn: _parseDate(map['actualizadoEn']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'empleadoId': empleadoId,
      'empleadoNombre': empleadoNombre,
      'obraId': obraId,
      'fechaClave': fechaClave,
      'horasExtra': double.parse(horasExtra.toStringAsFixed(2)),
      'origen': origen,
      'estado': estado,
      'comentarioSupervisor': ?comentarioSupervisor,
      'comentarioAdmin': ?comentarioAdmin,
      'destinatarioComentarioAdmin': ?destinatarioComentarioAdmin,
      'revisadoPorSupervisor': ?revisadoPorSupervisor,
      'resueltoPorAdmin': ?resueltoPorAdmin,
      'horaSalidaEsperada': ?horaSalidaEsperada,
      'horaSalidaReal': ?horaSalidaReal,
      'asistenciaId': ?asistenciaId,
      'creadoEn': Timestamp.fromDate(creadoEn),
      'actualizadoEn': Timestamp.fromDate(actualizadoEn),
    };
  }
}
