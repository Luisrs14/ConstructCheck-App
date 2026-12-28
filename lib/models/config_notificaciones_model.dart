class ConfigNotificacionesModel {
  final String frecuencia; // INMEDIATA | DIARIA | SEMANAL | DESACTIVADA
  final String horaResumen; // HH:mm
  final String diaResumenSemanal; // Viernes | Sábado | Lunes
  final bool incluirRetardos;
  final bool incluirFaltasSalida;
  final bool incluirAuditorias60s;
  final bool incluirAnomaliasCombustible;
  final bool pushHabilitado;

  const ConfigNotificacionesModel({
    this.frecuencia = 'DIARIA',
    this.horaResumen = '19:00',
    this.diaResumenSemanal = 'Viernes',
    this.incluirRetardos = true,
    this.incluirFaltasSalida = true,
    this.incluirAuditorias60s = true,
    this.incluirAnomaliasCombustible = true,
    this.pushHabilitado = true,
  });

  static const ConfigNotificacionesModel defaults = ConfigNotificacionesModel();

  factory ConfigNotificacionesModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return defaults;
    final rawFreq = (map['frecuencia'] as String?) ?? 'DIARIA';
    const valid = {'INMEDIATA', 'DIARIA', 'SEMANAL', 'DESACTIVADA'};
    return ConfigNotificacionesModel(
      frecuencia: valid.contains(rawFreq) ? rawFreq : 'DIARIA',
      horaResumen: (map['horaResumen'] as String?) ?? '19:00',
      diaResumenSemanal: (map['diaResumenSemanal'] as String?) ?? 'Viernes',
      incluirRetardos: (map['incluirRetardos'] as bool?) ?? true,
      incluirFaltasSalida: (map['incluirFaltasSalida'] as bool?) ?? true,
      incluirAuditorias60s: (map['incluirAuditorias60s'] as bool?) ?? true,
      incluirAnomaliasCombustible:
          (map['incluirAnomaliasCombustible'] as bool?) ?? true,
      pushHabilitado: (map['pushHabilitado'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toMap({String? actualizadoPor}) {
    return {
      'frecuencia': frecuencia,
      'horaResumen': horaResumen,
      'diaResumenSemanal': diaResumenSemanal,
      'incluirRetardos': incluirRetardos,
      'incluirFaltasSalida': incluirFaltasSalida,
      'incluirAuditorias60s': incluirAuditorias60s,
      'incluirAnomaliasCombustible': incluirAnomaliasCombustible,
      'pushHabilitado': pushHabilitado,
      'actualizadoEn': DateTime.now().toIso8601String(),
      'actualizadoPor': ?actualizadoPor,
    };
  }

  ConfigNotificacionesModel copyWith({
    String? frecuencia,
    String? horaResumen,
    String? diaResumenSemanal,
    bool? incluirRetardos,
    bool? incluirFaltasSalida,
    bool? incluirAuditorias60s,
    bool? incluirAnomaliasCombustible,
    bool? pushHabilitado,
  }) {
    return ConfigNotificacionesModel(
      frecuencia: frecuencia ?? this.frecuencia,
      horaResumen: horaResumen ?? this.horaResumen,
      diaResumenSemanal: diaResumenSemanal ?? this.diaResumenSemanal,
      incluirRetardos: incluirRetardos ?? this.incluirRetardos,
      incluirFaltasSalida: incluirFaltasSalida ?? this.incluirFaltasSalida,
      incluirAuditorias60s: incluirAuditorias60s ?? this.incluirAuditorias60s,
      incluirAnomaliasCombustible:
          incluirAnomaliasCombustible ?? this.incluirAnomaliasCombustible,
      pushHabilitado: pushHabilitado ?? this.pushHabilitado,
    );
  }
}
