import 'package:cloud_firestore/cloud_firestore.dart';

/// Comentarios y estado de descarte por eventualidad de Check-In / Check-Out
/// sincronizados entre Supervisor y Administrador (`eventualidades_notas/{notaId}`).
class EventualidadNotaModel {
  final String eventualidadId;
  final String? empleadoId;
  final String? empleadoNombre;
  final String? obraId;
  final String? tipo;
  final String? fechaIso;
  final String? comentarioSupervisor;
  final String? comentarioAdmin;
  final bool descartada;
  final String? actualizadoPor;
  final DateTime actualizadoEn;

  const EventualidadNotaModel({
    required this.eventualidadId,
    this.empleadoId,
    this.empleadoNombre,
    this.obraId,
    this.tipo,
    this.fechaIso,
    this.comentarioSupervisor,
    this.comentarioAdmin,
    this.descartada = false,
    this.actualizadoPor,
    required this.actualizadoEn,
  });

  factory EventualidadNotaModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    return EventualidadNotaModel(
      eventualidadId: (map['eventualidadId'] as String?) ?? id,
      empleadoId: map['empleadoId'] as String?,
      empleadoNombre: map['empleadoNombre'] as String?,
      obraId: map['obraId'] as String?,
      tipo: map['tipo'] as String?,
      fechaIso: map['fechaIso'] as String?,
      comentarioSupervisor: map['comentarioSupervisor'] as String?,
      comentarioAdmin: map['comentarioAdmin'] as String?,
      descartada: (map['descartada'] as bool?) ?? false,
      actualizadoPor: map['actualizadoPor'] as String?,
      actualizadoEn: parseDate(map['actualizadoEn']),
    );
  }

  Map<String, dynamic> toMap({bool forSupervisorOnly = false}) {
    return {
      'eventualidadId': eventualidadId,
      'empleadoId': ?empleadoId,
      'empleadoNombre': ?empleadoNombre,
      'obraId': ?obraId,
      'tipo': ?tipo,
      'fechaIso': ?fechaIso,
      'comentarioSupervisor': ?comentarioSupervisor,
      if (!forSupervisorOnly) 'comentarioAdmin': ?comentarioAdmin,
      if (!forSupervisorOnly) 'descartada': descartada,
      'actualizadoPor': ?actualizadoPor,
      'actualizadoEn': Timestamp.fromDate(actualizadoEn),
    };
  }
}
