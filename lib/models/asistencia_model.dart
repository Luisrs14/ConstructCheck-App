import 'package:cloud_firestore/cloud_firestore.dart';

class AsistenciaModel {
  final String id;
  final String companyId;
  final String empleadoId;
  final String empleadoNombre;
  final String obraId;
  final String tipo; // "ENTRADA" o "SALIDA"
  final DateTime timestamp;
  final int timezoneOffsetMinutes;
  final String? idempotencyKey;
  final double latitud;
  final double longitud;
  final double distanciaMetros;
  final double confianzaFacial;
  final String estadoSync; // "SINCRONIZADO" o "PENDIENTE_SYNC"
  final String? editadoPor;
  final String? motivoAuditoria;
  final DateTime? fechaEdicion;
  final bool hasPendingWrites;
  final bool requiereAuditoria;
  final String? estadoAuditoria; // "PENDIENTE_AUDITORIA", "APROBADO", "RECHAZADO"
  final String? motivoExcepcion;
  final String? fotoEvidenciaBase64;
  final String metodoVerificacion; // "FACIAL_1A1", "CONTINGENCIA_60S"
  final String origenDispositivo; // "PERSONAL" | "KIOSCO"
  final bool esTiempoExtra;

  const AsistenciaModel({
    required this.id,
    this.companyId = 'company_default',
    required this.empleadoId,
    required this.empleadoNombre,
    required this.obraId,
    required this.tipo,
    required this.timestamp,
    this.timezoneOffsetMinutes = -360,
    this.idempotencyKey,
    required this.latitud,
    required this.longitud,
    required this.distanciaMetros,
    required this.confianzaFacial,
    required this.estadoSync,
    this.editadoPor,
    this.motivoAuditoria,
    this.fechaEdicion,
    this.hasPendingWrites = false,
    this.requiereAuditoria = false,
    this.estadoAuditoria,
    this.motivoExcepcion,
    this.fotoEvidenciaBase64,
    this.metodoVerificacion = 'FACIAL_1A1',
    this.origenDispositivo = 'KIOSCO',
    this.esTiempoExtra = false,
  });

  bool get fueEditado =>
      editadoPor != null &&
      editadoPor!.isNotEmpty &&
      motivoAuditoria != null &&
      motivoAuditoria!.isNotEmpty;

  bool get pendienteAuditoria =>
      requiereAuditoria &&
      (estadoAuditoria == null || estadoAuditoria == 'PENDIENTE_AUDITORIA');

  bool get esEntrada => tipo.toUpperCase() == 'ENTRADA';

  static DateTime _parseDateTime(dynamic raw, {DateTime? fallback}) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) {
      return DateTime.tryParse(raw) ?? fallback ?? DateTime.now();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    return fallback ?? DateTime.now();
  }

  factory AsistenciaModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final pending = doc.metadata.hasPendingWrites;
    final effectiveSync = pending ? 'PENDIENTE_SYNC' : 'SINCRONIZADO';
    // Prefer authoritative UTC serverTimestamp when present (blocks manual clock tampering)
    final effectiveTime = data['serverTimestamp'] != null
        ? _parseDateTime(data['serverTimestamp'])
        : _parseDateTime(data['timestamp']);

    return AsistenciaModel(
      id: doc.id,
      companyId: (data['companyId'] as String?) ?? 'company_default',
      empleadoId: (data['empleadoId'] as String?) ?? '',
      empleadoNombre: (data['empleadoNombre'] as String?) ?? 'Desconocido',
      obraId: (data['obraId'] as String?) ?? 'obra_01',
      tipo: (data['tipo'] as String?) ?? 'ENTRADA',
      timestamp: effectiveTime,
      timezoneOffsetMinutes:
          (data['timezoneOffsetMinutes'] as num?)?.toInt() ??
              DateTime.now().timeZoneOffset.inMinutes,
      idempotencyKey: data['idempotencyKey'] as String?,
      latitud: ((data['latitud'] as num?) ?? 0.0).toDouble(),
      longitud: ((data['longitud'] as num?) ?? 0.0).toDouble(),
      distanciaMetros: ((data['distanciaMetros'] as num?) ?? 0.0).toDouble(),
      confianzaFacial: ((data['confianzaFacial'] as num?) ?? 0.0).toDouble(),
      estadoSync: effectiveSync,
      editadoPor: data['editadoPor'] as String?,
      motivoAuditoria: data['motivoAuditoria'] as String?,
      fechaEdicion: data['fechaEdicion'] != null
          ? _parseDateTime(data['fechaEdicion'])
          : null,
      hasPendingWrites: pending,
      requiereAuditoria: (data['requiereAuditoria'] as bool?) ?? false,
      estadoAuditoria: data['estadoAuditoria'] as String?,
      motivoExcepcion: data['motivoExcepcion'] as String?,
      fotoEvidenciaBase64: data['fotoEvidenciaBase64'] as String?,
      metodoVerificacion:
          (data['metodoVerificacion'] as String?) ?? 'FACIAL_1A1',
      origenDispositivo:
          (data['origenDispositivo'] as String?) == 'PERSONAL'
              ? 'PERSONAL'
              : 'KIOSCO',
      esTiempoExtra: (data['esTiempoExtra'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toFirestoreMap({bool useServerTimestamp = false}) {
    return {
      'companyId': companyId,
      'empleadoId': empleadoId,
      'empleadoNombre': empleadoNombre,
      'obraId': obraId,
      'tipo': tipo,
      'timestamp': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(timestamp.toUtc()),
      if (useServerTimestamp) 'serverTimestamp': FieldValue.serverTimestamp(),
      'timezoneOffsetMinutes': timezoneOffsetMinutes,
      if (idempotencyKey != null && idempotencyKey!.isNotEmpty)
        'idempotencyKey': idempotencyKey,
      'latitud': latitud,
      'longitud': longitud,
      'distanciaMetros': double.parse(distanciaMetros.toStringAsFixed(2)),
      'confianzaFacial': double.parse(confianzaFacial.toStringAsFixed(2)),
      'estadoSync': estadoSync,
      if (editadoPor != null) 'editadoPor': editadoPor,
      if (motivoAuditoria != null) 'motivoAuditoria': motivoAuditoria,
      if (fechaEdicion != null)
        'fechaEdicion': Timestamp.fromDate(fechaEdicion!.toUtc()),
      'requiereAuditoria': requiereAuditoria,
      if (estadoAuditoria != null) 'estadoAuditoria': estadoAuditoria,
      if (motivoExcepcion != null) 'motivoExcepcion': motivoExcepcion,
      if (fotoEvidenciaBase64 != null)
        'fotoEvidenciaBase64': fotoEvidenciaBase64,
      'metodoVerificacion': metodoVerificacion,
      'origenDispositivo': origenDispositivo,
      if (esTiempoExtra) 'esTiempoExtra': true,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'companyId': companyId,
      'empleadoId': empleadoId,
      'empleadoNombre': empleadoNombre,
      'obraId': obraId,
      'tipo': tipo,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'timezoneOffsetMinutes': timezoneOffsetMinutes,
      if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
      'latitud': latitud,
      'longitud': longitud,
      'distanciaMetros': distanciaMetros,
      'confianzaFacial': confianzaFacial,
      'estadoSync': estadoSync,
      if (editadoPor != null) 'editadoPor': editadoPor,
      if (motivoAuditoria != null) 'motivoAuditoria': motivoAuditoria,
      if (fechaEdicion != null)
        'fechaEdicion': fechaEdicion!.toUtc().toIso8601String(),
      'hasPendingWrites': hasPendingWrites,
      'requiereAuditoria': requiereAuditoria,
      if (estadoAuditoria != null) 'estadoAuditoria': estadoAuditoria,
      if (motivoExcepcion != null) 'motivoExcepcion': motivoExcepcion,
      if (fotoEvidenciaBase64 != null)
        'fotoEvidenciaBase64': fotoEvidenciaBase64,
      'metodoVerificacion': metodoVerificacion,
      'origenDispositivo': origenDispositivo,
      'esTiempoExtra': esTiempoExtra,
    };
  }

  factory AsistenciaModel.fromJson(Map<String, dynamic> json) {
    return AsistenciaModel(
      id: (json['id'] as String?) ?? '',
      companyId: (json['companyId'] as String?) ?? 'company_default',
      empleadoId: (json['empleadoId'] as String?) ?? '',
      empleadoNombre: (json['empleadoNombre'] as String?) ?? 'Desconocido',
      obraId: (json['obraId'] as String?) ?? 'obra_01',
      tipo: (json['tipo'] as String?) ?? 'ENTRADA',
      timestamp: _parseDateTime(json['timestamp']),
      timezoneOffsetMinutes:
          (json['timezoneOffsetMinutes'] as num?)?.toInt() ??
              DateTime.now().timeZoneOffset.inMinutes,
      idempotencyKey: json['idempotencyKey'] as String?,
      latitud: ((json['latitud'] as num?) ?? 0.0).toDouble(),
      longitud: ((json['longitud'] as num?) ?? 0.0).toDouble(),
      distanciaMetros: ((json['distanciaMetros'] as num?) ?? 0.0).toDouble(),
      confianzaFacial: ((json['confianzaFacial'] as num?) ?? 0.0).toDouble(),
      estadoSync: (json['estadoSync'] as String?) ?? 'SINCRONIZADO',
      editadoPor: json['editadoPor'] as String?,
      motivoAuditoria: json['motivoAuditoria'] as String?,
      fechaEdicion: json['fechaEdicion'] != null
          ? _parseDateTime(json['fechaEdicion'])
          : null,
      hasPendingWrites: (json['hasPendingWrites'] as bool?) ?? false,
      requiereAuditoria: (json['requiereAuditoria'] as bool?) ?? false,
      estadoAuditoria: json['estadoAuditoria'] as String?,
      motivoExcepcion: json['motivoExcepcion'] as String?,
      fotoEvidenciaBase64: json['fotoEvidenciaBase64'] as String?,
      metodoVerificacion:
          (json['metodoVerificacion'] as String?) ?? 'FACIAL_1A1',
      origenDispositivo:
          (json['origenDispositivo'] as String?) == 'PERSONAL'
              ? 'PERSONAL'
              : 'KIOSCO',
      esTiempoExtra: (json['esTiempoExtra'] as bool?) ?? false,
    );
  }

  AsistenciaModel copyWith({
    String? id,
    String? companyId,
    String? empleadoId,
    String? empleadoNombre,
    String? obraId,
    String? tipo,
    DateTime? timestamp,
    int? timezoneOffsetMinutes,
    String? idempotencyKey,
    double? latitud,
    double? longitud,
    double? distanciaMetros,
    double? confianzaFacial,
    String? estadoSync,
    String? editadoPor,
    String? motivoAuditoria,
    DateTime? fechaEdicion,
    bool? hasPendingWrites,
    bool? requiereAuditoria,
    String? estadoAuditoria,
    String? motivoExcepcion,
    String? fotoEvidenciaBase64,
    String? metodoVerificacion,
    String? origenDispositivo,
    bool? esTiempoExtra,
  }) {
    return AsistenciaModel(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      empleadoId: empleadoId ?? this.empleadoId,
      empleadoNombre: empleadoNombre ?? this.empleadoNombre,
      obraId: obraId ?? this.obraId,
      tipo: tipo ?? this.tipo,
      timestamp: timestamp ?? this.timestamp,
      timezoneOffsetMinutes:
          timezoneOffsetMinutes ?? this.timezoneOffsetMinutes,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      distanciaMetros: distanciaMetros ?? this.distanciaMetros,
      confianzaFacial: confianzaFacial ?? this.confianzaFacial,
      estadoSync: estadoSync ?? this.estadoSync,
      editadoPor: editadoPor ?? this.editadoPor,
      motivoAuditoria: motivoAuditoria ?? this.motivoAuditoria,
      fechaEdicion: fechaEdicion ?? this.fechaEdicion,
      hasPendingWrites: hasPendingWrites ?? this.hasPendingWrites,
      requiereAuditoria: requiereAuditoria ?? this.requiereAuditoria,
      estadoAuditoria: estadoAuditoria ?? this.estadoAuditoria,
      motivoExcepcion: motivoExcepcion ?? this.motivoExcepcion,
      fotoEvidenciaBase64: fotoEvidenciaBase64 ?? this.fotoEvidenciaBase64,
      metodoVerificacion: metodoVerificacion ?? this.metodoVerificacion,
      origenDispositivo: origenDispositivo ?? this.origenDispositivo,
      esTiempoExtra: esTiempoExtra ?? this.esTiempoExtra,
    );
  }
}
