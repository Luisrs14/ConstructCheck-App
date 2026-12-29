/// Message or shared site photo between Administrator and Supervisor for a specific Obra.
class MensajeObraModel {
  final String id;
  final String obraId;
  final String autorRol; // 'ADMIN' | 'SUPERVISOR'
  final String autorNombre;
  final String texto;
  final String? fotoBase64;
  final DateTime fecha;

  const MensajeObraModel({
    required this.id,
    required this.obraId,
    required this.autorRol,
    required this.autorNombre,
    this.texto = '',
    this.fotoBase64,
    required this.fecha,
  });

  bool get esAdmin => autorRol.toUpperCase() == 'ADMIN';
  bool get isAdmin => esAdmin;
  bool get isSupervisor => !esAdmin;
  bool get tieneFoto => fotoBase64 != null && fotoBase64!.trim().isNotEmpty;
  bool get hasPhoto => tieneFoto;

  factory MensajeObraModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parsedFecha = DateTime.now();
    final raw = map['fecha'];
    if (raw is String) {
      parsedFecha = DateTime.tryParse(raw) ?? DateTime.now();
    } else if (raw != null && raw.runtimeType.toString() == 'Timestamp') {
      parsedFecha = (raw as dynamic).toDate() as DateTime;
    }

    final rawRol = (map['autorRol'] as String?)?.toUpperCase() ?? 'SUPERVISOR';
    return MensajeObraModel(
      id: id,
      obraId: (map['obraId'] as String?) ?? 'obra_01',
      autorRol: rawRol == 'ADMIN' ? 'ADMIN' : 'SUPERVISOR',
      autorNombre: (map['autorNombre'] as String?) ??
          (rawRol == 'ADMIN' ? 'Administrador' : 'Supervisor'),
      texto: (map['texto'] as String?) ?? '',
      fotoBase64: map['fotoBase64'] as String?,
      fecha: parsedFecha,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'obraId': obraId,
      'autorRol': autorRol == 'ADMIN' ? 'ADMIN' : 'SUPERVISOR',
      'autorNombre': autorNombre,
      if (texto.trim().isNotEmpty) 'texto': texto.trim(),
      if (fotoBase64 != null && fotoBase64!.trim().isNotEmpty)
        'fotoBase64': fotoBase64,
      'fecha': fecha.toIso8601String(),
    };
  }
}
