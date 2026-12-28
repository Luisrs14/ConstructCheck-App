class GastoTicketModel {
  final String id;
  final String empleadoId;
  final String empleadoNombre;
  final String obraId;
  final String concepto;
  final String categoria; // Material | Combustible | Refacción | Herramienta | Viáticos
  final double monto;
  final bool requiereFactura;
  final String? rfcFactura;
  final String estado; // Pendiente | Aprobado | Reembolsado | Rechazado
  final String? notaAdmin;
  final String? fotoTicketBase64;
  final DateTime fecha;
  final String? activoId;
  final String? activoNombre;
  final String tipoGasto; // TICKET_COMPRA | PETICION_DINERO

  const GastoTicketModel({
    required this.id,
    required this.empleadoId,
    required this.empleadoNombre,
    required this.obraId,
    required this.concepto,
    required this.categoria,
    required this.monto,
    this.requiereFactura = false,
    this.rfcFactura,
    this.estado = 'Pendiente',
    this.notaAdmin,
    this.fotoTicketBase64,
    required this.fecha,
    this.activoId,
    this.activoNombre,
    this.tipoGasto = 'TICKET_COMPRA',
  });

  factory GastoTicketModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parsedFecha = DateTime.now();
    final raw = map['fecha'];
    if (raw is String) {
      parsedFecha = DateTime.tryParse(raw) ?? DateTime.now();
    } else if (raw != null && raw.runtimeType.toString() == 'Timestamp') {
      parsedFecha = (raw as dynamic).toDate() as DateTime;
    }

    return GastoTicketModel(
      id: id,
      empleadoId: (map['empleadoId'] as String?) ?? '',
      empleadoNombre: (map['empleadoNombre'] as String?) ?? 'Trabajador',
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      concepto: (map['concepto'] as String?) ?? '',
      categoria: (map['categoria'] as String?) ?? 'Material',
      monto: (map['monto'] as num?)?.toDouble() ?? 0.0,
      requiereFactura: (map['requiereFactura'] as bool?) ?? false,
      rfcFactura: map['rfcFactura'] as String?,
      estado: (map['estado'] as String?) ?? 'Pendiente',
      notaAdmin: map['notaAdmin'] as String?,
      fotoTicketBase64: map['fotoTicketBase64'] as String?,
      fecha: parsedFecha,
      activoId: map['activoId'] as String?,
      activoNombre: map['activoNombre'] as String?,
      tipoGasto: (map['tipoGasto'] as String?) == 'PETICION_DINERO'
          ? 'PETICION_DINERO'
          : 'TICKET_COMPRA',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'empleadoId': empleadoId,
      'empleadoNombre': empleadoNombre,
      'obraId': obraId,
      'concepto': concepto,
      'categoria': categoria,
      'monto': monto,
      'requiereFactura': requiereFactura,
      'rfcFactura': ?rfcFactura,
      'estado': estado,
      'notaAdmin': ?notaAdmin,
      'fotoTicketBase64': ?fotoTicketBase64,
      'fecha': fecha.toIso8601String(),
      'activoId': ?activoId,
      'activoNombre': ?activoNombre,
      'tipoGasto': tipoGasto,
    };
  }

  GastoTicketModel copyWith({
    String? id,
    String? estado,
    String? notaAdmin,
  }) {
    return GastoTicketModel(
      id: id ?? this.id,
      empleadoId: empleadoId,
      empleadoNombre: empleadoNombre,
      obraId: obraId,
      concepto: concepto,
      categoria: categoria,
      monto: monto,
      requiereFactura: requiereFactura,
      rfcFactura: rfcFactura,
      estado: estado ?? this.estado,
      notaAdmin: notaAdmin ?? this.notaAdmin,
      fotoTicketBase64: fotoTicketBase64,
      fecha: fecha,
      activoId: activoId,
      activoNombre: activoNombre,
      tipoGasto: tipoGasto,
    );
  }
}
