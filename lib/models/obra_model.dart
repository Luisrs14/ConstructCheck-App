class ObraModel {
  final String id;
  final String nombre;
  final double latitud;
  final double longitud;
  final double radioMetros;
  final String horaEntrada;
  final String horaSalida;

  const ObraModel({
    required this.id,
    required this.nombre,
    required this.latitud,
    required this.longitud,
    required this.radioMetros,
    required this.horaEntrada,
    required this.horaSalida,
  });

  static const ObraModel defaultObra = ObraModel(
    id: 'obra_01',
    nombre: 'Residencial El Marqués',
    latitud: 20.5881,
    longitud: -100.3899,
    radioMetros: 100.0,
    horaEntrada: '08:00',
    horaSalida: '17:00',
  );

  factory ObraModel.fromMap(String id, Map<String, dynamic> map) {
    return ObraModel(
      id: id,
      nombre: (map['nombre'] as String?) ?? 'Obra sin nombre',
      latitud: ((map['latitud'] as num?) ?? 20.5881).toDouble(),
      longitud: ((map['longitud'] as num?) ?? -100.3899).toDouble(),
      radioMetros: ((map['radioMetros'] as num?) ?? 100).toDouble(),
      horaEntrada: (map['horaEntrada'] as String?) ?? '08:00',
      horaSalida: (map['horaSalida'] as String?) ?? '17:00',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'latitud': latitud,
      'longitud': longitud,
      'radioMetros': radioMetros,
      'horaEntrada': horaEntrada,
      'horaSalida': horaSalida,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      ...toMap(),
    };
  }

  factory ObraModel.fromJson(Map<String, dynamic> json) {
    return ObraModel.fromMap(
      (json['id'] as String?) ?? 'obra_01',
      json,
    );
  }

  ObraModel copyWith({
    String? id,
    String? nombre,
    double? latitud,
    double? longitud,
    double? radioMetros,
    String? horaEntrada,
    String? horaSalida,
  }) {
    return ObraModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      radioMetros: radioMetros ?? this.radioMetros,
      horaEntrada: horaEntrada ?? this.horaEntrada,
      horaSalida: horaSalida ?? this.horaSalida,
    );
  }
}
