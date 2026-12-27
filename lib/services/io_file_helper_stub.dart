import 'dart:typed_data';

bool get isAndroidPlatform => false;

Future<Uint8List?> readLocalFileBytes(String filePath) async => null;

Future<T> withTempJpgFile<T>(
  Uint8List bytes,
  Future<T> Function(String filePath) action,
) async {
  throw UnsupportedError(
    'El procesamiento biométrico nativo por archivo solo está disponible en Android/iOS.',
  );
}
