import 'dart:typed_data';

import 'io_file_helper_stub.dart'
    if (dart.library.io) 'io_file_helper_io.dart' as impl;

bool get isAndroidPlatform => impl.isAndroidPlatform;

Future<Uint8List?> readLocalFileBytes(String filePath) =>
    impl.readLocalFileBytes(filePath);

Future<T> withTempJpgFile<T>(
  Uint8List bytes,
  Future<T> Function(String filePath) action,
) =>
    impl.withTempJpgFile(bytes, action);
