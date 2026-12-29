/// Mandatory change-acknowledgment notice emitted whenever an Administrator
/// modifies a site (geofence, schedule, tolerances, name) or a specific worker
/// (role, crew, site, shift, payroll, permissions, device).
///
/// - `OBRA_CAMBIO`: requires acknowledgment from the site's Supervisor.
/// - `EMPLEADO_CAMBIO`: requires acknowledgment from BOTH the affected worker
///   and the site's Supervisor.
class AvisoCambioModel {
  final String id;
  final String tipo; // 'OBRA_CAMBIO' | 'EMPLEADO_CAMBIO'
  final String obraId;
  final String obraNombre;
  final String? empleadoId;
  final String? empleadoNombre;
  final String titulo;
  final List<String> detalles;
  final String creadoPor;
  final DateTime fecha;
  final bool requiereSupervisor;
  final bool requiereTrabajador;
  final bool leidoPorSupervisor;
  final DateTime? fechaLecturaSupervisor;
  final bool leidoPorTrabajador;
  final DateTime? fechaLecturaTrabajador;

  const AvisoCambioModel({
    required this.id,
    required this.tipo,
    required this.obraId,
    required this.obraNombre,
    this.empleadoId,
    this.empleadoNombre,
    required this.titulo,
    required this.detalles,
    this.creadoPor = 'Administrador',
    required this.fecha,
    this.requiereSupervisor = true,
    this.requiereTrabajador = false,
    this.leidoPorSupervisor = false,
    this.fechaLecturaSupervisor,
    this.leidoPorTrabajador = false,
    this.fechaLecturaTrabajador,
  });

  bool get esCambioEmpleado => tipo == 'EMPLEADO_CAMBIO';
  bool get pendienteParaSupervisor =>
      requiereSupervisor && !leidoPorSupervisor;
  bool get pendienteParaTrabajador =>
      requiereTrabajador && !leidoPorTrabajador;

  AvisoCambioModel copyWith({
    bool? leidoPorSupervisor,
    DateTime? fechaLecturaSupervisor,
    bool? leidoPorTrabajador,
    DateTime? fechaLecturaTrabajador,
  }) {
    return AvisoCambioModel(
      id: id,
      tipo: tipo,
      obraId: obraId,
      obraNombre: obraNombre,
      empleadoId: empleadoId,
      empleadoNombre: empleadoNombre,
      titulo: titulo,
      detalles: detalles,
      creadoPor: creadoPor,
      fecha: fecha,
      requiereSupervisor: requiereSupervisor,
      requiereTrabajador: requiereTrabajador,
      leidoPorSupervisor: leidoPorSupervisor ?? this.leidoPorSupervisor,
      fechaLecturaSupervisor:
          fechaLecturaSupervisor ?? this.fechaLecturaSupervisor,
      leidoPorTrabajador: leidoPorTrabajador ?? this.leidoPorTrabajador,
      fechaLecturaTrabajador:
          fechaLecturaTrabajador ?? this.fechaLecturaTrabajador,
    );
  }

  static DateTime? _parseOptionalDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw.runtimeType.toString() == 'Timestamp') {
      return (raw as dynamic).toDate() as DateTime;
    }
    return null;
  }

  factory AvisoCambioModel.fromMap(String id, Map<String, dynamic> map) {
    final rawTipo = (map['tipo'] as String?) ?? 'OBRA_CAMBIO';
    final rawDetalles = map['detalles'];
    final detalles = <String>[];
    if (rawDetalles is List) {
      for (final item in rawDetalles) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) detalles.add(s);
      }
    }
    return AvisoCambioModel(
      id: id,
      tipo: rawTipo == 'EMPLEADO_CAMBIO' ? 'EMPLEADO_CAMBIO' : 'OBRA_CAMBIO',
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      obraNombre: (map['obraNombre'] as String?) ?? 'Obra',
      empleadoId: map['empleadoId'] as String?,
      empleadoNombre: map['empleadoNombre'] as String?,
      titulo: (map['titulo'] as String?) ?? 'Cambios aplicados en obra',
      detalles: detalles,
      creadoPor: (map['creadoPor'] as String?) ?? 'Administrador',
      fecha: _parseOptionalDate(map['fecha']) ?? DateTime.now(),
      requiereSupervisor: (map['requiereSupervisor'] as bool?) ?? true,
      requiereTrabajador:
          (map['requiereTrabajador'] as bool?) ?? (rawTipo == 'EMPLEADO_CAMBIO'),
      leidoPorSupervisor: (map['leidoPorSupervisor'] as bool?) ?? false,
      fechaLecturaSupervisor: _parseOptionalDate(map['fechaLecturaSupervisor']),
      leidoPorTrabajador: (map['leidoPorTrabajador'] as bool?) ?? false,
      fechaLecturaTrabajador: _parseOptionalDate(map['fechaLecturaTrabajador']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tipo': tipo,
      'obraId': obraId,
      'obraNombre': obraNombre,
      'empleadoId': ?empleadoId,
      'empleadoNombre': ?empleadoNombre,
      'titulo': titulo,
      'detalles': detalles,
      'creadoPor': creadoPor,
      'fecha': fecha.toIso8601String(),
      'requiereSupervisor': requiereSupervisor,
      'requiereTrabajador': requiereTrabajador,
      'leidoPorSupervisor': leidoPorSupervisor,
      if (fechaLecturaSupervisor != null)
        'fechaLecturaSupervisor': fechaLecturaSupervisor!.toIso8601String(),
      'leidoPorTrabajador': leidoPorTrabajador,
      if (fechaLecturaTrabajador != null)
        'fechaLecturaTrabajador': fechaLecturaTrabajador!.toIso8601String(),
    };
  }
}
