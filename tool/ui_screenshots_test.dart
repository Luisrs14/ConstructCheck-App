import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:constructcheck/data/demo_catalog_seed.dart';
import 'package:constructcheck/data/test_scenario_seed.dart';
import 'package:constructcheck/models/asistencia_model.dart';
import 'package:constructcheck/models/avance_obra_model.dart';
import 'package:constructcheck/models/solicitud_cambio_model.dart';
import 'package:constructcheck/models/user_role.dart';
import 'package:constructcheck/providers/app_provider.dart';
import 'package:constructcheck/screens/admin_activos_screen.dart';
import 'package:constructcheck/screens/admin_aprobaciones_screen.dart';
import 'package:constructcheck/screens/admin_avances_screen.dart';
import 'package:constructcheck/screens/admin_hub_screen.dart';
import 'package:constructcheck/screens/admin_nominas_screen.dart';
import 'package:constructcheck/screens/admin_rh_screen.dart';
import 'package:constructcheck/screens/admin_screen.dart';
import 'package:constructcheck/screens/comprobante_screen.dart';
import 'package:constructcheck/screens/dev_panel_screen.dart';
import 'package:constructcheck/screens/gastos_tickets_screen.dart';
import 'package:constructcheck/screens/home_screen.dart';
import 'package:constructcheck/screens/kiosco_screen.dart';
import 'package:constructcheck/screens/supervisor_screen.dart';
import 'package:constructcheck/services/auth_service.dart';
import 'package:constructcheck/services/connectivity_service.dart';
import 'package:constructcheck/services/firestore_service.dart';
import 'package:constructcheck/services/local_cache_service.dart';
import 'package:constructcheck/services/location_service.dart';
import 'package:constructcheck/theme/app_theme.dart';
import 'package:constructcheck/widgets/legal_consent_gate.dart';

// ---------------------------------------------------------------------------
// Offline stubs (never invoke FirebaseFirestore.instance or FirebaseAuth)
// ---------------------------------------------------------------------------

class _FakeFirestoreService implements FirestoreService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeAuthService implements AuthService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeLocationService extends LocationService {
  @override
  Future<LocationSnapshot> getCurrentLocation() async => const LocationSnapshot(
        latitud: 20.5881,
        longitud: -100.3899,
        precisionMetros: 6.0,
      );
}

class _FakeConnectivityService extends ConnectivityService {
  @override
  Future<bool> checkIsOnline() async => true;

  @override
  Stream<bool> get onStatusChanged => const Stream<bool>.empty();
}

/// Returns a clean 1x1 light-neutral PNG (HTTP 200) for any map tile request
/// so `flutter_map` never spams `HTTP request failed, statusCode: 400` logs
/// during offline screenshot capture.
class _SilentMapTileHttpOverrides extends HttpOverrides {
  static final Uint8List _neutralTilePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FakeTileHttpClient(_neutralTilePng);
}

class _FakeTileHttpClient implements HttpClient {
  final Uint8List _bytes;
  _FakeTileHttpClient(this._bytes);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _FakeTileHttpRequest(_bytes, url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeTileHttpRequest(_bytes, url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeTileHttpRequest implements HttpClientRequest {
  final Uint8List _bytes;
  @override
  final Uri uri;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = false;
  @override
  int contentLength = 0;

  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeTileHttpRequest(this._bytes, this.uri);

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) {}

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<dynamic> flush() async {}

  @override
  Future<HttpClientResponse> close() async => _FakeTileHttpResponse(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  static const Map<String, List<String>> _defaults = {
    'content-type': ['image/png'],
    'cache-control': ['public, max-age=86400'],
  };

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _defaults.forEach(action);
  }

  @override
  List<String>? operator [](String name) => _defaults[name.toLowerCase()];

  @override
  String? value(String name) => _defaults[name.toLowerCase()]?.first;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeTileHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final Uint8List _bytes;
  final HttpHeaders _headers = _FakeHttpHeaders();
  _FakeTileHttpResponse(this._bytes);

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  int get contentLength => _bytes.length;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpHeaders get headers => _headers;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ---------------------------------------------------------------------------
// Real font loader so screenshots look identical to an actual Android device
// ---------------------------------------------------------------------------

Future<void> _loadAppFonts() async {
  Future<void> loadFontFamily(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final file = File(p);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      }
    }
    await loader.load();
  }

  await loadFontFamily('Epilogue', [
    'assets/fonts/Epilogue-Variable.ttf',
  ]);
  await loadFontFamily('FlutterTest', [
    'assets/fonts/Epilogue-Variable.ttf',
  ]);
  await loadFontFamily('Roboto', [
    'assets/fonts/Epilogue-Variable.ttf',
  ]);
  await loadFontFamily('IBM Plex Mono', [
    'assets/fonts/IBMPlexMono-Regular.ttf',
    'assets/fonts/IBMPlexMono-Medium.ttf',
  ]);

  final iconFontCandidates = <String>[];
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    iconFontCandidates.add(
      '$envRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    iconFontCandidates.add(
      '$envRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    );
  }
  if (Platform.isWindows) {
    try {
      final res = Process.runSync('where', ['flutter']);
      if (res.exitCode == 0) {
        final firstLine =
            res.stdout.toString().split(RegExp(r'\r?\n')).first.trim();
        if (firstLine.isNotEmpty) {
          final sdkDir = File(firstLine).parent.parent.path;
          iconFontCandidates.add(
            '$sdkDir/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
          );
          iconFontCandidates.add(
            '$sdkDir/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          );
        }
      }
    } catch (_) {}
  } else {
    try {
      final res = Process.runSync('which', ['flutter']);
      if (res.exitCode == 0) {
        final resolved =
            File(res.stdout.toString().trim()).resolveSymbolicLinksSync();
        final sdkDir = File(resolved).parent.parent.path;
        iconFontCandidates.add(
          '$sdkDir/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
      }
    } catch (_) {}
  }

  for (final candidate in iconFontCandidates) {
    final f = File(candidate);
    if (f.existsSync()) {
      final bytes = await f.readAsBytes();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

class _ScreenSpec {
  final String profileFolder; // acceso | trabajador | supervisor | admin | dev
  final String fileName;
  final UserRole role;
  final Widget Function() builder;
  final String? tapTabLabel;
  final bool openDrawer;
  final bool coreInSecondaryTheme;
  final bool onlyInFullMode;
  final int extraSettleMs;

  const _ScreenSpec({
    required this.profileFolder,
    required this.fileName,
    required this.role,
    required this.builder,
    this.tapTabLabel,
    this.openDrawer = false,
    this.coreInSecondaryTheme = false,
    this.onlyInFullMode = false,
    this.extraSettleMs = 350,
  });
}

/// Complete 27-screen inventory (when CAPTURE_ALL=true / user answers "Y")
/// and fast summary subset (when CAPTURE_ALL=false / user answers "N").
List<_ScreenSpec> _allScreens(AsistenciaModel sampleCheckIn) => [
      // ---- Inicio y Acceso (5 en modo Y; Home en modo N) ----
      _ScreenSpec(
        profileFolder: 'trabajador',
        fileName: '01_home',
        role: UserRole.kiosco,
        builder: () => const HomeScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'acceso',
        fileName: '02_panel_lateral',
        role: UserRole.kiosco,
        builder: () => const HomeScreen(),
        openDrawer: true,
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'acceso',
        fileName: '03_acceso_supervisor',
        role: UserRole.kiosco,
        builder: () => const HomeScreen(),
        tapTabLabel: 'Supervisor',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'acceso',
        fileName: '04_acceso_admin',
        role: UserRole.kiosco,
        builder: () => const HomeScreen(),
        tapTabLabel: 'Admin',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'acceso',
        fileName: '05_legal_privacidad',
        role: UserRole.kiosco,
        builder: () => const LegalComplianceScreen(),
        onlyInFullMode: true,
      ),

      // ---- Trabajador (3 pantallas; >=2 en cada tema en modo N) ----
      _ScreenSpec(
        profileFolder: 'trabajador',
        fileName: '02_kiosco',
        role: UserRole.kiosco,
        builder: () => const KioscoScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'trabajador',
        fileName: '03_comprobante',
        role: UserRole.kiosco,
        builder: () => ComprobanteScreen(asistencia: sampleCheckIn),
        onlyInFullMode: true,
        extraSettleMs: 750,
      ),
      _ScreenSpec(
        profileFolder: 'trabajador',
        fileName: '04_gasto_comision',
        role: UserRole.kiosco,
        builder: () => const GastosTicketsScreen(isAdminView: false),
      ),

      // ---- Supervisor (3 pestañas reales; >=2 en cada tema en modo N) ----
      _ScreenSpec(
        profileFolder: 'supervisor',
        fileName: '01_personal',
        role: UserRole.supervisor,
        builder: () => const SupervisorScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'supervisor',
        fileName: '02_obra',
        role: UserRole.supervisor,
        builder: () => const SupervisorScreen(),
        tapTabLabel: 'Obra',
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'supervisor',
        fileName: '03_asistencias',
        role: UserRole.supervisor,
        builder: () => const SupervisorScreen(),
        tapTabLabel: 'Asistencias',
      ),

      // ---- Administrador (12 vistas únicas en modo Y; 8/4 en modo N) ----
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '01_hub',
        role: UserRole.admin,
        builder: () => const AdminHubScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '02_aprobaciones_pendientes',
        role: UserRole.admin,
        builder: () => const AdminAprobacionesScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '03_aprobaciones_historial',
        role: UserRole.admin,
        builder: () => const AdminAprobacionesScreen(),
        tapTabLabel: 'Historial',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '04_asistencias',
        role: UserRole.admin,
        builder: () => const AdminScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '05_asistencias_empleados',
        role: UserRole.admin,
        builder: () => const AdminScreen(),
        tapTabLabel: 'Empleados',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '06_asistencias_obras',
        role: UserRole.admin,
        builder: () => const AdminScreen(),
        tapTabLabel: 'Obras',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '07_rh_expedientes',
        role: UserRole.admin,
        builder: () => const AdminRhScreen(),
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '08_rh_catalogos',
        role: UserRole.admin,
        builder: () => const AdminRhScreen(),
        tapTabLabel: 'Catálogos',
        onlyInFullMode: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '09_activos',
        role: UserRole.admin,
        builder: () => const AdminActivosScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '10_gastos',
        role: UserRole.admin,
        builder: () => const GastosTicketsScreen(isAdminView: true),
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '11_avances_obra',
        role: UserRole.admin,
        builder: () => const AdminAvancesScreen(),
      ),
      _ScreenSpec(
        profileFolder: 'admin',
        fileName: '12_nominas',
        role: UserRole.admin,
        builder: () => const AdminNominasScreen(),
      ),

      // ---- Dev (4 pestañas reales en modo Y; 3/2 en modo N) ----
      _ScreenSpec(
        profileFolder: 'dev',
        fileName: '01_kanban',
        role: UserRole.dev,
        builder: () => const DevPanelScreen(),
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'dev',
        fileName: '02_prd',
        role: UserRole.dev,
        builder: () => const DevPanelScreen(),
        tapTabLabel: 'PRD',
        coreInSecondaryTheme: true,
      ),
      _ScreenSpec(
        profileFolder: 'dev',
        fileName: '03_sdlc',
        role: UserRole.dev,
        builder: () => const DevPanelScreen(),
        tapTabLabel: 'SDLC',
      ),
      _ScreenSpec(
        profileFolder: 'dev',
        fileName: '04_tickets',
        role: UserRole.dev,
        builder: () => const DevPanelScreen(),
        tapTabLabel: 'Tickets',
        onlyInFullMode: true,
      ),
    ];

class _ThemeSpec {
  final String folder;
  final bool isDusk;

  const _ThemeSpec(this.folder, this.isDusk);
}

List<_ThemeSpec> _resolveThemes() {
  const raw = String.fromEnvironment('THEMES', defaultValue: 'cosmicLight,dusk');
  if (raw.trim().toLowerCase() == 'all') {
    return const [
      _ThemeSpec('light', false),
      _ThemeSpec('dark', true),
    ];
  }
  final parsed = <_ThemeSpec>[];
  for (final token in raw.split(',')) {
    switch (token.trim().toLowerCase()) {
      case 'light':
      case 'cosmic':
      case 'cosmiclight':
        if (!parsed.any((t) => !t.isDusk)) {
          parsed.add(const _ThemeSpec('light', false));
        }
      case 'dark':
      case 'dusk':
        if (!parsed.any((t) => t.isDusk)) {
          parsed.add(const _ThemeSpec('dark', true));
        }
    }
  }
  return parsed.isEmpty ? const [_ThemeSpec('light', false)] : parsed;
}

String _readAppVersionTag() {
  try {
    final content = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', multiLine: true)
        .firstMatch(content);
    if (match != null) return 'v${match.group(1)}';
  } catch (_) {}
  return 'v0.0.0';
}

String _todayIsoLocal() {
  final now = DateTime.now();
  final y = now.year.toString().padLeft(4, '0');
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Picks random screens while ALWAYS keeping at least 2 captures per user role.
List<_ScreenSpec> _selectScreensWithMinPerRole(
  List<_ScreenSpec> all,
  int randomPerRoleOrTotal,
) {
  if (randomPerRoleOrTotal <= 0) return all;
  final rng = math.Random();
  final grouped = <String, List<_ScreenSpec>>{};
  for (final s in all) {
    grouped.putIfAbsent(s.profileFolder, () => []).add(s);
  }
  final selected = <_ScreenSpec>[];
  final perRoleCount = math.max(2, randomPerRoleOrTotal);
  for (final entries in grouped.values) {
    final shuffled = List<_ScreenSpec>.from(entries)..shuffle(rng);
    selected.addAll(shuffled.take(math.min(perRoleCount, shuffled.length)));
  }
  return selected;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const captureAll = bool.fromEnvironment('CAPTURE_ALL', defaultValue: false);
  const randomCount = int.fromEnvironment('RANDOM', defaultValue: 0);
  const customOutDir = String.fromEnvironment('OUT_DIR', defaultValue: '');
  final outRoot = customOutDir.isNotEmpty
      ? customOutDir
      : 'docs/screenshots/${_todayIsoLocal()}/${_readAppVersionTag()}/mobile';

  final obras = buildTestScenarioObras();
  final empleados = buildTestScenarioEmpleados();
  final today = DateTime.now();
  final sim = buildRandomAttendanceForDate(
    targetDate: today,
    empleados: empleados,
    obras: obras,
    random: math.Random(42),
  );
  final sampleCheckIn = AsistenciaModel(
    id: 'preview_check_01',
    empleadoId: empleados.first.id,
    empleadoNombre: empleados.first.nombre,
    obraId: obras.first.id,
    tipo: 'ENTRADA',
    timestamp: DateTime(today.year, today.month, today.day, 8, 2),
    latitud: obras.first.latitud,
    longitud: obras.first.longitud,
    distanciaMetros: 8.4,
    confianzaFacial: 96.4,
    estadoSync: 'SINCRONIZADO',
  );
  final activos = buildDemoActivosSeed(obraId: 'obra_01');
  final gastos = buildDemoGastosSeed(obraId: 'obra_01');
  final avances = [
    AvanceObraModel(
      id: 'av_01',
      obraId: 'obra_01',
      titulo: 'Estructura losa nivel 2 — Torre A',
      fasePlaneacion: 'Estructura',
      periodo: 'Semanal',
      porcentajeReal: 50,
      porcentajePlaneado: 100,
      descripcion: 'Entregar armado y colado antes del viernes.',
      reportadoPor: 'Administrador',
      fecha: today.subtract(const Duration(hours: 3)),
      subtareas: [
        SubtareaAvanceModel(
          id: 'sub_1',
          titulo: 'Armado de acero y estribos',
          fechaLimite: today.add(const Duration(days: 1)),
          estado: SubtareaAvanceModel.estadoValidada,
        ),
        SubtareaAvanceModel(
          id: 'sub_2',
          titulo: 'Cimbra y colado de losa',
          fechaLimite: today.add(const Duration(days: 3)),
          estado: SubtareaAvanceModel.estadoEvidenciaEnviada,
          evidenciaNota: 'Cimbra terminada, listo para revisión.',
          enviadoPor: 'Supervisor',
        ),
      ],
    ),
    AvanceObraModel(
      id: 'av_02',
      obraId: 'obra_01',
      titulo: 'Instalación hidráulica planta baja',
      fasePlaneacion: 'Instalaciones',
      periodo: 'Semanal',
      porcentajeReal: 0,
      porcentajePlaneado: 100,
      descripcion: 'Pruebas de presión en tubería principal.',
      reportadoPor: 'Administrador',
      fecha: today.subtract(const Duration(days: 1)),
      subtareas: [
        SubtareaAvanceModel(
          id: 'sub_3',
          titulo: 'Tendido de línea principal',
          fechaLimite: today.add(const Duration(days: 2)),
          estado: SubtareaAvanceModel.estadoPendiente,
        ),
        SubtareaAvanceModel(
          id: 'sub_4',
          titulo: 'Prueba hidrostática y válvulas',
          fechaLimite: today.add(const Duration(days: 5)),
          estado: SubtareaAvanceModel.estadoPendiente,
        ),
      ],
    ),
  ];
  final solicitudes = [
    SolicitudCambioModel(
      id: 'sol_01',
      tipo: SolicitudCambioModel.tipoObraConfig,
      obraId: 'obra_01',
      targetId: 'obra_01',
      resumen: 'Ampliar radio de geocerca de 100 m a 140 m por zona de carga norte',
      datosAnteriores: const {
        'latitud': 20.5881,
        'longitud': -100.3899,
        'radioMetros': 100.0,
      },
      datosPropuestos: const {
        'latitud': 20.5886,
        'longitud': -100.3893,
        'radioMetros': 140.0,
      },
      solicitadoPor: 'supervisor@constructcheck.mx',
      fechaSolicitud: today.subtract(const Duration(hours: 2)),
    ),
  ];

  final themes = _resolveThemes();
  final catalog = _allScreens(sampleCheckIn);
  final baseScreens = captureAll
      ? catalog
      : catalog.where((s) => !s.onlyInFullMode).toList();
  final screens = captureAll
      ? baseScreens
      : _selectScreensWithMinPerRole(baseScreens, randomCount);

  setUpAll(() async {
    HttpOverrides.global = _SilentMapTileHttpOverrides();
    await initializeDateFormatting('es');
    await _loadAppFonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });

  tearDownAll(() {
    HttpOverrides.global = null;
  });

  testWidgets('Generate automatic Flutter mobile screenshots (PNG)', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final boundaryKey = GlobalKey();
    int captured = 0;

    for (final themeSpec in themes) {
      // In full mode (CAPTURE_ALL=true / "Y"), capture EVERY screen in EVERY theme.
      // In quick mode ("N"), keep >=2 screens per profile (and 4 for Admin) on secondary theme.
      final themeScreens = (!captureAll &&
              themes.length > 1 &&
              themeSpec != themes.first &&
              randomCount == 0 &&
              const String.fromEnvironment('THEMES', defaultValue: '') != 'all')
          ? screens.where((s) => s.coreInSecondaryTheme).toList()
          : screens;

      for (final spec in themeScreens) {
        final dir = Directory('$outRoot/${themeSpec.folder}/${spec.profileFolder}');
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }

        final provider = AppProvider(
          firestoreService: _FakeFirestoreService(),
          authService: _FakeAuthService(),
          locationService: _FakeLocationService(),
          cacheService: LocalCacheService(),
          connectivityService: _FakeConnectivityService(),
        );
        provider.seedForPreview(
          isDusk: themeSpec.isDusk,
          role: spec.role,
          obras: obras,
          empleados: empleados,
          asistencias: sim.asistencias,
          activos: activos,
          gastosTickets: gastos,
          avancesObra: avances,
          solicitudesCambio: solicitudes,
        );

        final baseTheme = themeSpec.isDusk
            ? AppTheme.duskTheme
            : AppTheme.cosmicLightTheme;
        final themeData = baseTheme.copyWith(
          appBarTheme: baseTheme.appBarTheme.copyWith(
            titleTextStyle: baseTheme.appBarTheme.titleTextStyle?.copyWith(
              fontFamily: 'Epilogue',
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: baseTheme.elevatedButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(
                (baseTheme.elevatedButtonTheme.style?.textStyle?.resolve({}) ??
                        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
                    .copyWith(fontFamily: 'Epilogue'),
              ),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: baseTheme.filledButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(
                (baseTheme.filledButtonTheme.style?.textStyle?.resolve({}) ??
                        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
                    .copyWith(fontFamily: 'Epilogue'),
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: baseTheme.outlinedButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(
                (baseTheme.outlinedButtonTheme.style?.textStyle?.resolve({}) ??
                        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
                    .copyWith(fontFamily: 'Epilogue'),
              ),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: (baseTheme.textButtonTheme.style ?? const ButtonStyle())
                .copyWith(
              textStyle: WidgetStatePropertyAll(
                (baseTheme.textButtonTheme.style?.textStyle?.resolve({}) ??
                        const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))
                    .copyWith(fontFamily: 'Epilogue'),
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppProvider>.value(
            value: provider,
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: themeData,
                home: DefaultTextStyle.merge(
                  style: const TextStyle(fontFamily: 'Epilogue'),
                  child: spec.builder(),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        if (spec.openDrawer) {
          final scaffoldFinder = find.byType(Scaffold);
          if (scaffoldFinder.evaluate().isNotEmpty) {
            tester.state<ScaffoldState>(scaffoldFinder.first).openDrawer();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
          }
        }
        if (spec.tapTabLabel != null) {
          final tabFinder = find.text(spec.tapTabLabel!);
          if (tabFinder.evaluate().isNotEmpty) {
            await tester.tap(tabFinder.first);
            await tester.pump();
          }
        }

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 160)),
        );
        await tester.pump(Duration(milliseconds: spec.extraSettleMs));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          if (byteData != null) {
            final outFile = File('${dir.path}/${spec.fileName}.png');
            await outFile.writeAsBytes(byteData.buffer.asUint8List());
            stdout.writeln('Captured: ${outFile.path.replaceAll('/', '\\')}');
            captured++;
          }
        });

        // Unmount screen cleanly before disposing provider so timers (e.g. ComprobanteScreen) cancel
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        provider.dispose();
      }
    }

    expect(captured, greaterThan(0));
  });
}
