import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
    return UserRole.supervisor;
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

  /// Normalizes display identity so legacy email aliases never show old role wording.
  static String formatDisplayIdentity(String email, UserRole role) {
    final clean = email.trim().toLowerCase();
    if (role == UserRole.supervisor && clean == 'capataz@constructcheck.mx') {
      return 'supervisor@constructcheck.mx';
    }
    return clean;
  }

  /// Ensures an anonymous Firebase Auth session is active for kiosk operations.
  /// On Web (embedded Dev Android Emulator), this is a strict no-op so we NEVER
  /// overwrite the parent Web Dashboard's Firebase Auth session in shared IndexedDB.
  Future<void> ensureAnonymousSession() async {
    if (kIsWeb) return;
    try {
      if (_auth.currentUser == null) {
        await _auth.signInAnonymously().timeout(const Duration(seconds: 6));
      }
    } catch (_) {
      // Offline or transient network error — Firestore offline cache still works.
    }
  }

  /// Guarantees an authenticated Firebase user with a valid ID token before
  /// executing critical Firestore writes (such as Supervisor -> Admin change requests).
  /// Throws a clear [StateError] on mobile if no session can be established so
  /// writes never fail silently with PERMISSION_DENIED.
  Future<User?> ensureSignedInForWrite() async {
    if (kIsWeb) return _auth.currentUser;
    var user = _auth.currentUser;
    if (user == null) {
      try {
        final cred = await _auth
            .signInAnonymously()
            .timeout(const Duration(seconds: 10));
        user = cred.user ?? _auth.currentUser;
      } catch (e) {
        throw StateError(
          'No se pudo autenticar con Firebase para enviar la solicitud ($e). '
          'Verifica tu conexión a internet e intenta de nuevo.',
        );
      }
    }
    if (user == null) {
      throw StateError(
        'No hay sesión activa con Firebase. Verifica tu conexión e intenta de nuevo.',
      );
    }
    try {
      await user.getIdToken().timeout(const Duration(seconds: 6));
    } catch (_) {
      // Cached valid token still usable if token refresh is transiently slow.
    }
    return user;
  }

  /// Resolves the initial role from current FirebaseAuth user (if non-anonymous).
  UserRole resolveRoleFromCurrentUser() {
    if (kIsWeb) return UserRole.kiosco;
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return UserRole.kiosco;
    }
    return resolveRoleForEmail(user.email) ?? UserRole.kiosco;
  }

  /// Authenticates exclusively as Supervisor using the local obra PIN (SHA-256).
  Future<AuthResult> signInWithPin(String pin) async {
    if (kIsWeb) {
      return const AuthResult(
        success: true,
        role: UserRole.supervisor,
        displayIdentity: 'Supervisor (Emulador)',
      );
    }

    final cleanPin = pin.trim();
    if (cleanPin.length < 4) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'Ingresa el PIN completo de 6 dígitos.',
      );
    }

    final isValid = await _cacheService.verifySupervisorPin(cleanPin);
    if (!isValid) {
      return const AuthResult(
        success: false,
        role: UserRole.kiosco,
        errorMessage: 'PIN de obra incorrecto. Verifica e intenta de nuevo.',
      );
    }

    // Ensure any previous Admin email session is cleared before entering Supervisor mode
    await signOutToKiosco();
    return const AuthResult(
      success: true,
      role: UserRole.supervisor,
      displayIdentity: 'Supervisor (PIN)',
    );
  }

  /// Authenticates using Firebase Auth Email & Password with strict 1:1 role enforcement.
  Future<AuthResult> signInWithEmailPassword({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) async {
    if (kIsWeb) {
      final role = expectedRole ?? resolveRoleForEmail(email) ?? UserRole.supervisor;
      return AuthResult(
        success: true,
        role: role,
        displayIdentity: role == UserRole.admin
            ? 'Admin (Emulador)'
            : 'Supervisor (Emulador)',
      );
    }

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

    Future<UserCredential> attemptSignIn(String targetEmail) {
      return _auth
          .signInWithEmailAndPassword(
            email: targetEmail,
            password: password,
          )
          .timeout(const Duration(seconds: 12));
    }

    try {
      UserCredential credential;
      try {
        credential = await attemptSignIn(normalizedEmail);
      } on FirebaseAuthException catch (firstErr) {
        // Transparent compatibility if Firebase Auth still stores the legacy supervisor alias
        if (normalizedEmail == 'supervisor@constructcheck.mx' &&
            (firstErr.code == 'user-not-found' ||
                firstErr.code == 'invalid-credential')) {
          credential = await attemptSignIn('capataz@constructcheck.mx');
        } else {
          rethrow;
        }
      }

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
        displayIdentity: formatDisplayIdentity(userEmail, resolvedRole),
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
              'Sin conexión a internet. Si eres Supervisor, usa tu PIN local de obra.';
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
  /// On Web (embedded Dev Android Emulator), this is a strict no-op so we NEVER
  /// sign out the parent Web Dashboard user.
  Future<void> signOutToKiosco() async {
    if (kIsWeb) return;
    try {
      if (_auth.currentUser != null && !_auth.currentUser!.isAnonymous) {
        await _auth.signOut();
      }
      await ensureAnonymousSession();
    } catch (_) {
      // Ignore errors while offline
    }
  }

  /// Deletes the currently authenticated Firebase Auth user (Google Play compliance).
  Future<({bool success, String message})> deleteCurrentAccount() async {
    if (kIsWeb) {
      return (
        success: true,
        message: 'Datos de sesión local eliminados en vista previa.',
      );
    }
    final user = _auth.currentUser;
    if (user == null) {
      return (
        success: true,
        message: 'Tus datos locales y consentimientos fueron eliminados.',
      );
    }
    try {
      await user.delete().timeout(const Duration(seconds: 12));
      return (
        success: true,
        message: 'Tu cuenta y datos personales asociados fueron eliminados.',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return (
          success: false,
          message:
              'Por seguridad, cierra sesión, vuelve a iniciar sesión e intenta eliminar tu cuenta de nuevo.',
        );
      }
      return (
        success: false,
        message: 'No se pudo eliminar la cuenta (${e.code}).',
      );
    } catch (e) {
      return (
        success: false,
        message: 'Error al eliminar la cuenta: $e',
      );
    }
  }
}
