class TurnoCatalogoModel {
  final String id;
  final String nombre;
  final String dias;
  final String horaEntrada; // HH:mm
  final String horaSalida; // HH:mm

  const TurnoCatalogoModel({
    required this.id,
    required this.nombre,
    required this.dias,
    required this.horaEntrada,
    required this.horaSalida,
  });

  String get etiqueta => '$nombre · $dias $horaEntrada–$horaSalida';

  factory TurnoCatalogoModel.fromMap(Map<String, dynamic> map) {
    return TurnoCatalogoModel(
      id: (map['id'] as String?)?.trim().isNotEmpty == true
          ? (map['id'] as String).trim()
          : 'turno_${DateTime.now().millisecondsSinceEpoch}',
      nombre: (map['nombre'] as String?)?.trim().isNotEmpty == true
          ? (map['nombre'] as String).trim()
          : 'Turno estándar',
      dias: (map['dias'] as String?)?.trim().isNotEmpty == true
          ? (map['dias'] as String).trim()
          : 'Lunes a Sábado',
      horaEntrada: (map['horaEntrada'] as String?)?.trim().isNotEmpty == true
          ? (map['horaEntrada'] as String).trim()
          : '08:00',
      horaSalida: (map['horaSalida'] as String?)?.trim().isNotEmpty == true
          ? (map['horaSalida'] as String).trim()
          : '17:00',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'dias': dias,
        'horaEntrada': horaEntrada,
        'horaSalida': horaSalida,
      };

  TurnoCatalogoModel copyWith({
    String? id,
    String? nombre,
    String? dias,
    String? horaEntrada,
    String? horaSalida,
  }) {
    return TurnoCatalogoModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      dias: dias ?? this.dias,
      horaEntrada: horaEntrada ?? this.horaEntrada,
      horaSalida: horaSalida ?? this.horaSalida,
    );
  }
}

class CatalogosOperacionModel {
  final List<String> puestos;
  final List<String> cuadrillas;
  final List<TurnoCatalogoModel> turnos;

  const CatalogosOperacionModel({
    required this.puestos,
    required this.cuadrillas,
    required this.turnos,
  });

  static const CatalogosOperacionModel defaults = CatalogosOperacionModel(
    puestos: [
      'Residente de Obra',
      'Maestro Albañil',
      'Oficial Albañil',
      'Ayudante General',
      'Fierrero',
      'Carpintero de Obra Negra',
      'Electricista',
      'Plomero',
      'Operador de Maquinaria',
    ],
    cuadrillas: [
      'Cuadrilla A',
      'Cuadrilla B',
      'Cuadrilla C',
      'Instalaciones',
    ],
    turnos: [
      TurnoCatalogoModel(
        id: 'turno_matutino',
        nombre: 'Matutino',
        dias: 'Lunes a Sábado',
        horaEntrada: '08:00',
        horaSalida: '17:00',
      ),
      TurnoCatalogoModel(
        id: 'turno_temprano',
        nombre: 'Obra Temprano',
        dias: 'Lunes a Sábado',
        horaEntrada: '07:00',
        horaSalida: '16:00',
      ),
      TurnoCatalogoModel(
        id: 'turno_vespertino',
        nombre: 'Vespertino',
        dias: 'Lunes a Sábado',
        horaEntrada: '13:00',
        horaSalida: '21:00',
      ),
      TurnoCatalogoModel(
        id: 'turno_admin',
        nombre: 'Administrativo',
        dias: 'Lunes a Viernes',
        horaEntrada: '09:00',
        horaSalida: '18:30',
      ),
    ],
  );

  List<String> get turnoEtiquetas => turnos.map((t) => t.etiqueta).toList();

  TurnoCatalogoModel? findTurnoByHorario(
    String horaEntrada,
    String horaSalida,
  ) {
    for (final t in turnos) {
      if (t.horaEntrada == horaEntrada && t.horaSalida == horaSalida) {
        return t;
      }
    }
    return null;
  }

  /// Ensures a legacy value stored in an old employee document never breaks a dropdown.
  List<String> opcionesConActual(List<String> base, String? current) {
    final clean = base.where((s) => s.trim().isNotEmpty).toList();
    if (current != null &&
        current.trim().isNotEmpty &&
        !clean.contains(current.trim())) {
      return [current.trim(), ...clean];
    }
    return clean;
  }

  factory CatalogosOperacionModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return defaults;
    final rawPuestos = (map['puestos'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];
    final rawCuadrillas = (map['cuadrillas'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];
    final rawTurnos = (map['turnos'] as List<dynamic>?)
            ?.whereType<Map<dynamic, dynamic>>()
            .map(
              (m) => TurnoCatalogoModel.fromMap(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList() ??
        [];

    return CatalogosOperacionModel(
      puestos: rawPuestos.isEmpty ? defaults.puestos : rawPuestos,
      cuadrillas: rawCuadrillas.isEmpty ? defaults.cuadrillas : rawCuadrillas,
      turnos: rawTurnos.isEmpty ? defaults.turnos : rawTurnos,
    );
  }

  Map<String, dynamic> toMap({String? actualizadoPor}) => {
        'puestos': puestos,
        'cuadrillas': cuadrillas,
        'turnos': turnos.map((t) => t.toMap()).toList(),
        'actualizadoEn': DateTime.now().toIso8601String(),
        'actualizadoPor': ?actualizadoPor,
      };

  CatalogosOperacionModel copyWith({
    List<String>? puestos,
    List<String>? cuadrillas,
    List<TurnoCatalogoModel>? turnos,
  }) {
    return CatalogosOperacionModel(
      puestos: puestos ?? this.puestos,
      cuadrillas: cuadrillas ?? this.cuadrillas,
      turnos: turnos ?? this.turnos,
    );
  }
}
