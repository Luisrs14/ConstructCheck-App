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

class MedicionCombustible {
  final String id;
  final String fechaIso;
  final String? empleadoId;
  final String empleadoNombre;
  final double nivelAnteriorPct;
  final double nivelNuevoPct;
  final double kmAnterior;
  final double kmNuevo;
  final double consumoPorcentaje;
  final double litrosEstimados;
  final bool anomalia;
  final String? motivoAnomalia;

  const MedicionCombustible({
    required this.id,
    required this.fechaIso,
    this.empleadoId,
    required this.empleadoNombre,
    required this.nivelAnteriorPct,
    required this.nivelNuevoPct,
    required this.kmAnterior,
    required this.kmNuevo,
    required this.consumoPorcentaje,
    required this.litrosEstimados,
    required this.anomalia,
    this.motivoAnomalia,
  });

  factory MedicionCombustible.fromMap(Map<String, dynamic> map) {
    return MedicionCombustible(
      id: (map['id'] as String?) ?? '',
      fechaIso: (map['fechaIso'] as String?) ?? DateTime.now().toIso8601String(),
      empleadoId: map['empleadoId'] as String?,
      empleadoNombre: (map['empleadoNombre'] as String?) ?? 'Sin asignar',
      nivelAnteriorPct: (map['nivelAnteriorPct'] as num?)?.toDouble() ?? 100,
      nivelNuevoPct: (map['nivelNuevoPct'] as num?)?.toDouble() ?? 100,
      kmAnterior: (map['kmAnterior'] as num?)?.toDouble() ?? 0,
      kmNuevo: (map['kmNuevo'] as num?)?.toDouble() ?? 0,
      consumoPorcentaje: (map['consumoPorcentaje'] as num?)?.toDouble() ?? 0,
      litrosEstimados: (map['litrosEstimados'] as num?)?.toDouble() ?? 0,
      anomalia: (map['anomalia'] as bool?) ?? false,
      motivoAnomalia: map['motivoAnomalia'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fechaIso': fechaIso,
      'empleadoId': ?empleadoId,
      'empleadoNombre': empleadoNombre,
      'nivelAnteriorPct': nivelAnteriorPct,
      'nivelNuevoPct': nivelNuevoPct,
      'kmAnterior': kmAnterior,
      'kmNuevo': kmNuevo,
      'consumoPorcentaje': consumoPorcentaje,
      'litrosEstimados': litrosEstimados,
      'anomalia': anomalia,
      'motivoAnomalia': ?motivoAnomalia,
    };
  }
}

class EvaluacionConsumoCombustible {
  final double consumoPorcentaje;
  final double deltaKm;
  final double litrosEstimados;
  final double? litrosPor100Km;
  final bool anomalia;
  final String? tipoAlerta; // COMBUSTIBLE_ANOMALO | KILOMETRAJE_ANOMALO
  final String? motivo;

  const EvaluacionConsumoCombustible({
    required this.consumoPorcentaje,
    required this.deltaKm,
    required this.litrosEstimados,
    this.litrosPor100Km,
    required this.anomalia,
    this.tipoAlerta,
    this.motivo,
  });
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

  // Fuel tank & anomaly tracking
  final double nivelTanquePorcentaje; // 0..100
  final double capacidadTanqueLitros;
  final double consumoEsperadoPor100Km;
  final double ultimoConsumoPorcentaje;
  final bool alertaAnomalia;
  final String? motivoAnomalia;
  final DateTime? ultimaMedicionFecha;
  final List<MedicionCombustible> historialCombustible;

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
    this.nivelTanquePorcentaje = 100,
    this.capacidadTanqueLitros = 65,
    this.consumoEsperadoPor100Km = 14,
    this.ultimoConsumoPorcentaje = 0,
    this.alertaAnomalia = false,
    this.motivoAnomalia,
    this.ultimaMedicionFecha,
    this.historialCombustible = const [],
  });

  /// Deterministic fuel & mileage anomaly detector shared with Web Dashboard.
  static EvaluacionConsumoCombustible evaluarMedicion({
    required double nivelAnteriorPct,
    required double nivelNuevoPct,
    required double kmAnterior,
    required double kmNuevo,
    double capacidadLitros = 65,
    double consumoEsperadoPor100Km = 14,
  }) {
    final prevPct = nivelAnteriorPct.clamp(0.0, 100.0);
    final nextPct = nivelNuevoPct.clamp(0.0, 100.0);
    final deltaKm = kmNuevo - kmAnterior;
    final consumoPct = prevPct > nextPct ? (prevPct - nextPct) : 0.0;
    final litros = (consumoPct / 100.0) * capacidadLitros;

    if (deltaKm < 0) {
      return EvaluacionConsumoCombustible(
        consumoPorcentaje: double.parse(consumoPct.toStringAsFixed(1)),
        deltaKm: double.parse(deltaKm.toStringAsFixed(1)),
        litrosEstimados: double.parse(litros.toStringAsFixed(1)),
        anomalia: true,
        tipoAlerta: 'KILOMETRAJE_ANOMALO',
        motivo:
            'Kilometraje menor al registro previo (${kmNuevo.toStringAsFixed(0)} vs ${kmAnterior.toStringAsFixed(0)} km).',
      );
    }

    if (consumoPct >= 15 && deltaKm <= 5) {
      return EvaluacionConsumoCombustible(
        consumoPorcentaje: double.parse(consumoPct.toStringAsFixed(1)),
        deltaKm: double.parse(deltaKm.toStringAsFixed(1)),
        litrosEstimados: double.parse(litros.toStringAsFixed(1)),
        anomalia: true,
        tipoAlerta: 'COMBUSTIBLE_ANOMALO',
        motivo:
            'Caída de ${consumoPct.toStringAsFixed(0)}% del tanque (~${litros.toStringAsFixed(1)} L) con solo ${deltaKm.toStringAsFixed(1)} km recorridos.',
      );
    }

    double? lPer100;
    if (deltaKm > 5 && litros > 0) {
      lPer100 = (litros / deltaKm) * 100.0;
      if (lPer100 > consumoEsperadoPor100Km * 1.5) {
        return EvaluacionConsumoCombustible(
          consumoPorcentaje: double.parse(consumoPct.toStringAsFixed(1)),
          deltaKm: double.parse(deltaKm.toStringAsFixed(1)),
          litrosEstimados: double.parse(litros.toStringAsFixed(1)),
          litrosPor100Km: double.parse(lPer100.toStringAsFixed(1)),
          anomalia: true,
          tipoAlerta: 'COMBUSTIBLE_ANOMALO',
          motivo:
              'Consumo excesivo: ${lPer100.toStringAsFixed(1)} L/100km (${consumoPct.toStringAsFixed(0)}% del tanque en ${deltaKm.toStringAsFixed(0)} km; esperado ≤ ${(consumoEsperadoPor100Km * 1.5).toStringAsFixed(0)} L/100km).',
        );
      }
    }

    return EvaluacionConsumoCombustible(
      consumoPorcentaje: double.parse(consumoPct.toStringAsFixed(1)),
      deltaKm: double.parse(deltaKm.toStringAsFixed(1)),
      litrosEstimados: double.parse(litros.toStringAsFixed(1)),
      litrosPor100Km:
          lPer100 != null ? double.parse(lPer100.toStringAsFixed(1)) : null,
      anomalia: false,
    );
  }

  static DateTime? _parseOptionalDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw.runtimeType.toString() == 'Timestamp') {
      return (raw as dynamic).toDate() as DateTime?;
    }
    return null;
  }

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

    final rawFuel = map['historialCombustible'];
    final fuelHist = <MedicionCombustible>[];
    if (rawFuel is List) {
      for (final item in rawFuel) {
        if (item is Map) {
          fuelHist.add(
            MedicionCombustible.fromMap(Map<String, dynamic>.from(item)),
          );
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
      actualizadoEn: _parseOptionalDate(map['actualizadoEn']) ?? DateTime.now(),
      nivelTanquePorcentaje:
          ((map['nivelTanquePorcentaje'] as num?)?.toDouble() ?? 100)
              .clamp(0.0, 100.0),
      capacidadTanqueLitros:
          ((map['capacidadTanqueLitros'] as num?)?.toDouble() ?? 65)
              .clamp(1.0, 5000.0),
      consumoEsperadoPor100Km:
          ((map['consumoEsperadoPor100Km'] as num?)?.toDouble() ?? 14)
              .clamp(0.5, 500.0),
      ultimoConsumoPorcentaje:
          ((map['ultimoConsumoPorcentaje'] as num?)?.toDouble() ?? 0)
              .clamp(0.0, 100.0),
      alertaAnomalia: (map['alertaAnomalia'] as bool?) ?? false,
      motivoAnomalia: map['motivoAnomalia'] as String?,
      ultimaMedicionFecha: _parseOptionalDate(map['ultimaMedicionFecha']),
      historialCombustible: fuelHist,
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
      'nivelTanquePorcentaje': nivelTanquePorcentaje,
      'capacidadTanqueLitros': capacidadTanqueLitros,
      'consumoEsperadoPor100Km': consumoEsperadoPor100Km,
      'ultimoConsumoPorcentaje': ultimoConsumoPorcentaje,
      'alertaAnomalia': alertaAnomalia,
      'motivoAnomalia': ?motivoAnomalia,
      'ultimaMedicionFecha': ?ultimaMedicionFecha?.toIso8601String(),
      'historialCombustible':
          historialCombustible.take(50).map((m) => m.toMap()).toList(),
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
    double? nivelTanquePorcentaje,
    double? capacidadTanqueLitros,
    double? consumoEsperadoPor100Km,
    double? ultimoConsumoPorcentaje,
    bool? alertaAnomalia,
    String? motivoAnomalia,
    DateTime? ultimaMedicionFecha,
    List<MedicionCombustible>? historialCombustible,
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
      nivelTanquePorcentaje:
          nivelTanquePorcentaje ?? this.nivelTanquePorcentaje,
      capacidadTanqueLitros:
          capacidadTanqueLitros ?? this.capacidadTanqueLitros,
      consumoEsperadoPor100Km:
          consumoEsperadoPor100Km ?? this.consumoEsperadoPor100Km,
      ultimoConsumoPorcentaje:
          ultimoConsumoPorcentaje ?? this.ultimoConsumoPorcentaje,
      alertaAnomalia: alertaAnomalia ?? this.alertaAnomalia,
      motivoAnomalia: motivoAnomalia ?? this.motivoAnomalia,
      ultimaMedicionFecha: ultimaMedicionFecha ?? this.ultimaMedicionFecha,
      historialCombustible: historialCombustible ?? this.historialCombustible,
    );
  }
}
