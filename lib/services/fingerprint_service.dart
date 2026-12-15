import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/empleado_model.dart';

class FingerprintEnrollResult {
  final bool success;
  final String? deviceId;
  final String? tokenHash;
  final String message;

  const FingerprintEnrollResult({
    required this.success,
    this.deviceId,
    this.tokenHash,
    required this.message,
  });
}

class FingerprintVerifyResult {
  final bool success;
  final String message;

  const FingerprintVerifyResult({
    required this.success,
    required this.message,
  });
}

class FingerprintService {
  static const String _keyDeviceId = 'cc_biometric_device_id';
  final LocalAuthentication _localAuth = LocalAuthentication();

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;

    final rng = Random.secure();
    final randomBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final generated = sha256
        .convert([...randomBytes, ...utf8.encode('${DateTime.now().microsecondsSinceEpoch}')])
        .toString()
        .substring(0, 24);
    await prefs.setString(_keyDeviceId, generated);
    return generated;
  }

  static String computeBindingHash(String empleadoId, String deviceId) {
    return sha256
        .convert(utf8.encode('$empleadoId::$deviceId::cc_fp_binding_v1'))
        .toString();
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported || !canCheck) return false;
      final enrolled = await _localAuth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isFingerprintLinkedOnThisDevice(EmpleadoModel empleado) async {
    if (!empleado.huellaVinculada ||
        empleado.huellaDeviceId == null ||
        empleado.huellaTokenHash == null) {
      return false;
    }
    final currentDeviceId = await getOrCreateDeviceId();
    if (empleado.huellaDeviceId != currentDeviceId) return false;
    final expected = computeBindingHash(empleado.id, currentDeviceId);
    return empleado.huellaTokenHash == expected;
  }

  Future<FingerprintEnrollResult> enrollForEmployee({
    required String empleadoId,
    required String empleadoNombre,
  }) async {
    try {
      final available = await isBiometricAvailable();
      if (!available) {
        return const FingerprintEnrollResult(
          success: false,
          message:
              'Este dispositivo no tiene huella dactilar configurada en Ajustes del sistema.',
        );
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason:
            'Coloca la huella dactilar para vincularla al perfil de $empleadoNombre',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (!authenticated) {
        return const FingerprintEnrollResult(
          success: false,
          message: 'Vinculación de huella cancelada o no reconocida.',
        );
      }

      final deviceId = await getOrCreateDeviceId();
      final tokenHash = computeBindingHash(empleadoId, deviceId);

      return FingerprintEnrollResult(
        success: true,
        deviceId: deviceId,
        tokenHash: tokenHash,
        message: 'Huella dactilar vinculada correctamente a $empleadoNombre.',
      );
    } catch (e) {
      return FingerprintEnrollResult(
        success: false,
        message: 'No se pudo activar el sensor biométrico ($e).',
      );
    }
  }

  Future<FingerprintVerifyResult> verifyForEmployee(
    EmpleadoModel empleado,
  ) async {
    try {
      if (!empleado.huellaVinculada ||
          empleado.huellaDeviceId == null ||
          empleado.huellaTokenHash == null) {
        return const FingerprintVerifyResult(
          success: false,
          message:
              'Este trabajador no tiene huella vinculada. Enrólala desde el panel de Capataz o Admin.',
        );
      }

      final currentDeviceId = await getOrCreateDeviceId();
      if (empleado.huellaDeviceId != currentDeviceId) {
        return const FingerprintVerifyResult(
          success: false,
          message:
              'La huella de este perfil fue vinculada en otro dispositivo. Re-vincula en este equipo o usa el escáner facial.',
        );
      }

      final expected = computeBindingHash(empleado.id, currentDeviceId);
      if (empleado.huellaTokenHash != expected) {
        return const FingerprintVerifyResult(
          success: false,
          message: 'Firma de vinculación biométrica inválida. Re-vincula el perfil.',
        );
      }

      final available = await isBiometricAvailable();
      if (!available) {
        return const FingerprintVerifyResult(
          success: false,
          message: 'El sensor de huella no está disponible en este dispositivo.',
        );
      }

      final ok = await _localAuth.authenticate(
        localizedReason:
            'Verifica tu huella digital para registrar asistencia de ${empleado.nombre}',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (!ok) {
        return const FingerprintVerifyResult(
          success: false,
          message: 'Huella dactilar no reconocida o cancelada.',
        );
      }

      return FingerprintVerifyResult(
        success: true,
        message: 'Huella dactilar verificada para ${empleado.nombre}.',
      );
    } catch (e) {
      return FingerprintVerifyResult(
        success: false,
        message: 'Error al leer el sensor de huella ($e).',
      );
    }
  }
}
