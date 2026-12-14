import 'package:flutter_test/flutter_test.dart';
import 'package:constructcheck/models/empleado_model.dart';
import 'package:constructcheck/models/obra_model.dart';
import 'package:constructcheck/services/face_detection_service.dart';
import 'package:constructcheck/services/local_cache_service.dart';

void main() {
  test('ObraModel default values match Residencial El Marqués', () {
    const obra = ObraModel.defaultObra;
    expect(obra.id, 'obra_01');
    expect(obra.nombre, 'Residencial El Marqués');
    expect(obra.radioMetros, 100.0);
  });

  test('EmpleadoModel computes initials correctly', () {
    const emp = EmpleadoModel(
      id: 'emp_01',
      nombre: 'Carlos Mendoza Ruiz',
      puesto: 'Oficial Albañil',
      cuadrilla: 'Cuadrilla A',
      obraId: 'obra_01',
    );
    expect(emp.iniciales, 'CM');
  });

  test('LocalCacheService SHA-256 PIN hashing is deterministic', () {
    final hash1 = LocalCacheService.hashPin('123456');
    final hash2 = LocalCacheService.hashPin('123456');
    expect(hash1, hash2);
    expect(hash1.length, 64);
    expect(
      hash1,
      '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92',
    );
  });

  test('FaceDetectionService matches same descriptor and rejects different face', () {
    final personA = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => (i % 7 - 3) * 0.25 + 0.1,
    );
    final personASlightlyNoisy = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => personA[i] + ((i % 2 == 0) ? 0.02 : -0.02),
    );
    final personB = List<double>.generate(
      FaceDetectionService.descriptorLength,
      (i) => ((i * 5) % 9 - 4) * 0.35 - 0.15,
    );

    final sameResult = FaceDetectionService.compareDescriptors(
      personASlightlyNoisy,
      personA,
    );
    final diffResult = FaceDetectionService.compareDescriptors(
      personB,
      personA,
    );

    expect(sameResult.isMatch, isTrue);
    expect(sameResult.combinedPercent, greaterThan(85.0));
    expect(diffResult.isMatch, isFalse);
    expect(diffResult.combinedPercent, lessThan(70.0));
  });
}
