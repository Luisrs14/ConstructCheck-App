class BitacoraActivo {
  final String id;
  final String tipo; // Kilometraje | Falla | Refacción | Mantenimiento
  final String descripcion;
  final double? kilometraje;
  final double? costo;
  final String fechaIso;

  const BitacoraActivo({
    required this.id,
    required this.tipo,
    required this.descripcion,
    this.kilometraje,
    this.costo,
    required this.fechaIso,
  });

  factory BitacoraActivo.fromMap(Map<String, dynamic> map) {
    return BitacoraActivo(
      id: (map['id'] as String?) ?? '',
      tipo: (map['tipo'] as String?) ?? 'Mantenimiento',
      descripcion: (map['descripcion'] as String?) ?? '',
      kilometraje: (map['kilometraje'] as num?)?.toDouble(),
      costo: (map['costo'] as num?)?.toDouble(),
      fechaIso: (map['fechaIso'] as String?) ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tipo': tipo,
      'descripcion': descripcion,
      'kilometraje': ?kilometraje,
      'costo': ?costo,
      'fechaIso': fechaIso,
    };
  }
}

class ActivoModel {
  final String id;
  final String nombre;
  final String categoria; // Camioneta | Maquinaria | Herramienta
  final String placasSerie;
  final String obraId;
  final String? responsableId;
  final String? responsableNombre;
  final double kilometrajeActual;
  final String estado; // Operativo | En Mantenimiento | Con Falla
  final String? fallasActuales;
  final String? refaccionesPendientes;
  final String? fotoBase64;
  final List<BitacoraActivo> historial;
  final DateTime actualizadoEn;

  const ActivoModel({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.placasSerie,
    required this.obraId,
    this.responsableId,
    this.responsableNombre,
    this.kilometrajeActual = 0,
    this.estado = 'Operativo',
    this.fallasActuales,
    this.refaccionesPendientes,
    this.fotoBase64,
    this.historial = const [],
    required this.actualizadoEn,
  });

  factory ActivoModel.fromMap(String id, Map<String, dynamic> map) {
    final rawHist = map['historial'];
    final hist = <BitacoraActivo>[];
    if (rawHist is List) {
      for (final item in rawHist) {
        if (item is Map) {
          hist.add(BitacoraActivo.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ActivoModel(
      id: id,
      nombre: (map['nombre'] as String?) ?? 'Sin nombre',
      categoria: (map['categoria'] as String?) ?? 'Camioneta',
      placasSerie: (map['placasSerie'] as String?) ?? '',
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      responsableId: map['responsableId'] as String?,
      responsableNombre: map['responsableNombre'] as String?,
      kilometrajeActual: (map['kilometrajeActual'] as num?)?.toDouble() ?? 0,
      estado: (map['estado'] as String?) ?? 'Operativo',
      fallasActuales: map['fallasActuales'] as String?,
      refaccionesPendientes: map['refaccionesPendientes'] as String?,
      fotoBase64: map['fotoBase64'] as String?,
      historial: hist,
      actualizadoEn: DateTime.tryParse((map['actualizadoEn'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'categoria': categoria,
      'placasSerie': placasSerie,
      'obraId': obraId,
      'responsableId': ?responsableId,
      'responsableNombre': ?responsableNombre,
      'kilometrajeActual': kilometrajeActual,
      'estado': estado,
      'fallasActuales': ?fallasActuales,
      'refaccionesPendientes': ?refaccionesPendientes,
      'fotoBase64': ?fotoBase64,
      'historial': historial.map((h) => h.toMap()).toList(),
      'actualizadoEn': actualizadoEn.toIso8601String(),
    };
  }

  ActivoModel copyWith({
    String? id,
    String? nombre,
    String? categoria,
    String? placasSerie,
    String? obraId,
    String? responsableId,
    String? responsableNombre,
    double? kilometrajeActual,
    String? estado,
    String? fallasActuales,
    String? refaccionesPendientes,
    String? fotoBase64,
    List<BitacoraActivo>? historial,
    DateTime? actualizadoEn,
  }) {
    return ActivoModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      categoria: categoria ?? this.categoria,
      placasSerie: placasSerie ?? this.placasSerie,
      obraId: obraId ?? this.obraId,
      responsableId: responsableId ?? this.responsableId,
      responsableNombre: responsableNombre ?? this.responsableNombre,
      kilometrajeActual: kilometrajeActual ?? this.kilometrajeActual,
      estado: estado ?? this.estado,
      fallasActuales: fallasActuales ?? this.fallasActuales,
      refaccionesPendientes:
          refaccionesPendientes ?? this.refaccionesPendientes,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      historial: historial ?? this.historial,
      actualizadoEn: actualizadoEn ?? this.actualizadoEn,
    );
  }
}
