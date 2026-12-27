import 'dart:io';
import 'dart:typed_data';

bool get isAndroidPlatform => Platform.isAndroid;

Future<Uint8List?> readLocalFileBytes(String filePath) async {
  final file = File(filePath);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<T> withTempJpgFile<T>(
  Uint8List bytes,
  Future<T> Function(String filePath) action,
) async {
  File? tempFile;
  try {
    final tempDir = Directory.systemTemp;
    tempFile = File(
      '${tempDir.path}${Platform.pathSeparator}cc_enroll_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await tempFile.writeAsBytes(bytes, flush: true);
    return await action(tempFile.path);
  } finally {
    if (tempFile != null) {
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
    }
  }
}
