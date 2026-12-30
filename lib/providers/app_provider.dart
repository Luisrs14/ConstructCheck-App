import 'dart:async';
import 'package:flutter/foundation.dart';

import '../data/demo_catalog_seed.dart';
import '../data/legal_texts_mx.dart';
import '../data/test_scenario_seed.dart';
import '../models/activo_model.dart';
import '../models/alerta_admin_model.dart';
import '../models/asistencia_model.dart';
import '../models/avance_obra_model.dart';
import '../models/aviso_cambio_model.dart';
import '../models/catalogos_operacion_model.dart';
import '../models/company_license_model.dart';
import '../models/config_notificaciones_model.dart';
import '../models/empleado_model.dart';
import '../models/eventualidad_nota_model.dart';
import '../models/gasto_ticket_model.dart';
import '../models/mensaje_obra_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../models/solicitud_tiempo_extra_model.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/firestore_service.dart';
import '../services/local_cache_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';

class AppProvider extends ChangeNotifier {
  final FirestoreService firestoreService;
  final AuthService authService;
  final LocationService locationService;
  final LocalCacheService cacheService;
  final ConnectivityService connectivityService;

  AppProvider({
    required this.firestoreService,
    required this.authService,
    required this.locationService,
    required this.cacheService,
    required this.connectivityService,
  });

  bool _isInitialized = false;
  bool _isOnline = true;
  bool _isSyncing = false;
  bool _isDuskTheme = false;
  bool _isTestMode = false;
  bool _simulateGpsInObra = false;
  bool _isRefreshingLocation = false;
  UserRole _currentRole = UserRole.kiosco;
  String _currentIdentity = 'Trabajador';
  String _activeObraId = 'obra_01';
  final String _companyId = SecuritySanitizer.defaultCompanyId;
  String _deviceId = '';
  String? _linkedEmpleadoId;
  String? _acceptedLegalVersion;
  bool _isSubmittingAttendance = false;
  final Map<String, DateTime> _recentAttendanceMarks = {};

  CompanyLicenseModel _companyLicense = CompanyLicenseModel.defaultActive();
  List<ObraModel> _obras = [ObraModel.defaultObra];
  List<EmpleadoModel> _empleados = [];
  List<AsistenciaModel> _asistencias = [];
  List<ActivoModel> _activos = [];
  List<GastoTicketModel> _gastosTickets = [];
  List<AvanceObraModel> _avancesObra = [];
  List<MensajeObraModel> _mensajesObra = [];
  List<AvisoCambioModel> _avisosCambio = [];
  List<SolicitudCambioModel> _solicitudesCambio = [];
  List<AlertaAdminModel> _alertasAdmin = [];
  List<EventualidadNotaModel> _eventualidadesNotas = [];
  List<SolicitudTiempoExtraModel> _solicitudesTiempoExtra = [];
  CatalogosOperacionModel _catalogos = CatalogosOperacionModel.defaults;
  ConfigNotificacionesModel _configNotificaciones =
      ConfigNotificacionesModel.defaults;
  Map<String, String> _demoPasswords = {};
  Map<String, int> _chatLastReadMs = {};
  LocationSnapshot _location = const LocationSnapshot();
  AsistenciaModel? _lastComprobante;

  StreamSubscription<bool>? _connectivitySub;
  StreamSubscription<CompanyLicenseModel>? _licenseSub;
  StreamSubscription<List<ObraModel>>? _obrasSub;
  StreamSubscription<List<EmpleadoModel>>? _empleadosSub;
  StreamSubscription<List<AsistenciaModel>>? _asistenciasSub;
  StreamSubscription<List<ActivoModel>>? _activosSub;
  StreamSubscription<List<GastoTicketModel>>? _gastosSub;
  StreamSubscription<List<AvanceObraModel>>? _avancesSub;
  StreamSubscription<List<MensajeObraModel>>? _mensajesObraSub;
  StreamSubscription<List<AvisoCambioModel>>? _avisosCambioSub;
  StreamSubscription<List<SolicitudCambioModel>>? _solicitudesSub;
  StreamSubscription<List<AlertaAdminModel>>? _alertasSub;
  StreamSubscription<CatalogosOperacionModel>? _catalogosSub;
  StreamSubscription<ConfigNotificacionesModel>? _configNotifSub;
  StreamSubscription<List<EventualidadNotaModel>>? _eventNotasSub;
  StreamSubscription<List<SolicitudTiempoExtraModel>>? _tiempoExtraSub;
  StreamSubscription<LocationSnapshot>? _locationStreamSub;
  Timer? _locationPollTimer;
  int _liveLocationListeners = 0;
  bool _isLiveLocationActive = false;
  bool _isPreviewSeeded = false;

  // -------------------- GETTERS --------------------

  bool get isInitialized => _isInitialized;
  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  bool get isDuskTheme => _isDuskTheme;
  bool get isTestMode => _isTestMode;
  String get themeName => _isDuskTheme ? 'Dusk' : 'Cosmic Light';
  bool get simulateGpsInObra => _isTestMode && _simulateGpsInObra;
  bool get isRefreshingLocation => _isRefreshingLocation;
  bool get isLiveLocationActive => _isLiveLocationActive;
  DateTime? get lastLocationUpdatedAt => _location.updatedAt;
  UserRole get currentRole => _currentRole;
  String get currentIdentity => _currentIdentity;
  String get activeObraId => _activeObraId;
  String get companyId => _companyId;
  CompanyLicenseModel get companyLicense => _companyLicense;
  bool get hasAcceptedCurrentLegalConsent =>
      _acceptedLegalVersion == LegalTextsMx.currentPolicyVersion;
  String get deviceId => _deviceId;
  String? get linkedEmpleadoId => _linkedEmpleadoId;
  EmpleadoModel? get linkedEmpleado {
    if (_linkedEmpleadoId == null || _deviceId.isEmpty) return null;
    for (final e in _empleados) {
      if (e.id == _linkedEmpleadoId &&
          e.activo &&
          (e.dispositivoVinculadoId == _deviceId ||
              e.dispositivoVinculadoId == null)) {
        return e;
      }
    }
    return null;
  }

  bool get isPersonalPhoneMode => linkedEmpleado != null;
  List<ObraModel> get obras => List.unmodifiable(_obras);
  List<EmpleadoModel> get empleados => List.unmodifiable(_empleados);
  List<AsistenciaModel> get asistencias => List.unmodifiable(_asistencias);
  List<ActivoModel> get activos => List.unmodifiable(_activos);
  List<GastoTicketModel> get gastosTickets => List.unmodifiable(_gastosTickets);
  List<AvanceObraModel> get avancesObra => List.unmodifiable(_avancesObra);
  List<MensajeObraModel> get mensajesObra => List.unmodifiable(_mensajesObra);
  List<AvisoCambioModel> get avisosCambio => List.unmodifiable(_avisosCambio);

  /// Pending mandatory read-confirmation notices for a site's Supervisor.
  List<AvisoCambioModel> avisosPendientesSupervisor(String obraId) {
    return _avisosCambio
        .where((a) => a.obraId == obraId && a.pendienteParaSupervisor)
        .toList();
  }

  /// Pending mandatory read-confirmation notices for a specific Worker.
  List<AvisoCambioModel> avisosPendientesTrabajador(String empleadoId) {
    return _avisosCambio
        .where((a) => a.empleadoId == empleadoId && a.pendienteParaTrabajador)
        .toList();
  }

  List<SolicitudCambioModel> get solicitudesCambio =>
      List.unmodifiable(_solicitudesCambio);
  List<AlertaAdminModel> get alertasAdmin => List.unmodifiable(_alertasAdmin);
  List<EventualidadNotaModel> get eventualidadesNotas =>
      List.unmodifiable(_eventualidadesNotas);
  List<SolicitudTiempoExtraModel> get solicitudesTiempoExtra =>
      List.unmodifiable(_solicitudesTiempoExtra);
  int get tiempoExtraPendienteSupervisorCount =>
      _solicitudesTiempoExtra.where((s) => s.pendienteSupervisor).length;
  int get tiempoExtraPendienteAdminCount => _solicitudesTiempoExtra
      .where((s) => s.pendienteSupervisor || s.pendienteAdmin)
      .length;
  EventualidadNotaModel? notaForEventualidad(String evId) {
    for (final n in _eventualidadesNotas) {
      if (n.eventualidadId == evId) return n;
    }
    return null;
  }

  /// Returns true if the worker already completed a regular Check-In and Check-Out today.
  bool hasCompletedRegularShiftToday(String empleadoId) {
    final now = DateTime.now();
    bool hasIn = false;
    bool hasOut = false;
    for (final a in _asistencias) {
      if (a.empleadoId == empleadoId &&
          !a.esTiempoExtra &&
          a.timestamp.year == now.year &&
          a.timestamp.month == now.month &&
          a.timestamp.day == now.day) {
        if (a.esEntrada) hasIn = true;
        if (!a.esEntrada) hasOut = true;
      }
    }
    return hasIn && hasOut;
  }

  /// Returns true if the worker currently has an open overtime Check-In today.
  bool hasOpenOvertimeToday(String empleadoId) {
    final now = DateTime.now();
    final otToday = _asistencias
        .where(
          (a) =>
              a.empleadoId == empleadoId &&
              a.esTiempoExtra &&
              a.timestamp.year == now.year &&
              a.timestamp.month == now.month &&
              a.timestamp.day == now.day,
        )
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return otToday.isNotEmpty && otToday.last.esEntrada;
  }

  int get alertasSinLeerCount => _alertasAdmin.where((a) => !a.leida).length;
  List<EmpleadoModel> get empleadosAutorizadosGastos =>
      _empleados.where((e) => e.activo && e.puedeRegistrarGastos).toList();
  CatalogosOperacionModel get catalogos => _catalogos;
  ConfigNotificacionesModel get configNotificaciones => _configNotificaciones;
  List<SolicitudCambioModel> get solicitudesPendientes =>
      _solicitudesCambio.where((s) => s.isPendiente).toList();
  int get solicitudesPendientesCount =>
      _solicitudesCambio.where((s) => s.isPendiente).length;
  List<SolicitudCambioModel> get solicitudesObraActiva =>
      _solicitudesCambio.where((s) => s.obraId == activeObra.id).toList();
  int get gastosPendientesCount =>
      _gastosTickets.where((g) => g.estado == 'Pendiente').length;
  int get pendingRetardosYContingenciasCount {
    final obraMap = {for (final o in _obras) o.id: o};
    int count = 0;
    for (final a in _asistencias) {
      final obra = obraMap[a.obraId] ?? activeObra;
      bool isLate = false;
      if (a.esEntrada && !a.esTiempoExtra) {
        final parts = obra.horaEntrada.split(':');
        final h = parts.length >= 2 ? int.tryParse(parts[0].trim()) : null;
        final m = parts.length >= 2 ? int.tryParse(parts[1].trim()) : null;
        final sched = (h == null || m == null) ? 8 * 60 : h * 60 + m;
        final actual = a.timestamp.hour * 60 + a.timestamp.minute;
        if (actual > sched + obra.toleranciaDespuesMinutos) {
          isLate = true;
        }
      }
      if (!a.requiereAuditoria && !isLate) continue;
      final evKey = a.requiereAuditoria ? 'audit_${a.id}' : 'retardo_${a.id}';
      final nota = notaForEventualidad(evKey);
      final resolved = a.estadoAuditoria == 'APROBADO' ||
          a.estadoAuditoria == 'RECHAZADO' ||
          (nota?.descartada ?? false);
      if (!resolved) count++;
    }
    return count;
  }
  int get activosConFallaCount =>
      _activos.where((a) => a.estado != 'Operativo' || a.alertaAnomalia).length;
  Map<String, String> get demoPasswords => Map.unmodifiable(_demoPasswords);
  LocationSnapshot get location => _location;
  AsistenciaModel? get lastComprobante => _lastComprobante;

  ObraModel get activeObra {
    for (final obra in _obras) {
      if (obra.id == _activeObraId) return obra;
    }
    return _obras.isNotEmpty ? _obras.first : ObraModel.defaultObra;
  }

  List<EmpleadoModel> get empleadosObraActiva {
    return _empleados
        .where((e) => e.obraId == activeObra.id && e.activo)
        .toList();
  }

  List<AsistenciaModel> get asistenciasObraActiva {
    return _asistencias.where((a) => a.obraId == activeObra.id).toList();
  }

  int get pendingSyncCount {
    return _asistencias
        .where((a) => a.hasPendingWrites)
        .length;
  }

  int get pendingAuditoriaCount {
    return _asistencias.where((a) => a.pendienteAuditoria).length;
  }

  /// Effective latitude (returns obra coordinates only when Test Mode & GPS simulation are ON).
  double? get effectiveLatitud {
    if (simulateGpsInObra) return activeObra.latitud;
    return _location.latitud;
  }

  /// Effective longitude (returns obra coordinates only when Test Mode & GPS simulation are ON).
  double? get effectiveLongitud {
    if (simulateGpsInObra) return activeObra.longitud;
    return _location.longitud;
  }

  /// Current distance in meters to the active obra using Geolocator.distanceBetween.
  double? get distanceToActiveObraMeters {
    final lat = effectiveLatitud;
    final lng = effectiveLongitud;
    if (lat == null || lng == null) return null;
    return locationService.calculateDistanceMeters(
      startLat: lat,
      startLng: lng,
      endLat: activeObra.latitud,
      endLng: activeObra.longitud,
    );
  }

  bool get isWithinGeofence {
    final dist = distanceToActiveObraMeters;
    if (dist == null) return false;
    return dist <= activeObra.radioMetros;
  }

  EmpleadoModel? getEmpleadoById(String id) {
    for (final emp in _empleados) {
      if (emp.id == id) return emp;
    }
    return null;
  }

  ObraModel? getObraById(String id) {
    for (final obra in _obras) {
      if (obra.id == id) return obra;
    }
    return null;
  }

  AsistenciaModel? getLastAsistenciaToday(String empleadoId) {
    final now = DateTime.now();
    for (final a in _asistencias) {
      if (a.empleadoId == empleadoId &&
          a.timestamp.year == now.year &&
          a.timestamp.month == now.month &&
          a.timestamp.day == now.day) {
        return a;
      }
    }
    return null;
  }

  int get trabajadoresPresentesHoyObraActiva {
    final now = DateTime.now();
    final presentIds = <String>{};
    for (final a in _asistencias) {
      if (a.obraId == activeObra.id &&
          a.timestamp.year == now.year &&
          a.timestamp.month == now.month &&
          a.timestamp.day == now.day &&
          a.esEntrada) {
        presentIds.add(a.empleadoId);
      }
    }
    return presentIds.length;
  }

  int get asistenciasHoyGlobal {
    final now = DateTime.now();
    return _asistencias
        .where(
          (a) =>
              a.timestamp.year == now.year &&
              a.timestamp.month == now.month &&
              a.timestamp.day == now.day,
        )
        .length;
  }

  // -------------------- INITIALIZATION --------------------

  Future<void> initialize() async {
    if (_isInitialized) return;

    // 1. Ensure default SHA-256 PIN hash & load local cache immediately (offline-first).
    await cacheService.ensureDefaultPinHash();
    _deviceId = await cacheService.getOrCreateDeviceId();
    _linkedEmpleadoId = await cacheService.loadLinkedEmpleadoId();
    _acceptedLegalVersion = await cacheService.loadAcceptedLegalVersion();
    _isDuskTheme = await cacheService.loadIsDuskTheme();
    AppTheme.setDusk(_isDuskTheme);
    _isTestMode = await cacheService.loadTestMode();
    _simulateGpsInObra = _isTestMode ? await cacheService.loadSimulateGps() : false;
    _demoPasswords = await cacheService.loadDemoPasswords();
    _chatLastReadMs = await cacheService.loadChatLastReadMap();

    final cachedObras = await cacheService.loadObras();
    if (cachedObras.isNotEmpty) _obras = cachedObras;
    final cachedEmpleados = await cacheService.loadEmpleados();
    if (cachedEmpleados.isNotEmpty) _empleados = cachedEmpleados;
    final cachedAsistencias = await cacheService.loadAsistencias();
    if (cachedAsistencias.isNotEmpty) _asistencias = cachedAsistencias;

    // 2. Connectivity monitoring
    _isOnline = await connectivityService.checkIsOnline();
    _connectivitySub = connectivityService.onStatusChanged.listen((online) {
      if (_isOnline != online) {
        _isOnline = online;
        notifyListeners();
        if (online) {
          unawaited(sincronizarAhora());
        }
      }
    });

    // 3. Always start in logged-out login index state on mobile.
    // On Web (embedded Dev Android Emulator), NEVER call FirebaseAuth signOut/signIn
    // because the iframe shares IndexedDB with the parent Web Dashboard!
    if (!kIsWeb) {
      await authService.signOutToKiosco();
    }
    _currentRole = UserRole.kiosco;
    _currentIdentity = 'Trabajador';

    // 4. Seed initial obra/workers if empty in Firestore (mobile only)
    if (!kIsWeb) {
      await firestoreService.seedInitialDataIfNeeded();
    }

    // 5. Subscribe to real-time Firestore streams (backed by offline persistence)
    _subscribeFirestoreStreams();

    // 6. Initial GPS fetch (non-blocking if slow)
    unawaited(refreshLocation());

    _isInitialized = true;
    notifyListeners();
  }

  /// Cancels any previous Firestore listeners and re-subscribes cleanly for the
  /// active auth session / role. Prevents streams from staying permanently dead
  /// after `signOut()` or initial anonymous `PERMISSION_DENIED` on admin collections.
  void _subscribeFirestoreStreams() {
    _licenseSub?.cancel();
    _obrasSub?.cancel();
    _empleadosSub?.cancel();
    _asistenciasSub?.cancel();
    _activosSub?.cancel();
    _gastosSub?.cancel();
    _avancesSub?.cancel();
    _mensajesObraSub?.cancel();
    _avisosCambioSub?.cancel();
    _solicitudesSub?.cancel();
    _catalogosSub?.cancel();
    _alertasSub?.cancel();
    _configNotifSub?.cancel();
    _eventNotasSub?.cancel();
    _tiempoExtraSub?.cancel();

    _licenseSub = firestoreService.watchCompanyLicense(_companyId).listen(
      (lic) {
        _companyLicense = lic;
        notifyListeners();
      },
      onError: (_) {},
    );

    _obrasSub = firestoreService.watchObras().listen(
      (list) {
        if (list.isNotEmpty) {
          _obras = list;
          cacheService.saveObras(list);
          notifyListeners();
        }
      },
      onError: (_) {},
    );

    _empleadosSub = firestoreService.watchEmpleados().listen(
      (list) {
        if (list.isNotEmpty) {
          _empleados = list;
          cacheService.saveEmpleados(list);
          // Reconcile 1-to-1 personal phone binding with Firestore authority.
          if (_deviceId.isNotEmpty) {
            final serverBound = list.cast<EmpleadoModel?>().firstWhere(
              (e) => e?.dispositivoVinculadoId == _deviceId,
              orElse: () => null,
            );
            if (serverBound != null && _linkedEmpleadoId != serverBound.id) {
              _linkedEmpleadoId = serverBound.id;
              unawaited(cacheService.saveLinkedEmpleadoId(serverBound.id));
            } else if (_linkedEmpleadoId != null) {
              final currentLinked = list.cast<EmpleadoModel?>().firstWhere(
                (e) => e?.id == _linkedEmpleadoId,
                orElse: () => null,
              );
              if (currentLinked == null ||
                  currentLinked.dispositivoVinculadoId != _deviceId) {
                _linkedEmpleadoId = null;
                unawaited(cacheService.saveLinkedEmpleadoId(null));
              }
            }
          }
          notifyListeners();
        } else if (_empleados.isEmpty) {
          notifyListeners();
        }
      },
      onError: (_) {},
    );

    _asistenciasSub = firestoreService.watchAsistencias().listen(
      (list) {
        _asistencias = list;
        cacheService.saveAsistencias(list);
        notifyListeners();
      },
      onError: (_) {},
    );

    _gastosSub = firestoreService.watchGastosTickets().listen(
      (list) {
        _gastosTickets = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _solicitudesSub = firestoreService.watchSolicitudesCambio().listen(
      (list) {
        _solicitudesCambio = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _catalogosSub = firestoreService.watchCatalogosOperacion().listen(
      (cat) {
        _catalogos = cat;
        notifyListeners();
      },
      onError: (_) {},
    );

    _eventNotasSub = firestoreService.watchEventualidadesNotas().listen(
      (list) {
        _eventualidadesNotas = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _tiempoExtraSub = firestoreService.watchSolicitudesTiempoExtra().listen(
      (list) {
        _solicitudesTiempoExtra = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _avancesSub = firestoreService.watchAvancesObra().listen(
      (list) {
        _avancesObra = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _mensajesObraSub = firestoreService.watchMensajesObra().listen(
      (list) {
        _mensajesObra = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    _avisosCambioSub = firestoreService.watchAvisosCambio().listen(
      (list) {
        _avisosCambio = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    // Admin-only collections (protected by isAdminOrDev() in firestore.rules)
    if (_currentRole == UserRole.admin || kIsWeb) {
      _activosSub = firestoreService.watchActivos().listen(
        (list) {
          _activos = list;
          notifyListeners();
        },
        onError: (_) {},
      );

      _alertasSub = firestoreService.watchAlertasAdmin().listen(
        (list) {
          _alertasAdmin = list;
          notifyListeners();
        },
        onError: (_) {},
      );

      _configNotifSub = firestoreService.watchConfigNotificaciones().listen(
        (cfg) {
          _configNotificaciones = cfg;
          notifyListeners();
        },
        onError: (_) {},
      );
    }
  }

  // -------------------- LOCATION / GEOFENCE --------------------

  Future<void> refreshLocation({bool silent = false}) async {
    if (_isRefreshingLocation) return;
    _isRefreshingLocation = true;
    if (!silent) notifyListeners();

    final snap = await locationService.getCurrentLocation();
    // Preserve previous valid coordinates during transient silent polling errors
    if (snap.hasCoordinates || !silent || !_location.hasCoordinates) {
      _location = snap;
    }
    _isRefreshingLocation = false;
    notifyListeners();
  }

  /// Starts live GPS updates (stream + 5s auto-refresh fallback) while a worker
  /// check-in view is open. Ref-counted so nested screens share one stream.
  void startLiveLocationTracking() {
    _liveLocationListeners++;
    if (_isPreviewSeeded) {
      if (!_isLiveLocationActive) {
        _isLiveLocationActive = true;
        notifyListeners();
      }
      return;
    }
    if (_liveLocationListeners > 1 && _isLiveLocationActive) return;

    _isLiveLocationActive = true;
    notifyListeners();

    unawaited(refreshLocation(silent: false));

    _locationStreamSub?.cancel();
    _locationStreamSub = locationService
        .watchLocation(distanceFilterMeters: 2)
        .listen(
      (snap) {
        if (!_isLiveLocationActive) return;
        if (snap.hasCoordinates || !_location.hasCoordinates) {
          _location = snap;
          notifyListeners();
        }
      },
      onError: (_) {},
    );

    _locationPollTimer?.cancel();
    _locationPollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_isLiveLocationActive || simulateGpsInObra || _isRefreshingLocation) {
        return;
      }
      final updated = _location.updatedAt;
      final stale = updated == null ||
          DateTime.now().difference(updated) >= const Duration(seconds: 4);
      if (stale) {
        unawaited(refreshLocation(silent: true));
      }
    });
  }

  /// Releases one live GPS tracking reference and stops stream/timer when zero.
  void stopLiveLocationTracking() {
    if (_liveLocationListeners > 0) {
      _liveLocationListeners--;
    }
    if (_liveLocationListeners > 0) return;

    _locationStreamSub?.cancel();
    _locationStreamSub = null;
    _locationPollTimer?.cancel();
    _locationPollTimer = null;
    if (_isLiveLocationActive) {
      _isLiveLocationActive = false;
      notifyListeners();
    }
  }

  Future<void> setTestMode(bool enabled) async {
    if (_isTestMode == enabled) return;
    _isTestMode = enabled;
    if (!enabled && _simulateGpsInObra) {
      _simulateGpsInObra = false;
      await cacheService.saveSimulateGps(false);
    }
    notifyListeners();
    await cacheService.saveTestMode(enabled);
  }

  Future<void> toggleSimulateGps(bool enabled) async {
    if (!_isTestMode && enabled) return;
    _simulateGpsInObra = enabled;
    await cacheService.saveSimulateGps(enabled);
    notifyListeners();
  }

  void setActiveObra(String obraId) {
    _activeObraId = obraId;
    notifyListeners();
  }

  // -------------------- AUTH / RBAC --------------------

  Future<AuthResult> loginWithPin(String pin) async {
    final result = await authService.signInWithPin(pin);
    if (result.success) {
      _currentRole = result.role;
      _currentIdentity = result.displayIdentity ?? 'Supervisor (PIN)';
      _subscribeFirestoreStreams();
      notifyListeners();
    }
    return result;
  }

  Future<AuthResult> loginWithEmailPassword(
    String email,
    String password, {
    UserRole? expectedRole,
  }) async {
    final result = await authService.signInWithEmailPassword(
      email: email,
      password: password,
      expectedRole: expectedRole,
    );
    if (result.success) {
      _currentRole = result.role;
      _currentIdentity = result.displayIdentity ?? email;
      if (_isTestMode) {
        await saveDemoPassword(email, password);
      }
      _subscribeFirestoreStreams();
      notifyListeners();
    }
    return result;
  }

  Future<void> saveDemoPassword(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    await cacheService.saveDemoPassword(cleanEmail, password);
    _demoPasswords = {
      ..._demoPasswords,
      cleanEmail: password,
    };
    notifyListeners();
  }

  /// Manually forces Firestore synchronization and flushes offline pending writes.
  Future<({bool success, String message})> sincronizarAhora() async {
    if (_isSyncing) {
      return (success: false, message: 'Sincronización ya en progreso...');
    }

    _isSyncing = true;
    notifyListeners();

    try {
      final online = await connectivityService.checkIsOnline();
      _isOnline = online;
      if (!online) {
        _isSyncing = false;
        notifyListeners();
        return (
          success: false,
          message:
              'Sin conexión a internet. Los registros permanecen seguros en cola local.',
        );
      }

      await authService.ensureAnonymousSession();
      _subscribeFirestoreStreams();
      final result = await firestoreService.forceSyncWithServer(
        isAdmin: _currentRole == UserRole.admin,
      );

      if (result.obras.isNotEmpty) {
        _obras = result.obras;
        await cacheService.saveObras(_obras);
      }
      if (result.empleados.isNotEmpty) {
        _empleados = result.empleados;
        await cacheService.saveEmpleados(_empleados);
      }
      _asistencias = result.asistencias;
      await cacheService.saveAsistencias(_asistencias);
      _solicitudesCambio = result.solicitudesCambio;
      _solicitudesTiempoExtra = result.solicitudesTiempoExtra;
      _gastosTickets = result.gastosTickets;

      _isSyncing = false;
      notifyListeners();
      return (
        success: true,
        message:
            'Sincronización completada con Cloud Firestore ($pendingSyncCount pendientes).',
      );
    } catch (e) {
      _isSyncing = false;
      notifyListeners();
      return (
        success: false,
        message:
            'No se pudo completar la sincronización ahora. Verifica tu señal o intenta de nuevo.',
      );
    }
  }

  /// Local-only role switch used exclusively inside the Web Dev Android Emulator
  /// so testing Supervisor / Admin screens never touches FirebaseAuth or signs out
  /// the parent Web Dashboard.
  void enterEmulatorRole(UserRole role) {
    if (!kIsWeb) return;
    _currentRole = role;
    _currentIdentity = switch (role) {
      UserRole.admin => 'Admin (Emulador)',
      UserRole.supervisor => 'Supervisor (Emulador)',
      UserRole.dev => 'Dev (Emulador)',
      UserRole.kiosco => 'Trabajador',
    };
    _subscribeFirestoreStreams();
    notifyListeners();
  }

  Future<void> logoutToKiosco() async {
    if (!kIsWeb) {
      await firestoreService.flushPendingWrites();
      await authService.signOutToKiosco();
    }
    _currentRole = UserRole.kiosco;
    _currentIdentity = 'Trabajador';
    _subscribeFirestoreStreams();
    notifyListeners();
  }

  // -------------------- ATTENDANCE REGISTRATION --------------------

  Future<AsistenciaModel> registrarAsistencia({
    required EmpleadoModel empleado,
    required String tipo,
    required double confianzaFacial,
    bool requiereAuditoria = false,
    String? motivoExcepcion,
    String? fotoEvidenciaBase64,
    String metodoVerificacion = 'FACIAL_1A1',
    bool esTiempoExtra = false,
  }) async {
    if (_isSubmittingAttendance) {
      throw StateError('Ya hay un registro de asistencia en curso.');
    }
    if (!_companyLicense.isValidForOperations) {
      throw StateError(
        'La licencia empresarial está inactiva o vencida. Contacta al Administrador de tu empresa.',
      );
    }

    final now = DateTime.now();
    final antiSpamKey =
        '${empleado.id}|${tipo.toUpperCase()}|${esTiempoExtra ? 'EX' : 'RG'}';
    final lastMark = _recentAttendanceMarks[antiSpamKey];
    if (lastMark != null && now.difference(lastMark).inSeconds < 45) {
      throw StateError(
        'Este registro ya fue enviado hace unos segundos. Espera un momento para evitar duplicados.',
      );
    }

    _isSubmittingAttendance = true;
    try {
      final obra = getObraById(empleado.obraId) ?? activeObra;
      final lat = effectiveLatitud ?? obra.latitud;
      final lng = effectiveLongitud ?? obra.longitud;
      final dist = distanceToActiveObraMeters ?? 0.0;
      final syncStatus = _isOnline ? 'SINCRONIZADO' : 'PENDIENTE_SYNC';
      final cleanReason = motivoExcepcion != null
          ? SecuritySanitizer.sanitizeText(motivoExcepcion, maxLength: 450)
          : null;
      final idempotencyKey = SecuritySanitizer.buildAttendanceIdempotencyId(
        companyId: _companyId,
        empleadoId: empleado.id,
        tipo: tipo,
        utcTime: now.toUtc(),
        esTiempoExtra: esTiempoExtra,
      );

      final origen =
          (_linkedEmpleadoId != null && _linkedEmpleadoId == empleado.id)
              ? 'PERSONAL'
              : 'KIOSCO';

      final draft = AsistenciaModel(
        id: idempotencyKey,
        companyId: _companyId,
        empleadoId: empleado.id,
        empleadoNombre: SecuritySanitizer.sanitizeText(
          empleado.nombre,
          maxLength: 140,
        ),
        obraId: obra.id,
        tipo: tipo,
        timestamp: now,
        timezoneOffsetMinutes: now.timeZoneOffset.inMinutes,
        idempotencyKey: idempotencyKey,
        latitud: lat,
        longitud: lng,
        distanciaMetros: dist,
        confianzaFacial: confianzaFacial,
        estadoSync: syncStatus,
        hasPendingWrites: !_isOnline,
        requiereAuditoria: requiereAuditoria,
        estadoAuditoria: requiereAuditoria ? 'PENDIENTE_AUDITORIA' : null,
        motivoExcepcion: cleanReason,
        fotoEvidenciaBase64: fotoEvidenciaBase64,
        metodoVerificacion: metodoVerificacion,
        origenDispositivo: origen,
        esTiempoExtra: esTiempoExtra,
      );

      final saved = await firestoreService.createAsistencia(
        draft,
        useServerTimestamp: true,
      );
      _recentAttendanceMarks[antiSpamKey] = now;
      _lastComprobante = saved;

      // Optimistic local cache update in case stream hasn't emitted yet
      if (!_asistencias.any((a) => a.id == saved.id)) {
        _asistencias = [saved, ..._asistencias];
        await cacheService.saveAsistencias(_asistencias);
      }

      // Automatic Overtime Detection (Explicit Overtime Check-Out OR Regular Check-Out > 30 min after horaSalida)
      if (tipo.toUpperCase() == 'SALIDA') {
        final dateKey =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final realHhmm =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

        if (esTiempoExtra) {
          final otStart = _asistencias
              .where(
                (a) =>
                    a.empleadoId == empleado.id &&
                    a.esTiempoExtra &&
                    a.esEntrada &&
                    a.timestamp.year == now.year &&
                    a.timestamp.month == now.month &&
                    a.timestamp.day == now.day,
              )
              .toList()
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
          final double extraHrs = otStart.isNotEmpty
              ? (now.difference(otStart.last.timestamp).inMinutes / 60.0)
                  .clamp(0.25, 24.0)
              : 1.0;
          await firestoreService.crearSolicitudTiempoExtra(
            SolicitudTiempoExtraModel(
              id: '',
              empleadoId: empleado.id,
              empleadoNombre: empleado.nombre,
              obraId: obra.id,
              fechaClave: dateKey,
              horasExtra: double.parse(extraHrs.toStringAsFixed(2)),
              origen: 'EXPLICITO',
              estado: 'PENDIENTE_SUPERVISOR',
              horaSalidaEsperada: obra.horaSalida,
              horaSalidaReal: realHhmm,
              asistenciaId: saved.id,
              creadoEn: now,
              actualizadoEn: now,
            ),
          );
        } else {
          final parts = obra.horaSalida.split(':');
          final schedExitMin = parts.length >= 2
              ? ((int.tryParse(parts[0].trim()) ?? 17) * 60 +
                  (int.tryParse(parts[1].trim()) ?? 0))
              : 17 * 60;
          final actualMin = now.hour * 60 + now.minute;
          final extraMin = actualMin - schedExitMin;
          if (extraMin > 30) {
            final extraHrs = (extraMin / 60.0).clamp(0.5, 24.0);
            await firestoreService.crearSolicitudTiempoExtra(
              SolicitudTiempoExtraModel(
                id: '',
                empleadoId: empleado.id,
                empleadoNombre: empleado.nombre,
                obraId: obra.id,
                fechaClave: dateKey,
                horasExtra: double.parse(extraHrs.toStringAsFixed(2)),
                origen: 'DETECTADO_SALIDA_TARDIA',
                estado: 'PENDIENTE_SUPERVISOR',
                horaSalidaEsperada: obra.horaSalida,
                horaSalidaReal: realHhmm,
                asistenciaId: saved.id,
                creadoEn: now,
                actualizadoEn: now,
              ),
            );
          }
        }
      }

      notifyListeners();
      return saved;
    } finally {
      _isSubmittingAttendance = false;
    }
  }

  // -------------------- 1-TO-1 PERSONAL PHONE BINDING --------------------

  /// Binds this physical device 1-to-1 to the given worker.
  /// Returns null on success or a Spanish error message if already bound elsewhere.
  Future<String?> vincularEsteCelular(EmpleadoModel empleado) async {
    if (_deviceId.isEmpty) {
      _deviceId = await cacheService.getOrCreateDeviceId();
    }
    if (empleado.tieneDispositivoVinculado &&
        empleado.dispositivoVinculadoId != _deviceId) {
      return 'Este perfil ya está vinculado a otro celular. Pide al Administrador que lo desvincule en RH.';
    }
    // Prevent linking two different profiles on the same personal phone
    for (final other in _empleados) {
      if (other.id != empleado.id &&
          other.dispositivoVinculadoId == _deviceId) {
        return 'Este celular ya está vinculado a ${other.nombre}. Pide al Administrador desvincularlo primero.';
      }
    }

    final label = kIsWeb
        ? 'Navegador Web'
        : 'Celular personal (${defaultTargetPlatform.name})';

    try {
      await firestoreService.bindDeviceToEmpleado(
        empleadoId: empleado.id,
        deviceId: _deviceId,
        deviceLabel: label,
      );
      _linkedEmpleadoId = empleado.id;
      await cacheService.saveLinkedEmpleadoId(empleado.id);
      _empleados = _empleados
          .map(
            (e) => e.id == empleado.id
                ? e.copyWith(
                    dispositivoVinculadoId: _deviceId,
                    dispositivoVinculadoNombre: label,
                    dispositivoVinculadoFecha: DateTime.now(),
                  )
                : e,
          )
          .toList();
      await cacheService.saveEmpleados(_empleados);
      notifyListeners();
      return null;
    } catch (_) {
      return 'No se pudo vincular el celular. Verifica conexión o contacta al Administrador.';
    }
  }

  /// Admin-only: releases a worker's bound personal phone so they can link a new device.
  Future<void> desvincularDispositivoEmpleado(EmpleadoModel empleado) async {
    await firestoreService.unbindDeviceFromEmpleado(empleado.id);
    if (_linkedEmpleadoId == empleado.id) {
      _linkedEmpleadoId = null;
      await cacheService.saveLinkedEmpleadoId(null);
    }
    _empleados = _empleados
        .map(
          (e) => e.id == empleado.id
              ? e.copyWith(clearDispositivoVinculado: true)
              : e,
        )
        .toList();
    await cacheService.saveEmpleados(_empleados);
    notifyListeners();
  }

  Future<void> guardarConfigNotificaciones(
    ConfigNotificacionesModel config,
  ) async {
    await firestoreService.saveConfigNotificaciones(
      config,
      actualizadoPor: _currentIdentity,
    );
    _configNotificaciones = config;
    notifyListeners();
  }

  /// Appends an operational timeline event to an asset and optionally creates
  /// a linked expense request or purchase ticket in `gastos_tickets`.
  Future<void> registrarEventoActivo({
    required ActivoModel activo,
    required String tipo,
    required String descripcion,
    String? nuevoEstado,
    String? nuevoResponsableId,
    String? nuevoResponsableNombre,
    double? montoSolicitud,
    String? tipoGasto, // PETICION_DINERO | TICKET_COMPRA
    String? fotoTicketBase64,
    bool requiereFactura = false,
  }) async {
    final now = DateTime.now();
    final entry = BitacoraActivo(
      id: 'ev_${now.millisecondsSinceEpoch}',
      tipo: tipo,
      descripcion: descripcion.trim(),
      kilometraje: activo.kilometrajeActual,
      costo: montoSolicitud,
      fechaIso: now.toIso8601String(),
    );

    final updated = activo.copyWith(
      estado: nuevoEstado ?? activo.estado,
      responsableId: nuevoResponsableId ?? activo.responsableId,
      responsableNombre: nuevoResponsableNombre ?? activo.responsableNombre,
      fallasActuales: tipo == 'Falla' ? descripcion.trim() : activo.fallasActuales,
      historial: [entry, ...activo.historial].take(120).toList(),
      actualizadoEn: now,
    );
    await guardarActivo(updated);

    if (montoSolicitud != null && montoSolicitud > 0 && tipoGasto != null) {
      await crearGastoTicket(
        GastoTicketModel(
          id: '',
          empleadoId: nuevoResponsableId ?? activo.responsableId ?? 'admin',
          empleadoNombre: nuevoResponsableNombre ??
              activo.responsableNombre ??
              _currentIdentity,
          obraId: activo.obraId,
          concepto: '${activo.nombre}: ${descripcion.trim()}',
          categoria: 'Refacción',
          monto: montoSolicitud,
          requiereFactura: requiereFactura,
          fotoTicketBase64: fotoTicketBase64,
          fecha: now,
          activoId: activo.id,
          activoNombre: activo.nombre,
          tipoGasto: tipoGasto,
        ),
      );
    }
  }

  // -------------------- CRUD: EMPLEADOS --------------------

  Future<EmpleadoModel> crearEmpleado({
    required String nombre,
    required String puesto,
    required String cuadrilla,
    required String obraId,
    bool perfilFacialRegistrado = true,
    String? fotoBase64,
    List<double>? faceDescriptor,
    List<List<double>>? faceTemplates,
  }) async {
    final activeCount = _empleados.where((e) => e.activo).length;
    if (!_companyLicense.canAddEmployee(activeCount)) {
      throw StateError(
        'Límite de licencia B2B alcanzado (${_companyLicense.maxEmployees} colaboradores activos) o suscripción inactiva.',
      );
    }
    final cleanNombre = SecuritySanitizer.sanitizeText(nombre, maxLength: 100);
    final cleanPuesto = SecuritySanitizer.sanitizeText(puesto, maxLength: 80);
    final cleanCuadrilla =
        SecuritySanitizer.sanitizeText(cuadrilla, maxLength: 80);
    final draft = EmpleadoModel(
      id: '',
      nombre: cleanNombre,
      puesto: cleanPuesto,
      cuadrilla: cleanCuadrilla,
      obraId: obraId,
      activo: true,
      perfilFacialRegistrado: perfilFacialRegistrado,
      fotoBase64: fotoBase64,
      faceDescriptor: faceDescriptor,
      faceTemplates: faceTemplates,
      fechaAlta: DateTime.now(),
    );
    final created = await firestoreService.createEmpleado(draft);
    if (!_empleados.any((e) => e.id == created.id)) {
      _empleados = [..._empleados, created]
        ..sort((a, b) => a.nombre.compareTo(b.nombre));
      await cacheService.saveEmpleados(_empleados);
      notifyListeners();
    }
    return created;
  }

  static List<String> buildObraDiff(ObraModel prev, ObraModel next) {
    final diffs = <String>[];
    if (prev.nombre.trim() != next.nombre.trim()) {
      diffs.add('Nombre: "${prev.nombre}" → "${next.nombre}"');
    }
    if ((prev.latitud - next.latitud).abs() > 0.00001 ||
        (prev.longitud - next.longitud).abs() > 0.00001) {
      diffs.add(
        'Ubicación Check-In actualizada (${next.latitud.toStringAsFixed(5)}, ${next.longitud.toStringAsFixed(5)})',
      );
    }
    if (prev.radioMetros.round() != next.radioMetros.round()) {
      diffs.add(
        'Radio de geocerca: ${prev.radioMetros.round()} m → ${next.radioMetros.round()} m',
      );
    }
    if (prev.horaEntrada != next.horaEntrada ||
        prev.horaSalida != next.horaSalida) {
      diffs.add(
        'Horario laboral: ${prev.horaEntrada}–${prev.horaSalida} → ${next.horaEntrada}–${next.horaSalida}',
      );
    }
    if (prev.toleranciaAntesMinutos != next.toleranciaAntesMinutos ||
        prev.toleranciaDespuesMinutos != next.toleranciaDespuesMinutos) {
      diffs.add(
        'Tolerancia Check-In: -${prev.toleranciaAntesMinutos}/+${prev.toleranciaDespuesMinutos} min → -${next.toleranciaAntesMinutos}/+${next.toleranciaDespuesMinutos} min',
      );
    }
    return diffs;
  }

  static List<String> buildEmpleadoDiff(
    EmpleadoModel prev,
    EmpleadoModel next, {
    String? prevObraNombre,
    String? nextObraNombre,
  }) {
    final diffs = <String>[];
    if (prev.obraId != next.obraId) {
      diffs.add(
        'Obra asignada: ${prevObraNombre ?? prev.obraId} → ${nextObraNombre ?? next.obraId}',
      );
    }
    if (prev.puesto.trim() != next.puesto.trim()) {
      diffs.add('Puesto: ${prev.puesto} → ${next.puesto}');
    }
    if (prev.cuadrilla.trim() != next.cuadrilla.trim()) {
      diffs.add('Cuadrilla: ${prev.cuadrilla} → ${next.cuadrilla}');
    }
    if ((prev.jornada ?? '').trim() != (next.jornada ?? '').trim()) {
      final before = (prev.jornada ?? '').trim().isEmpty
          ? 'Horario de obra'
          : prev.jornada!.trim();
      final after = (next.jornada ?? '').trim().isEmpty
          ? 'Horario de obra'
          : next.jornada!.trim();
      diffs.add('Turno: $before → $after');
    }
    if (prev.activo != next.activo) {
      diffs.add(
        'Estatus laboral: ${prev.activo ? 'Activo' : 'Inactivo'} → ${next.activo ? 'Activo' : 'Inactivo'}',
      );
    }
    if (prev.puedeRegistrarGastos != next.puedeRegistrarGastos) {
      diffs.add(
        'Permiso de gastos: ${next.puedeRegistrarGastos ? 'Habilitado' : 'Deshabilitado'}',
      );
    }
    if (prev.salarioDiario != next.salarioDiario && next.salarioDiario != null) {
      diffs.add(
        'Salario diario actualizado a \$${next.salarioDiario!.toStringAsFixed(0)} MXN',
      );
    }
    if (prev.pagoSemanal != next.pagoSemanal && next.pagoSemanal != null) {
      diffs.add(
        'Pago semanal actualizado a \$${next.pagoSemanal!.toStringAsFixed(0)} MXN',
      );
    }
    if ((prev.telefono ?? '').trim() != (next.telefono ?? '').trim()) {
      diffs.add('Teléfono actualizado en expediente RH');
    }
    if ((prev.numeroImss ?? '').trim() != (next.numeroImss ?? '').trim()) {
      diffs.add('Número IMSS actualizado en expediente RH');
    }
    if (prev.dispositivoVinculadoId != null &&
        next.dispositivoVinculadoId == null) {
      diffs.add('Dispositivo personal desvinculado por Administración');
    }
    return diffs;
  }

  Future<void> actualizarEmpleado(
    EmpleadoModel empleado, {
    bool emitirAviso = true,
  }) async {
    final idx = _empleados.indexWhere((e) => e.id == empleado.id);
    final prev = idx != -1 ? _empleados[idx] : null;
    await firestoreService.updateEmpleado(empleado);
    if (idx != -1) {
      final copy = [..._empleados];
      copy[idx] = empleado;
      _empleados = copy;
      await cacheService.saveEmpleados(_empleados);
      notifyListeners();
    }
    if (emitirAviso && prev != null && _currentRole == UserRole.admin) {
      final prevObra = getObraById(prev.obraId)?.nombre;
      final nextObra = getObraById(empleado.obraId)?.nombre;
      final diffs = buildEmpleadoDiff(
        prev,
        empleado,
        prevObraNombre: prevObra,
        nextObraNombre: nextObra,
      );
      if (diffs.isNotEmpty) {
        await _emitirAvisoCambioSeguro(
          AvisoCambioModel(
            id: '',
            tipo: 'EMPLEADO_CAMBIO',
            obraId: empleado.obraId,
            obraNombre: nextObra ?? empleado.obraId,
            empleadoId: empleado.id,
            empleadoNombre: empleado.nombre,
            titulo: 'Actualización de perfil laboral',
            detalles: diffs,
            creadoPor: 'Administrador',
            fecha: DateTime.now(),
            requiereSupervisor: true,
            requiereTrabajador: true,
          ),
        );
      }
    }
  }

  Future<void> eliminarEmpleado(String empleadoId) async {
    await firestoreService.deleteEmpleado(empleadoId);
    _empleados = _empleados.where((e) => e.id != empleadoId).toList();
    await cacheService.saveEmpleados(_empleados);
    notifyListeners();
  }

  // -------------------- CRUD: OBRAS --------------------

  Future<void> guardarObra(
    ObraModel obra, {
    bool emitirAviso = true,
  }) async {
    final idx = _obras.indexWhere((o) => o.id == obra.id);
    final prev = idx != -1 ? _obras[idx] : null;
    await firestoreService.saveObra(obra);
    if (idx != -1) {
      final copy = [..._obras];
      copy[idx] = obra;
      _obras = copy;
    } else if (obra.id.isNotEmpty) {
      _obras = [..._obras, obra];
    }
    await cacheService.saveObras(_obras);
    notifyListeners();

    if (emitirAviso && prev != null && _currentRole == UserRole.admin) {
      final diffs = buildObraDiff(prev, obra);
      if (diffs.isNotEmpty) {
        await _emitirAvisoCambioSeguro(
          AvisoCambioModel(
            id: '',
            tipo: 'OBRA_CAMBIO',
            obraId: obra.id,
            obraNombre: obra.nombre,
            titulo: 'Cambios en configuración de obra',
            detalles: diffs,
            creadoPor: 'Administrador',
            fecha: DateTime.now(),
            requiereSupervisor: true,
            requiereTrabajador: false,
          ),
        );
      }
    }
  }

  Future<void> _emitirAvisoCambioSeguro(AvisoCambioModel aviso) async {
    try {
      await authService.ensureSignedInForWrite();
      final saved = await firestoreService.createAvisoCambio(aviso);
      if (!_avisosCambio.any((a) => a.id == saved.id)) {
        _avisosCambio = [saved, ..._avisosCambio];
        notifyListeners();
      }
    } catch (_) {
      // Non-fatal: primary record already saved.
    }
  }

  Future<void> confirmarLecturaAvisoSupervisor(String avisoId) async {
    await authService.ensureSignedInForWrite();
    await firestoreService.marcarAvisoLeidoSupervisor(avisoId);
    _avisosCambio = _avisosCambio
        .map(
          (a) => a.id == avisoId
              ? a.copyWith(
                  leidoPorSupervisor: true,
                  fechaLecturaSupervisor: DateTime.now(),
                )
              : a,
        )
        .toList();
    notifyListeners();
  }

  Future<void> confirmarLecturaAvisoTrabajador(String avisoId) async {
    await authService.ensureSignedInForWrite();
    await firestoreService.marcarAvisoLeidoTrabajador(avisoId);
    _avisosCambio = _avisosCambio
        .map(
          (a) => a.id == avisoId
              ? a.copyWith(
                  leidoPorTrabajador: true,
                  fechaLecturaTrabajador: DateTime.now(),
                )
              : a,
        )
        .toList();
    notifyListeners();
  }

  Future<void> eliminarObra(String obraId) async {
    if (_obras.length <= 1) return;
    await firestoreService.deleteObra(obraId);
    _obras = _obras.where((o) => o.id != obraId).toList();
    if (_activeObraId == obraId && _obras.isNotEmpty) {
      _activeObraId = _obras.first.id;
    }
    await cacheService.saveObras(_obras);
    notifyListeners();
  }

  // -------------------- CRUD: CATÁLOGOS MAESTROS (ADMIN) --------------------

  Future<void> guardarCatalogosOperacion(
    CatalogosOperacionModel catalogos,
  ) async {
    await firestoreService.saveCatalogosOperacion(
      catalogos,
      actualizadoPor: _currentIdentity,
    );
    _catalogos = catalogos;
    notifyListeners();
  }

  // -------------------- CRUD: ASISTENCIAS (ADMIN) --------------------

  Future<void> actualizarAsistenciaConAuditoria({
    required AsistenciaModel asistencia,
    required String nuevoTipo,
    required DateTime nuevoTimestamp,
    required String motivoAuditoria,
  }) async {
    final editor = _currentIdentity.isNotEmpty
        ? _currentIdentity
        : 'admin@constructcheck.mx';
    await firestoreService.updateAsistenciaAudited(
      original: asistencia,
      newTipo: nuevoTipo,
      newTimestamp: nuevoTimestamp,
      editadoPor: editor,
      motivoAuditoria: motivoAuditoria,
    );
    final idx = _asistencias.indexWhere((a) => a.id == asistencia.id);
    if (idx != -1) {
      final copy = [..._asistencias];
      copy[idx] = asistencia.copyWith(
        tipo: nuevoTipo,
        timestamp: nuevoTimestamp,
        editadoPor: editor,
        motivoAuditoria: motivoAuditoria.trim(),
        fechaEdicion: DateTime.now(),
      );
      _asistencias = copy;
      await cacheService.saveAsistencias(_asistencias);
      notifyListeners();
    }
  }

  Future<void> resolverAuditoriaExcepcion({
    required AsistenciaModel asistencia,
    required bool aprobar,
    required String motivoAuditoria,
  }) async {
    final editor = _currentIdentity.isNotEmpty
        ? _currentIdentity
        : 'admin@constructcheck.mx';
    final nuevoEstado = aprobar ? 'APROBADO' : 'RECHAZADO';
    await firestoreService.resolverAuditoriaExcepcion(
      original: asistencia,
      estadoAuditoria: nuevoEstado,
      editadoPor: editor,
      motivoAuditoria: motivoAuditoria,
    );
    final idx = _asistencias.indexWhere((a) => a.id == asistencia.id);
    if (idx != -1) {
      final copy = [..._asistencias];
      copy[idx] = asistencia.copyWith(
        estadoAuditoria: nuevoEstado,
        editadoPor: editor,
        motivoAuditoria: motivoAuditoria.trim(),
        fechaEdicion: DateTime.now(),
      );
      _asistencias = copy;
      await cacheService.saveAsistencias(_asistencias);
      notifyListeners();
    }
  }

  Future<void> eliminarAsistencia(String asistenciaId) async {
    await firestoreService.deleteAsistencia(asistenciaId);
    _asistencias = _asistencias.where((a) => a.id != asistenciaId).toList();
    await cacheService.saveAsistencias(_asistencias);
    notifyListeners();
  }

  // -------------------- CRUD: ACTIVOS (FLEET & MACHINERY) --------------------

  Future<void> guardarActivo(ActivoModel activo) async {
    final saved = await firestoreService.saveActivo(activo);
    final idx = _activos.indexWhere((a) => a.id == saved.id);
    if (idx != -1) {
      final copy = [..._activos];
      copy[idx] = saved;
      _activos = copy;
    } else {
      _activos = [..._activos, saved]
        ..sort((a, b) => a.nombre.compareTo(b.nombre));
    }
    notifyListeners();
  }

  Future<void> eliminarActivo(String activoId) async {
    await firestoreService.deleteActivo(activoId);
    _activos = _activos.where((a) => a.id != activoId).toList();
    notifyListeners();
  }

  /// Records a machinery fuel tank & mileage reading, calculates consumption %,
  /// and automatically sends an Admin notification when an anomaly is detected.
  Future<EvaluacionConsumoCombustible> registrarMedicionCombustible({
    required ActivoModel activo,
    required double nivelNuevoPct,
    required double kmNuevo,
    String? responsableId,
    String? responsableNombre,
  }) async {
    final eval = ActivoModel.evaluarMedicion(
      nivelAnteriorPct: activo.nivelTanquePorcentaje,
      nivelNuevoPct: nivelNuevoPct,
      kmAnterior: activo.kilometrajeActual,
      kmNuevo: kmNuevo,
      capacidadLitros: activo.capacidadTanqueLitros,
      consumoEsperadoPor100Km: activo.consumoEsperadoPor100Km,
    );

    final now = DateTime.now();
    final medicion = MedicionCombustible(
      id: 'med_${now.millisecondsSinceEpoch}',
      fechaIso: now.toIso8601String(),
      empleadoId: responsableId ?? activo.responsableId,
      empleadoNombre:
          responsableNombre ?? activo.responsableNombre ?? 'Sin asignar',
      nivelAnteriorPct: activo.nivelTanquePorcentaje,
      nivelNuevoPct: nivelNuevoPct.clamp(0.0, 100.0),
      kmAnterior: activo.kilometrajeActual,
      kmNuevo: kmNuevo,
      consumoPorcentaje: eval.consumoPorcentaje,
      litrosEstimados: eval.litrosEstimados,
      anomalia: eval.anomalia,
      motivoAnomalia: eval.motivo,
    );

    final updated = activo.copyWith(
      responsableId: responsableId ?? activo.responsableId,
      responsableNombre: responsableNombre ?? activo.responsableNombre,
      kilometrajeActual: kmNuevo >= 0 ? kmNuevo : activo.kilometrajeActual,
      nivelTanquePorcentaje: nivelNuevoPct.clamp(0.0, 100.0),
      ultimoConsumoPorcentaje: eval.consumoPorcentaje,
      alertaAnomalia: eval.anomalia,
      motivoAnomalia: eval.motivo,
      ultimaMedicionFecha: now,
      historialCombustible: [medicion, ...activo.historialCombustible].take(50).toList(),
      actualizadoEn: now,
    );

    await guardarActivo(updated);

    if (eval.anomalia) {
      final alerta = AlertaAdminModel(
        id: '',
        tipo: eval.tipoAlerta ?? 'COMBUSTIBLE_ANOMALO',
        titulo: 'Anomalía en ${activo.nombre}',
        mensaje:
            '${eval.motivo ?? 'Consumo fuera de rango'} Operador: ${medicion.empleadoNombre}.',
        severidad: 'alta',
        activoId: activo.id,
        activoNombre: activo.nombre,
        empleadoId: medicion.empleadoId,
        empleadoNombre: medicion.empleadoNombre,
        obraId: activo.obraId,
        leida: false,
        fecha: now,
      );
      final savedAlert = await firestoreService.createAlertaAdmin(alerta);
      if (!_alertasAdmin.any((a) => a.id == savedAlert.id)) {
        _alertasAdmin = [savedAlert, ..._alertasAdmin];
        notifyListeners();
      }
    }

    return eval;
  }

  Future<void> marcarAlertaLeida(String alertaId) async {
    await firestoreService.marcarAlertaLeida(
      alertaId,
      resueltaPor: _currentIdentity,
    );
    _alertasAdmin = _alertasAdmin
        .map(
          (a) => a.id == alertaId
              ? a.copyWith(
                  leida: true,
                  resueltaPor: _currentIdentity,
                  fechaResolucion: DateTime.now(),
                )
              : a,
        )
        .toList();
    notifyListeners();
  }

  /// Populates 7 sample construction assets with clean non-comic editorial illustrations.
  Future<int> cargarActivosDemo() async {
    final samples = buildDemoActivosSeed(obraId: activeObra.id);
    int added = 0;
    for (final sample in samples) {
      if (_activos.any((a) => a.id == sample.id)) continue;
      await guardarActivo(sample);
      added++;
    }
    return added;
  }

  // -------------------- CRUD: GASTOS Y TICKETS --------------------

  Future<void> crearGastoTicket(GastoTicketModel ticket) async {
    await authService.ensureSignedInForWrite();
    final saved = await firestoreService.createGastoTicket(ticket);
    if (!_gastosTickets.any((g) => g.id == saved.id)) {
      _gastosTickets = [saved, ..._gastosTickets];
    }
    notifyListeners();
  }

  /// Populates 7 sample expense tickets across multiple categories with clean editorial illustrations.
  Future<int> cargarGastosDemo() async {
    final samples = buildDemoGastosSeed(obraId: activeObra.id);
    int added = 0;
    for (final sample in samples) {
      if (_gastosTickets.any((g) => g.id == sample.id)) continue;
      await crearGastoTicket(sample);
      added++;
    }
    return added;
  }

  Future<void> resolverGastoTicket({
    required String ticketId,
    required String estado,
    String? notaAdmin,
  }) async {
    await firestoreService.updateGastoEstado(
      ticketId: ticketId,
      estado: estado,
      notaAdmin: notaAdmin,
    );
    _gastosTickets = _gastosTickets
        .map(
          (g) => g.id == ticketId
              ? g.copyWith(estado: estado, notaAdmin: notaAdmin)
              : g,
        )
        .toList();
    notifyListeners();
  }

  Future<void> eliminarGastoTicket(String ticketId) async {
    await firestoreService.deleteGastoTicket(ticketId);
    _gastosTickets = _gastosTickets.where((g) => g.id != ticketId).toList();
    notifyListeners();
  }

  // -------------------- CRUD: AVANCES DE OBRA --------------------

  Future<void> crearAvanceObra(AvanceObraModel avance) async {
    await authService.ensureSignedInForWrite();
    final saved = await firestoreService.createAvanceObra(avance);
    if (!_avancesObra.any((a) => a.id == saved.id)) {
      _avancesObra = [saved, ..._avancesObra];
    }
    notifyListeners();
  }

  Future<void> actualizarAvanceObraProgress({
    required AvanceObraModel avance,
    required String estado,
    required double porcentajeReal,
    String? descripcion,
    String? fotoBase64,
    List<SubtareaAvanceModel>? subtareas,
  }) async {
    await authService.ensureSignedInForWrite();
    final cleanDesc = descripcion != null
        ? SecuritySanitizer.sanitizeText(descripcion, maxLength: 1500)
        : null;
    final nextSubs = subtareas ?? avance.subtareas;
    final auto = nextSubs.isNotEmpty
        ? AvanceObraModel.computeAutoProgress(nextSubs)
        : null;
    final resolvedPct = auto?.porcentaje ?? porcentajeReal;
    final resolvedEstado = auto?.estado ?? estado;
    await firestoreService.updateAvanceObraProgress(
      avanceId: avance.id,
      estado: resolvedEstado,
      porcentajeReal: resolvedPct,
      descripcion: cleanDesc,
      fotoBase64: fotoBase64,
      subtareas: subtareas,
    );
    _avancesObra = _avancesObra
        .map(
          (a) => a.id == avance.id
              ? a.copyWith(
                  estado: resolvedEstado,
                  porcentajeReal: resolvedPct,
                  descripcion: cleanDesc ?? a.descripcion,
                  fotoBase64: fotoBase64 ?? a.fotoBase64,
                  subtareas: nextSubs,
                )
              : a,
        )
        .toList();
    notifyListeners();
  }

  /// Supervisor submits a daily progress log OR requests completion with evidence.
  Future<void> enviarEvidenciaSubtarea({
    required AvanceObraModel avance,
    required String subtareaId,
    String? fotoBase64,
    String? nota,
    bool solicitarTerminacion = true,
  }) async {
    final cleanNota = nota != null
        ? SecuritySanitizer.sanitizeText(nota, maxLength: 600)
        : '';
    final now = DateTime.now();
    final hasFoto = fotoBase64 != null && fotoBase64.isNotEmpty;
    final entry = BitacoraSubtareaModel(
      id: 'bit_${now.millisecondsSinceEpoch}',
      fecha: now,
      autorRol: 'SUPERVISOR',
      autorNombre: 'Supervisor',
      tipo: solicitarTerminacion
          ? BitacoraSubtareaModel.tipoTerminacion
          : BitacoraSubtareaModel.tipoAvance,
      nota: cleanNota.isNotEmpty
          ? cleanNota
          : (solicitarTerminacion
              ? 'Evidencia de terminación enviada'
              : 'Evidencia fotográfica de avance'),
      fotoBase64: hasFoto ? fotoBase64 : null,
    );

    final updatedSubs = avance.subtareas.map((s) {
      if (s.id != subtareaId) return s;
      return s.copyWith(
        estado: solicitarTerminacion
            ? SubtareaAvanceModel.estadoEvidenciaEnviada
            : SubtareaAvanceModel.estadoEnCurso,
        evidenciaFotoBase64: hasFoto ? fotoBase64 : s.evidenciaFotoBase64,
        evidenciaNota: cleanNota.isNotEmpty ? cleanNota : s.evidenciaNota,
        enviadoPor: 'Supervisor',
        fechaEvidencia: now,
        bitacora: [...s.bitacora, entry],
      );
    }).toList();
    final auto = AvanceObraModel.computeAutoProgress(updatedSubs);
    await actualizarAvanceObraProgress(
      avance: avance,
      estado: auto.estado,
      porcentajeReal: auto.porcentaje,
      subtareas: updatedSubs,
    );
  }

  /// Admin adds a comment to a validation line's daily timeline.
  Future<void> agregarComentarioAdminSubtarea({
    required AvanceObraModel avance,
    required String subtareaId,
    required String nota,
  }) async {
    final cleanNota = SecuritySanitizer.sanitizeText(nota, maxLength: 600);
    if (cleanNota.isEmpty) return;
    final now = DateTime.now();
    final entry = BitacoraSubtareaModel(
      id: 'bit_${now.millisecondsSinceEpoch}',
      fecha: now,
      autorRol: 'ADMIN',
      autorNombre: 'Administrador',
      tipo: BitacoraSubtareaModel.tipoComentario,
      nota: cleanNota,
    );
    final updatedSubs = avance.subtareas.map((s) {
      if (s.id != subtareaId) return s;
      return s.copyWith(
        notaAdmin: cleanNota,
        bitacora: [...s.bitacora, entry],
      );
    }).toList();
    final auto = AvanceObraModel.computeAutoProgress(updatedSubs);
    await actualizarAvanceObraProgress(
      avance: avance,
      estado: auto.estado,
      porcentajeReal: auto.porcentaje,
      subtareas: updatedSubs,
    );
  }

  /// Admin completes (requires Supervisor evidence) or requests correction on a subtask.
  Future<void> resolverSubtareaAdmin({
    required AvanceObraModel avance,
    required String subtareaId,
    required bool aprobar,
    String? notaAdmin,
  }) async {
    final target = avance.subtareas.firstWhere(
      (s) => s.id == subtareaId,
      orElse: () => throw StateError('Línea no encontrada'),
    );
    if (aprobar && !target.tieneEvidencia) {
      throw StateError(
        'Se requiere al menos una evidencia del Supervisor antes de completar esta línea.',
      );
    }
    final cleanNota = notaAdmin != null
        ? SecuritySanitizer.sanitizeText(notaAdmin, maxLength: 500)
        : '';
    final now = DateTime.now();
    final entry = BitacoraSubtareaModel(
      id: 'bit_${now.millisecondsSinceEpoch}',
      fecha: now,
      autorRol: 'ADMIN',
      autorNombre: 'Administrador',
      tipo: aprobar
          ? BitacoraSubtareaModel.tipoValidacion
          : BitacoraSubtareaModel.tipoCorreccion,
      nota: cleanNota.isNotEmpty
          ? cleanNota
          : (aprobar
              ? 'Línea completada y aprobada por Administrador'
              : 'Se solicitó corrección al Supervisor'),
    );

    final updatedSubs = avance.subtareas.map((s) {
      if (s.id != subtareaId) return s;
      return s.copyWith(
        estado: aprobar
            ? SubtareaAvanceModel.estadoValidada
            : SubtareaAvanceModel.estadoRechazada,
        notaAdmin: cleanNota.isNotEmpty ? cleanNota : s.notaAdmin,
        fechaValidacion: now,
        bitacora: [...s.bitacora, entry],
      );
    }).toList();
    final auto = AvanceObraModel.computeAutoProgress(updatedSubs);
    await actualizarAvanceObraProgress(
      avance: avance,
      estado: auto.estado,
      porcentajeReal: auto.porcentaje,
      subtareas: updatedSubs,
    );
  }

  /// Admin undoes a completed validation line, reverting it to review or pending and recalculating %.
  Future<void> deshacerValidacionSubtarea({
    required AvanceObraModel avance,
    required String subtareaId,
  }) async {
    final now = DateTime.now();
    final entry = BitacoraSubtareaModel(
      id: 'bit_${now.millisecondsSinceEpoch}',
      fecha: now,
      autorRol: 'ADMIN',
      autorNombre: 'Administrador',
      tipo: BitacoraSubtareaModel.tipoComentario,
      nota: 'Validación revertida (Deshacer) por Administrador',
    );
    final updatedSubs = avance.subtareas.map((s) {
      if (s.id != subtareaId) return s;
      final revertedEstado = s.tieneEvidencia
          ? SubtareaAvanceModel.estadoEvidenciaEnviada
          : SubtareaAvanceModel.estadoPendiente;
      return s.copyWith(
        estado: revertedEstado,
        bitacora: [...s.bitacora, entry],
      );
    }).toList();
    final auto = AvanceObraModel.computeAutoProgress(updatedSubs);
    await actualizarAvanceObraProgress(
      avance: avance,
      estado: auto.estado,
      porcentajeReal: auto.porcentaje,
      subtareas: updatedSubs,
    );
  }

  /// Admin appends a new validation line (subtask) to an existing milestone.
  Future<void> agregarSubtareaAvance({
    required AvanceObraModel avance,
    required String titulo,
    required DateTime fechaLimite,
  }) async {
    final cleanTitle = SecuritySanitizer.sanitizeText(titulo, maxLength: 140);
    if (cleanTitle.isEmpty) return;
    final newSub = SubtareaAvanceModel(
      id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
      titulo: cleanTitle,
      fechaLimite: fechaLimite,
      estado: SubtareaAvanceModel.estadoPendiente,
    );
    final updatedSubs = [...avance.subtareas, newSub];
    final auto = AvanceObraModel.computeAutoProgress(updatedSubs);
    await actualizarAvanceObraProgress(
      avance: avance,
      estado: auto.estado,
      porcentajeReal: auto.porcentaje,
      subtareas: updatedSubs,
    );
  }

  Future<void> eliminarAvanceObra(String avanceId) async {
    await firestoreService.deleteAvanceObra(avanceId);
    _avancesObra = _avancesObra.where((a) => a.id != avanceId).toList();
    notifyListeners();
  }

  // -------------------- CHAT DE OBRA (ADMIN <-> SUPERVISOR) --------------------

  String _chatReadKey(String obraId, bool forAdmin) =>
      '${forAdmin ? 'admin' : 'supervisor'}_$obraId';

  /// Counts ONLY unread messages from the OTHER role (never own messages).
  int unreadChatCountForObra(String obraId, {required bool forAdmin}) {
    final msgs = _mensajesObra.where((m) => m.obraId == obraId).toList();
    if (msgs.isEmpty) return 0;

    final key = _chatReadKey(obraId, forAdmin);
    int lastReadMs = _chatLastReadMs[key] ?? 0;

    // Treat any message sent by myself as having read everything up to that timestamp
    for (final m in msgs) {
      final isMine = forAdmin ? m.isAdmin : m.isSupervisor;
      if (isMine && m.fecha.millisecondsSinceEpoch > lastReadMs) {
        lastReadMs = m.fecha.millisecondsSinceEpoch;
      }
    }

    int unread = 0;
    for (final m in msgs) {
      final isFromOther = forAdmin ? m.isSupervisor : m.isAdmin;
      if (isFromOther && m.fecha.millisecondsSinceEpoch > lastReadMs) {
        unread++;
      }
    }
    return unread;
  }

  Future<void> markChatRead(String obraId, {required bool forAdmin}) async {
    final key = _chatReadKey(obraId, forAdmin);
    int latestMs = DateTime.now().millisecondsSinceEpoch;
    for (final m in _mensajesObra) {
      if (m.obraId == obraId && m.fecha.millisecondsSinceEpoch > latestMs) {
        latestMs = m.fecha.millisecondsSinceEpoch;
      }
    }
    if ((_chatLastReadMs[key] ?? 0) >= latestMs) return;
    _chatLastReadMs[key] = latestMs;
    notifyListeners();
    try {
      await cacheService.saveChatLastReadMap(_chatLastReadMs);
    } catch (_) {
      // Ignore storage errors in preview/test environments
    }
  }

  Future<MensajeObraModel> enviarMensajeObra({
    required String obraId,
    required String texto,
    String? fotoBase64,
    String? autorRolOverride,
  }) async {
    await authService.ensureSignedInForWrite();
    final cleanText = SecuritySanitizer.sanitizeText(texto, maxLength: 1500);
    if (cleanText.isEmpty && (fotoBase64 == null || fotoBase64.isEmpty)) {
      throw ArgumentError('Escribe un mensaje o adjunta una fotografía.');
    }
    final autorRol = autorRolOverride ??
        (_currentRole == UserRole.admin ? 'ADMIN' : 'SUPERVISOR');
    final autorNombre = autorRol == 'ADMIN' ? 'Administrador' : 'Supervisor';
    final saved = await firestoreService.createMensajeObra(
      MensajeObraModel(
        id: '',
        obraId: obraId,
        autorRol: autorRol,
        autorNombre: autorNombre,
        texto: cleanText,
        fotoBase64: fotoBase64,
        fecha: DateTime.now(),
      ),
    );
    if (!_mensajesObra.any((m) => m.id == saved.id)) {
      _mensajesObra = [..._mensajesObra, saved];
    }
    await markChatRead(obraId, forAdmin: autorRol == 'ADMIN');
    notifyListeners();
    return saved;
  }

  // -------------------- SOLICITUDES DE CAMBIO (SUPERVISOR -> ADMIN) --------------------

  /// Submits a pending site geofence/schedule change for Admin authorization.
  /// Active site parameters remain untouched until Admin approves.
  Future<SolicitudCambioModel> solicitarCambioObra({
    required ObraModel actual,
    required double latitud,
    required double longitud,
    required double radioMetros,
    required String horaEntrada,
    required String horaSalida,
  }) async {
    await authService.ensureSignedInForWrite();
    final solicitud = SolicitudCambioModel(
      id: '',
      tipo: SolicitudCambioModel.tipoObraConfig,
      obraId: actual.id,
      targetId: actual.id,
      resumen:
          '${actual.nombre}: geocerca (${latitud.toStringAsFixed(4)}, ${longitud.toStringAsFixed(4)}) · radio ${radioMetros.round()} m · $horaEntrada–$horaSalida',
      datosAnteriores: {
        'nombre': actual.nombre,
        'latitud': actual.latitud,
        'longitud': actual.longitud,
        'radioMetros': actual.radioMetros,
        'horaEntrada': actual.horaEntrada,
        'horaSalida': actual.horaSalida,
      },
      datosPropuestos: {
        'latitud': latitud,
        'longitud': longitud,
        'radioMetros': radioMetros,
        'horaEntrada': horaEntrada,
        'horaSalida': horaSalida,
      },
      solicitadoPor: _currentIdentity,
      fechaSolicitud: DateTime.now(),
    );
    final saved = await firestoreService.createSolicitudCambio(solicitud);
    if (!_solicitudesCambio.any((s) => s.id == saved.id)) {
      _solicitudesCambio = [saved, ..._solicitudesCambio];
      notifyListeners();
    }
    return saved;
  }

  /// Submits a pending worker creation request for Admin authorization.
  Future<SolicitudCambioModel> solicitarAltaEmpleado({
    required String nombre,
    required String puesto,
    required String cuadrilla,
    required String obraId,
    String? jornada,
    bool perfilFacialRegistrado = true,
    String? fotoBase64,
    List<double>? faceDescriptor,
    List<List<double>>? faceTemplates,
  }) async {
    await authService.ensureSignedInForWrite();
    final activeCount = _empleados.where((e) => e.activo).length;
    if (!_companyLicense.canAddEmployee(activeCount)) {
      throw StateError(
        'Límite de licencia B2B alcanzado (${_companyLicense.maxEmployees} colaboradores activos) o suscripción inactiva.',
      );
    }
    final cleanNombre = SecuritySanitizer.sanitizeText(nombre, maxLength: 100);
    final cleanPuesto = SecuritySanitizer.sanitizeText(puesto, maxLength: 80);
    final cleanCuadrilla =
        SecuritySanitizer.sanitizeText(cuadrilla, maxLength: 80);
    final cleanJornada = jornada != null
        ? SecuritySanitizer.sanitizeText(jornada, maxLength: 120)
        : null;

    final Map<String, dynamic> proposed = {
      'nombre': cleanNombre,
      'puesto': cleanPuesto,
      'cuadrilla': cleanCuadrilla,
      'obraId': obraId,
      if (cleanJornada != null && cleanJornada.isNotEmpty)
        'jornada': cleanJornada,
      'activo': true,
      'perfilFacialRegistrado': perfilFacialRegistrado,
      'fotoBase64': ?fotoBase64,
      'faceDescriptor': ?faceDescriptor,
      if (faceTemplates != null && faceTemplates.isNotEmpty)
        'faceTemplatesMap': {
          for (int i = 0; i < faceTemplates.length; i++) 't$i': faceTemplates[i],
        },
    };

    final solicitud = SolicitudCambioModel(
      id: '',
      tipo: SolicitudCambioModel.tipoEmpleadoCrear,
      obraId: obraId,
      targetId: '',
      resumen: 'Alta: $cleanNombre ($cleanPuesto · $cleanCuadrilla)',
      datosAnteriores: const {},
      datosPropuestos: proposed,
      solicitadoPor: _currentIdentity,
      fechaSolicitud: DateTime.now(),
    );
    final saved = await firestoreService.createSolicitudCambio(solicitud);
    if (!_solicitudesCambio.any((s) => s.id == saved.id)) {
      _solicitudesCambio = [saved, ..._solicitudesCambio];
      notifyListeners();
    }
    return saved;
  }

  /// Submits a pending worker profile edit request for Admin authorization.
  Future<SolicitudCambioModel> solicitarEdicionEmpleado({
    required EmpleadoModel actual,
    required String nombre,
    required String puesto,
    required String cuadrilla,
    String? jornada,
  }) async {
    await authService.ensureSignedInForWrite();
    final cleanNombre = nombre.trim();
    final cleanPuesto = puesto.trim();
    final cleanCuadrilla = cuadrilla.trim();
    final cleanJornada = jornada?.trim();

    final solicitud = SolicitudCambioModel(
      id: '',
      tipo: SolicitudCambioModel.tipoEmpleadoEditar,
      obraId: actual.obraId,
      targetId: actual.id,
      resumen: 'Editar: $cleanNombre ($cleanPuesto · $cleanCuadrilla)',
      datosAnteriores: {
        'nombre': actual.nombre,
        'puesto': actual.puesto,
        'cuadrilla': actual.cuadrilla,
        if (actual.jornada != null && actual.jornada!.isNotEmpty)
          'jornada': actual.jornada,
      },
      datosPropuestos: {
        'nombre': cleanNombre,
        'puesto': cleanPuesto,
        'cuadrilla': cleanCuadrilla,
        if (cleanJornada != null && cleanJornada.isNotEmpty)
          'jornada': cleanJornada,
      },
      solicitadoPor: _currentIdentity,
      fechaSolicitud: DateTime.now(),
    );
    final saved = await firestoreService.createSolicitudCambio(solicitud);
    if (!_solicitudesCambio.any((s) => s.id == saved.id)) {
      _solicitudesCambio = [saved, ..._solicitudesCambio];
      notifyListeners();
    }
    return saved;
  }

  /// Submits a pending facial biometric update request for Admin authorization.
  Future<SolicitudCambioModel> solicitarBiometriaEmpleado({
    required EmpleadoModel actual,
    String? fotoBase64,
    List<double>? faceDescriptor,
    List<List<double>>? faceTemplates,
  }) async {
    await authService.ensureSignedInForWrite();
    final Map<String, dynamic> proposed = {
      'perfilFacialRegistrado': true,
      'fotoBase64': ?fotoBase64,
      'faceDescriptor': ?faceDescriptor,
      if (faceTemplates != null && faceTemplates.isNotEmpty)
        'faceTemplatesMap': {
          for (int i = 0; i < faceTemplates.length; i++) 't$i': faceTemplates[i],
        },
    };

    final solicitud = SolicitudCambioModel(
      id: '',
      tipo: SolicitudCambioModel.tipoEmpleadoBiometria,
      obraId: actual.obraId,
      targetId: actual.id,
      resumen: 'Actualizar biometría facial: ${actual.nombre}',
      datosAnteriores: {
        'nombre': actual.nombre,
        'perfilFacialRegistrado': actual.hasFaceDescriptor,
      },
      datosPropuestos: proposed,
      solicitadoPor: _currentIdentity,
      fechaSolicitud: DateTime.now(),
    );
    final saved = await firestoreService.createSolicitudCambio(solicitud);
    if (!_solicitudesCambio.any((s) => s.id == saved.id)) {
      _solicitudesCambio = [saved, ..._solicitudesCambio];
      notifyListeners();
    }
    return saved;
  }

  /// Admin approves or rejects a pending Supervisor change request.
  Future<void> resolverSolicitudCambio({
    required SolicitudCambioModel solicitud,
    required bool aprobar,
    String? notaAdmin,
  }) async {
    final resolver = _currentIdentity.isNotEmpty
        ? _currentIdentity
        : 'admin@constructcheck.mx';
    await firestoreService.resolverSolicitudCambio(
      solicitud: solicitud,
      aprobar: aprobar,
      resueltoPor: resolver,
      notaAdmin: notaAdmin,
    );
    _solicitudesCambio = _solicitudesCambio
        .map(
          (s) => s.id == solicitud.id
              ? s.copyWith(
                  estado: aprobar
                      ? SolicitudCambioModel.estadoAprobada
                      : SolicitudCambioModel.estadoRechazada,
                  resueltoPor: resolver,
                  notaAdmin: notaAdmin,
                  fechaResolucion: DateTime.now(),
                )
              : s,
        )
        .toList();
    notifyListeners();
  }

  // -------------------- EVENTUALIDADES NOTAS & TIEMPO EXTRA --------------------

  Future<void> guardarComentarioEventualidad({
    required String eventualidadId,
    String? empleadoId,
    String? empleadoNombre,
    String? obraId,
    String? tipo,
    String? fechaIso,
    required String comentario,
    required bool esSupervisor,
  }) async {
    final trimmed = comentario.trim();
    if (trimmed.isEmpty) return;
    final existing = notaForEventualidad(eventualidadId);
    final nota = EventualidadNotaModel(
      eventualidadId: eventualidadId,
      empleadoId: empleadoId ?? existing?.empleadoId,
      empleadoNombre: empleadoNombre ?? existing?.empleadoNombre,
      obraId: obraId ?? existing?.obraId,
      tipo: tipo ?? existing?.tipo,
      fechaIso: fechaIso ?? existing?.fechaIso,
      comentarioSupervisor: esSupervisor ? trimmed : existing?.comentarioSupervisor,
      comentarioAdmin: esSupervisor ? existing?.comentarioAdmin : trimmed,
      descartada: existing?.descartada ?? false,
      actualizadoPor: _currentIdentity,
      actualizadoEn: DateTime.now(),
    );
    await firestoreService.saveEventualidadNota(
      nota,
      forSupervisorOnly: esSupervisor,
    );
  }

  Future<void> descartarEventualidad(String eventualidadId) async {
    final existing = notaForEventualidad(eventualidadId);
    final nota = EventualidadNotaModel(
      eventualidadId: eventualidadId,
      empleadoId: existing?.empleadoId,
      empleadoNombre: existing?.empleadoNombre,
      obraId: existing?.obraId,
      tipo: existing?.tipo,
      fechaIso: existing?.fechaIso,
      comentarioSupervisor: existing?.comentarioSupervisor,
      comentarioAdmin: existing?.comentarioAdmin,
      descartada: true,
      actualizadoPor: _currentIdentity,
      actualizadoEn: DateTime.now(),
    );
    await firestoreService.saveEventualidadNota(nota, forSupervisorOnly: false);
  }

  Future<void> revisarTiempoExtraSupervisor({
    required String solicitudId,
    required String comentarioSupervisor,
  }) async {
    await firestoreService.revisarTiempoExtraSupervisor(
      solicitudId: solicitudId,
      comentarioSupervisor: comentarioSupervisor,
      revisadoPorSupervisor:
          _currentIdentity.isNotEmpty ? _currentIdentity : 'Supervisor',
    );
  }

  Future<void> resolverTiempoExtraAdmin({
    required String solicitudId,
    bool? aprobar,
    String? nuevoEstado,
    String? comentarioAdmin,
    String? destinatarioComentarioAdmin,
  }) async {
    await firestoreService.resolverTiempoExtraAdmin(
      solicitudId: solicitudId,
      aprobar: aprobar,
      nuevoEstado: nuevoEstado,
      resueltoPorAdmin:
          _currentIdentity.isNotEmpty ? _currentIdentity : 'Administrador',
      comentarioAdmin: comentarioAdmin,
      destinatarioComentarioAdmin: destinatarioComentarioAdmin,
    );
  }

  // -------------------- TEST MODE: 3 OBRAS + SIMULADOR CHECK-IN/OUT --------------------

  /// Seeds 3 distinct Obras, each with 7 workers + 1 Supervisor (24 people).
  /// Requires Admin session when writing to production Firestore rules.
  Future<({int obrasCreadas, int empleadosCreados, String? error})>
      cargarEscenarioTresObrasTest() async {
    final obrasSeed = buildTestScenarioObras();
    final empsSeed = buildTestScenarioEmpleados();
    int obrasCount = 0;
    int empsCount = 0;
    try {
      for (final o in obrasSeed) {
        await firestoreService.saveObra(o);
        obrasCount++;
      }
      for (final e in empsSeed) {
        await firestoreService.updateEmpleado(e);
        empsCount++;
      }
      return (obrasCreadas: obrasCount, empleadosCreados: empsCount, error: null);
    } catch (err) {
      return (
        obrasCreadas: obrasCount,
        empleadosCreados: empsCount,
        error: 'Requiere sesión de Administrador para crear obras/empleados ($err)',
      );
    }
  }

  /// Generates 7 randomized employees (random names, puestos & cuadrillas) for
  /// every existing Obra. Requires Admin session under production Firestore rules.
  Future<({int obrasProcesadas, int empleadosCreados, String? error})>
      cargarSieteEmpleadosAleatoriosPorObra() async {
    final targetObras = _obras.isEmpty ? [ObraModel.defaultObra] : _obras;
    final generated = buildRandomWorkersPerObra(
      obras: targetObras,
      countPerObra: 7,
      puestosCatalogo: _catalogos.puestos,
      cuadrillasCatalogo: _catalogos.cuadrillas,
    );
    int created = 0;
    try {
      for (final emp in generated) {
        await firestoreService.createEmpleado(emp);
        created++;
      }
      return (
        obrasProcesadas: targetObras.length,
        empleadosCreados: created,
        error: null,
      );
    } catch (err) {
      return (
        obrasProcesadas: targetObras.length,
        empleadosCreados: created,
        error: 'Requiere sesión de Administrador para crear empleados ($err)',
      );
    }
  }

  /// Generates realistic randomized Check-In / Check-Out (80% normal, 20% late,
  /// ~10% 60s audits, plus overtime requests) for all active workers on [targetDate].
  Future<({
    int registrosCreados,
    int normales,
    int retardos,
    int auditorias,
    int tiemposExtra,
  })> simularAsistenciasAleatoriasFecha(DateTime targetDate) async {
    final batch = buildRandomAttendanceForDate(
      targetDate: targetDate,
      empleados: _empleados,
      obras: _obras,
    );
    int created = 0;
    for (final a in batch.asistencias) {
      await firestoreService.createAsistencia(a, useServerTimestamp: false);
      created++;
    }
    for (final ot in batch.solicitudesExtra) {
      await firestoreService.crearSolicitudTiempoExtra(ot);
    }
    notifyListeners();
    return (
      registrosCreados: created,
      normales: batch.normales,
      retardos: batch.retardos,
      auditorias: batch.auditorias,
      tiemposExtra: batch.tiemposExtra,
    );
  }

  // -------------------- LFPDPPP CONSENT & GOOGLE PLAY ACCOUNT DELETION --------------------

  Future<void> recordLegalConsent({String? empleadoId}) async {
    final user = await authService.ensureSignedInForWrite();
    final uid = user?.uid ?? 'local_kiosco';
    await firestoreService.saveLegalConsent(
      uid: uid,
      companyId: _companyId,
      userRole: _currentRole.name,
      privacyPolicyVersion: LegalTextsMx.currentPolicyVersion,
      termsVersion: LegalTextsMx.currentTermsVersion,
      empleadoId: empleadoId,
      platform: kIsWeb ? 'web' : 'android',
    );
    _acceptedLegalVersion = LegalTextsMx.currentPolicyVersion;
    await cacheService.saveAcceptedLegalVersion(
      LegalTextsMx.currentPolicyVersion,
    );
    notifyListeners();
  }

  Future<({bool success, String message})> deleteCurrentAccountAndData() async {
    final uid = authService.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      await firestoreService.deleteOrAnonymizeUserData(uid);
    }
    final authRes = await authService.deleteCurrentAccount();
    if (!authRes.success) return authRes;

    await cacheService.clearAllUserLocalData();
    _linkedEmpleadoId = null;
    _acceptedLegalVersion = null;
    _currentRole = UserRole.kiosco;
    _currentIdentity = 'Trabajador';
    _recentAttendanceMarks.clear();
    if (!kIsWeb) {
      await authService.ensureAnonymousSession();
    }
    _subscribeFirestoreStreams();
    notifyListeners();
    return authRes;
  }

  Future<void> toggleTheme() async {
    await setDuskTheme(!_isDuskTheme);
  }

  Future<void> setDuskTheme(bool dusk) async {
    if (_isDuskTheme == dusk) return;
    _isDuskTheme = dusk;
    AppTheme.setDusk(_isDuskTheme);
    notifyListeners();
    await cacheService.saveIsDuskTheme(_isDuskTheme);
  }

  /// Populates realistic in-memory state for automated UI screenshot capture
  /// (`tool/ui_screenshots_test.dart`) without touching live Firebase.
  void seedForPreview({
    required bool isDusk,
    required UserRole role,
    required List<ObraModel> obras,
    required List<EmpleadoModel> empleados,
    required List<AsistenciaModel> asistencias,
    required List<ActivoModel> activos,
    required List<GastoTicketModel> gastosTickets,
    required List<AvanceObraModel> avancesObra,
    List<SolicitudCambioModel> solicitudesCambio = const [],
  }) {
    _isInitialized = true;
    _isPreviewSeeded = true;
    _isLiveLocationActive = true;
    _isOnline = true;
    _isSyncing = false;
    _isTestMode = false;
    _isDuskTheme = isDusk;
    AppTheme.setDusk(isDusk);
    _currentRole = role;
    _currentIdentity = switch (role) {
      UserRole.admin => 'admin@constructcheck.mx',
      UserRole.supervisor => 'supervisor@constructcheck.mx',
      UserRole.dev => 'dev@constructcheck.mx',
      UserRole.kiosco => 'Trabajador',
    };
    _acceptedLegalVersion = LegalTextsMx.currentPolicyVersion;
    _obras = List<ObraModel>.from(obras);
    _activeObraId = _obras.isNotEmpty ? _obras.first.id : 'obra_01';
    _empleados = List<EmpleadoModel>.from(empleados);
    _asistencias = List<AsistenciaModel>.from(asistencias);
    _activos = List<ActivoModel>.from(activos);
    _gastosTickets = List<GastoTicketModel>.from(gastosTickets);
    _avancesObra = List<AvanceObraModel>.from(avancesObra);
    _solicitudesCambio = List<SolicitudCambioModel>.from(solicitudesCambio);
    if (_obras.isNotEmpty) {
      // Slight ~24 m offset inside the geofence so previews show both site & user pin
      _location = LocationSnapshot(
        latitud: _obras.first.latitud + 0.00018,
        longitud: _obras.first.longitud + 0.00014,
        precisionMetros: 6.0,
        updatedAt: DateTime.now(),
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _locationStreamSub?.cancel();
    _locationPollTimer?.cancel();
    _connectivitySub?.cancel();
    _licenseSub?.cancel();
    _obrasSub?.cancel();
    _empleadosSub?.cancel();
    _asistenciasSub?.cancel();
    _activosSub?.cancel();
    _gastosSub?.cancel();
    _avancesSub?.cancel();
    _mensajesObraSub?.cancel();
    _avisosCambioSub?.cancel();
    _solicitudesSub?.cancel();
    _alertasSub?.cancel();
    _catalogosSub?.cancel();
    _configNotifSub?.cancel();
    _eventNotasSub?.cancel();
    _tiempoExtraSub?.cancel();
    super.dispose();
  }
}
