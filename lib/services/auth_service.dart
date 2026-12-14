import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_role.dart';
import 'local_cache_service.dart';

class AuthResult {
  final bool success;
  final UserRole role;
  final String? displayIdentity;
  final String? errorMessage;

  const AuthResult({
    required this.success,
    required this.role,
    this.displayIdentity,
    this.errorMessage,
  });
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final LocalCacheService _cacheService;

  AuthService(this._cacheService);

  User? get currentUser => _auth.currentUser;

  /// Ensures an anonymous Firebase Auth session is active for kiosk operations.
  Future<void> ensureAnonymousSession() async {
    try {
      if (_auth.currentUser == null) {
        await _auth.signInAnonymously().timeout(const Duration(seconds: 6));
      }
    } catch (_) {
      // Offline or transient network error — Firestore offline cache still works.
    }
  }

  /// Resolves the initial role from current FirebaseAuth user (if non-anonymous).
  UserRole resolveRoleFromCurrentUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return UserRole.kiosco;
    }
    final email = (user.email ?? '').trim().toLowerCase();
    if (email == 'admin@constructcheck.mx' || email.startsWith('admin@')) {
      return UserRole.admin;
    }
    return UserRole.capataz;
  }

  /// Authenticates using the local obra PIN (hashed with SHA-256).
  Future<AuthResult> signInWithPin(String pin) async {
    final cleanPin = pin.trim();
    if (cleanPin.length < 4) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'Ingresa el PIN completo de 6 dígitos.',
      );
    }

    final isValid = await _cacheService.verifyCapatazPin(cleanPin);
    if (!isValid) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'PIN de obra incorrecto. Verifica e intenta de nuevo.',
      );
    }

    await ensureAnonymousSession();
    return const AuthResult(
      success: true,
      role: UserRole.capataz,
      displayIdentity: 'Capataz (PIN de Obra)',
    );
  }

  /// Authenticates using Firebase Auth Email & Password.
  Future<AuthResult> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'Ingresa tu correo electrónico y contraseña.',
      );
    }

    try {
      final credential = await _auth
          .signInWithEmailAndPassword(
            email: normalizedEmail,
            password: password,
          )
          .timeout(const Duration(seconds: 12));

      final userEmail =
          (credential.user?.email ?? normalizedEmail).toLowerCase();
      final role = (userEmail == 'admin@constructcheck.mx' ||
              userEmail.startsWith('admin@'))
          ? UserRole.admin
          : UserRole.capataz;

      return AuthResult(
        success: true,
        role: role,
        displayIdentity: userEmail,
      );
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'user-not-found':
        case 'invalid-credential':
          message = 'Credenciales inválidas. Verifica correo y contraseña.';
        case 'wrong-password':
          message = 'Contraseña incorrecta.';
        case 'invalid-email':
          message = 'El formato del correo electrónico no es válido.';
        case 'network-request-failed':
          message =
              'Sin conexión a internet. Usa el PIN local de Capataz para operar offline.';
        case 'too-many-requests':
          message = 'Demasiados intentos fallidos. Espera unos minutos.';
        default:
          message = 'Error de autenticación: ${e.message ?? e.code}';
      }
      return AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: message,
      );
    } catch (_) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage:
            'No se pudo conectar con Firebase Auth. Si estás offline, utiliza el acceso por PIN.',
      );
    }
  }

  /// Signs out privileged session and restores kiosk anonymous session.
  Future<void> signOutToKiosco() async {
    try {
      if (_auth.currentUser != null && !_auth.currentUser!.isAnonymous) {
        await _auth.signOut();
      }
      await ensureAnonymousSession();
    } catch (_) {
      // Ignore errors while offline
    }
  }
}
