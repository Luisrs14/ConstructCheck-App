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

  /// Pure role resolver for mobile accounts.
  /// Returns `null` for web-only accounts (e.g. `dev@...`).
  static UserRole? resolveRoleForEmail(String? rawEmail) {
    final email = (rawEmail ?? '').trim().toLowerCase();
    if (email.isEmpty) return null;
    if (email == 'dev@constructcheck.mx' || email.startsWith('dev@')) {
      return null;
    }
    if (email == 'admin@constructcheck.mx' || email.startsWith('admin@')) {
      return UserRole.admin;
    }
    return UserRole.capataz;
  }

  /// Strict role mismatch check for 1:1 profile login enforcement.
  static String? validateExpectedRole({
    required UserRole? resolvedRole,
    required UserRole? expectedRole,
  }) {
    if (resolvedRole == null) {
      return 'Esta cuenta es exclusiva del Portal Web de Desarrollo.';
    }
    if (expectedRole != null && resolvedRole != expectedRole) {
      return 'Esta cuenta pertenece al perfil ${resolvedRole.label}. '
          'Selecciona "${resolvedRole.label}" para iniciar sesión.';
    }
    return null;
  }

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
    return resolveRoleForEmail(user.email) ?? UserRole.kiosco;
  }

  /// Authenticates exclusively as Capataz using the local obra PIN (SHA-256).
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

    // Ensure any previous Admin email session is cleared before entering Capataz mode
    await signOutToKiosco();
    return const AuthResult(
      success: true,
      role: UserRole.capataz,
      displayIdentity: 'Capataz (PIN de Obra)',
    );
  }

  /// Authenticates using Firebase Auth Email & Password with strict 1:1 role enforcement.
  Future<AuthResult> signInWithEmailPassword({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'Ingresa tu correo electrónico y contraseña.',
      );
    }

    // Pre-check email role before hitting Firebase when expectedRole is enforced
    final preResolved = resolveRoleForEmail(normalizedEmail);
    final preError = validateExpectedRole(
      resolvedRole: preResolved,
      expectedRole: expectedRole,
    );
    if (preError != null) {
      return AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: preError,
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
      final resolvedRole = resolveRoleForEmail(userEmail);
      final roleError = validateExpectedRole(
        resolvedRole: resolvedRole,
        expectedRole: expectedRole,
      );
      if (roleError != null || resolvedRole == null) {
        await signOutToKiosco();
        return AuthResult(
          success: false,
          role: UserRole.kiosco,
          errorMessage:
              roleError ?? 'Cuenta no autorizada para el perfil seleccionado.',
        );
      }

      return AuthResult(
        success: true,
        role: resolvedRole,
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
              'Sin conexión a internet. Si eres Capataz, usa tu PIN local de obra.';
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
            'No se pudo conectar con Firebase Auth. Verifica tu conexión.',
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
