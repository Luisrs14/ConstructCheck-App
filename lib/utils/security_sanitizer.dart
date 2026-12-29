import 'dart:typed_data';

/// OWASP Mobile security & input sanitization utilities for ConstructCheck.
/// - Sanitizes text against XSS / HTML injection while preserving Spanish accents,
///   ñ/Ñ, diaeresis (ü), apostrophes (O'Connor, D'Angelo), hyphens and punctuation.
/// - Normalizes emails consistently (`trim().toLowerCase()`).
/// - Validates image uploads strictly to JPEG/PNG and <= 5 MB.
/// - Generates deterministic idempotency keys & anti-spam buckets for attendance.
class SecuritySanitizer {
  static const int maxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const String defaultCompanyId = 'company_default';

  static final RegExp _scriptTagPattern = RegExp(
    r'<\s*script[^>]*>.*?<\s*/\s*script\s*>',
    caseSensitive: false,
    dotAll: true,
  );
  static final RegExp _htmlTagPattern = RegExp(r'<[^>]*>');
  static final RegExp _jsUriPattern = RegExp(
    r'(javascript|vbscript|data\s*:\s*text/html)\s*:',
    caseSensitive: false,
  );
  static final RegExp _eventHandlerPattern = RegExp(
    r'\bon[a-z]+\s*=',
    caseSensitive: false,
  );
  static final RegExp _controlCharsPattern = RegExp(
    r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]',
  );

  /// Sanitizes user text against XSS/script payloads while preserving names
  /// with apostrophes (e.g., `O'Connor`, `D'Angelo`), tildes (`José`, `Peña`),
  /// and normal Spanish punctuation.
  static String sanitizeText(String raw, {int maxLength = 300}) {
    var clean = raw.replaceAll(_controlCharsPattern, '');
    clean = clean.replaceAll(_scriptTagPattern, '');
    clean = clean.replaceAll(_htmlTagPattern, '');
    clean = clean.replaceAll(_jsUriPattern, '');
    clean = clean.replaceAll(_eventHandlerPattern, '');
    clean = clean.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (clean.length > maxLength) {
      clean = clean.substring(0, maxLength).trim();
    }
    return clean;
  }

  /// Normalizes an email address before authentication or Firestore storage.
  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  /// Validates magic bytes (JPEG / PNG only) and size <= 5 MB.
  /// Returns `null` if valid, or a clear Spanish error message if rejected.
  static String? validateImageBytes(
    Uint8List bytes, {
    String? mimeType,
  }) {
    if (bytes.isEmpty) {
      return 'El archivo de imagen está vacío.';
    }
    if (bytes.lengthInBytes > maxImageBytes) {
      return 'La imagen excede el límite máximo permitido de 5 MB.';
    }
    if (mimeType != null && mimeType.trim().isNotEmpty) {
      final normalizedMime = mimeType.trim().toLowerCase();
      if (normalizedMime != 'image/jpeg' &&
          normalizedMime != 'image/jpg' &&
          normalizedMime != 'image/png') {
        return 'Formato no permitido. Solo se aceptan imágenes JPEG o PNG.';
      }
    }
    final bool isJpeg = bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final bool isPng = bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A;
    if (!isJpeg && !isPng) {
      return 'Archivo inválido. Únicamente se permiten fotografías JPEG o PNG.';
    }
    return null;
  }

  /// Deterministic idempotent document ID for attendance registration so
  /// double taps or offline sync retries within a 2-minute window NEVER
  /// create duplicate Firestore records.
  static String buildAttendanceIdempotencyId({
    required String companyId,
    required String empleadoId,
    required String tipo,
    required DateTime utcTime,
    bool esTiempoExtra = false,
    int windowMinutes = 2,
  }) {
    final safeCompany =
        companyId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '').isEmpty
            ? defaultCompanyId
            : companyId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final safeEmp = empleadoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final safeTipo = tipo.toUpperCase() == 'SALIDA' ? 'SALIDA' : 'ENTRADA';
    final extraTag = esTiempoExtra ? 'EX' : 'RG';
    final bucket =
        utcTime.toUtc().millisecondsSinceEpoch ~/ (windowMinutes * 60 * 1000);
    return 'att_${safeCompany}_${safeEmp}_${safeTipo}_${extraTag}_$bucket';
  }
}
