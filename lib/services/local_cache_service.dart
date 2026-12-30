import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';

class LocalCacheService {
  static const String _keyObras = 'cc_cache_obras';
  static const String _keyEmpleados = 'cc_cache_empleados';
  static const String _keyAsistencias = 'cc_cache_asistencias';
  static const String _keySupervisorPinHash = 'cc_capataz_pin_sha256';
  static const String _keySimulateGps = 'cc_simulate_gps';
  static const String _keyDemoPasswords = 'cc_demo_passwords';
  static const String _keyThemeDusk = 'cc_theme_dusk';
  static const String _keyTestMode = 'cc_test_mode';
  static const String _keyDeviceId = 'cc_device_installation_id';
  static const String _keyLinkedEmpleadoId = 'cc_linked_empleado_id';
  static const String _keyChatLastRead = 'cc_chat_last_read_map';

  /// Precomputed SHA-256 digest of default site PIN (never stored in plaintext).
  static const String _defaultPinSha256 =
      '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92';

  static String hashPin(String pin) {
    final bytes = utf8.encode(pin.trim());
    return sha256.convert(bytes).toString();
  }

  /// Ensures default PIN SHA-256 hash is initialized locally.
  Future<void> ensureDefaultPinHash() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_keySupervisorPinHash)) {
      await prefs.setString(_keySupervisorPinHash, _defaultPinSha256);
    }
  }

  Future<bool> verifySupervisorPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHash =
        prefs.getString(_keySupervisorPinHash) ?? _defaultPinSha256;
    return hashPin(pin) == storedHash;
  }

  /// Generates and persists a unique device installation ID for 1-to-1 personal phone binding.
  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyDeviceId);
    if (existing != null && existing.trim().length >= 8) {
      return existing;
    }
    final rng = Random.secure();
    final bytes = List<int>.generate(12, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final generated = 'ccdev_$hex';
    await prefs.setString(_keyDeviceId, generated);
    return generated;
  }

  Future<String?> loadLinkedEmpleadoId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_keyLinkedEmpleadoId);
    if (id == null || id.trim().isEmpty) return null;
    return id.trim();
  }

  Future<void> saveLinkedEmpleadoId(String? empleadoId) async {
    final prefs = await SharedPreferences.getInstance();
    if (empleadoId == null || empleadoId.trim().isEmpty) {
      await prefs.remove(_keyLinkedEmpleadoId);
    } else {
      await prefs.setString(_keyLinkedEmpleadoId, empleadoId.trim());
    }
  }

  Future<void> saveObras(List<ObraModel> obras) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(obras.map((o) => o.toJson()).toList());
    await prefs.setString(_keyObras, encoded);
  }

  Future<List<ObraModel>> loadObras() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyObras);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => ObraModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveEmpleados(List<EmpleadoModel> empleados) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(empleados.map((e) => e.toJson()).toList());
    await prefs.setString(_keyEmpleados, encoded);
  }

  Future<List<EmpleadoModel>> loadEmpleados() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyEmpleados);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => EmpleadoModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAsistencias(List<AsistenciaModel> asistencias) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = asistencias.take(250).toList();
    final encoded = jsonEncode(trimmed.map((a) => a.toJson()).toList());
    await prefs.setString(_keyAsistencias, encoded);
  }

  Future<List<AsistenciaModel>> loadAsistencias() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyAsistencias);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => AsistenciaModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> loadSimulateGps() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySimulateGps) ?? false;
  }

  Future<void> saveSimulateGps(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySimulateGps, value);
  }

  Future<bool> loadIsDuskTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyThemeDusk) ?? false;
  }

  Future<void> saveIsDuskTheme(bool isDusk) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyThemeDusk, isDusk);
  }

  /// Defaults to `false` (Production Mode). Users can toggle Test Mode inside the Side Panel.
  Future<bool> loadTestMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyTestMode) ?? false;
  }

  Future<void> saveTestMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyTestMode, enabled);
  }

  /// Stores test-mode passwords locally so the demo login screen can display them.
  Future<void> saveDemoPassword(String email, String password) async {
    final prefs = await SharedPreferences.getInstance();
    final map = await loadDemoPasswords();
    map[email.trim().toLowerCase()] = password;
    await prefs.setString(_keyDemoPasswords, jsonEncode(map));
  }

  static const String _keyLegalConsentVersion = 'cc_legal_consent_version';

  Future<String?> loadAcceptedLegalVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLegalConsentVersion);
  }

  Future<void> saveAcceptedLegalVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLegalConsentVersion, version);
  }

  /// Clears all locally cached personal/session data upon Google Play account deletion.
  Future<void> clearAllUserLocalData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyObras);
    await prefs.remove(_keyEmpleados);
    await prefs.remove(_keyAsistencias);
    await prefs.remove(_keyLinkedEmpleadoId);
    await prefs.remove(_keyDemoPasswords);
    await prefs.remove(_keyLegalConsentVersion);
  }

  Future<Map<String, String>> loadDemoPasswords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyDemoPasswords);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, int>> loadChatLastReadMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyChatLastRead);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, int>{};
      decoded.forEach((k, v) {
        if (v is num) out[k] = v.toInt();
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveChatLastReadMap(Map<String, int> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyChatLastRead, jsonEncode(map));
  }
}
