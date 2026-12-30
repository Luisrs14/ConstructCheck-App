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
import 'package:constructcheck/screens/dev_panel_screen.dart';
import 'package:constructcheck/screens/gastos_tickets_screen.dart';
import 'package:constructcheck/screens/home_screen.dart';
import 'package:constructcheck/screens/kiosco_screen.dart';
import 'package:constructcheck/screens/login_screen.dart';
import 'package:constructcheck/screens/supervisor_screen.dart';
import 'package:constructcheck/services/auth_service.dart';
import 'package:constructcheck/services/connectivity_service.dart';
import 'package:constructcheck/services/firestore_service.dart';
import 'package:constructcheck/services/local_cache_service.dart';
import 'package:constructcheck/services/location_service.dart';
import 'package:constructcheck/theme/app_theme.dart';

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
  // Override Flutter test's built-in 'FlutterTest' (Ahem) and 'Roboto' fallback
  // so AppBar titles, ElevatedButtons & segmented tabs render real glyphs.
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

  // Load real MaterialIcons from the Flutter SDK cache so icons render crisply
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
        final resolved = File(res.stdout.toString().trim()).resolveSymbolicLinksSync();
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
  final String fileName;
  final UserRole role;
  final Widget Function() builder;

  const _ScreenSpec({
    required this.fileName,
    required this.role,
    required this.builder,
  });
}

List<_ScreenSpec> _allScreens() => [
      _ScreenSpec(
        fileName: '01_home',
        role: UserRole.kiosco,
        builder: () => const HomeScreen(),
      ),
      _ScreenSpec(
        fileName: '02_kiosco',
        role: UserRole.kiosco,
        builder: () => const KioscoScreen(),
      ),
      _ScreenSpec(
        fileName: '03_login_admin',
        role: UserRole.kiosco,
        builder: () => const LoginScreen(initialRole: 'admin'),
      ),
      _ScreenSpec(
        fileName: '04_supervisor',
        role: UserRole.supervisor,
        builder: () => const SupervisorScreen(),
      ),
      _ScreenSpec(
        fileName: '05_admin_hub',
        role: UserRole.admin,
        builder: () => const AdminHubScreen(),
      ),
      _ScreenSpec(
        fileName: '06_admin_asistencias',
        role: UserRole.admin,
        builder: () => const AdminScreen(),
      ),
      _ScreenSpec(
        fileName: '07_admin_aprobaciones',
        role: UserRole.admin,
        builder: () => const AdminAprobacionesScreen(),
      ),
      _ScreenSpec(
        fileName: '08_admin_rh',
        role: UserRole.admin,
        builder: () => const AdminRhScreen(),
      ),
      _ScreenSpec(
        fileName: '09_admin_activos',
        role: UserRole.admin,
        builder: () => const AdminActivosScreen(),
      ),
      _ScreenSpec(
        fileName: '10_admin_gastos',
        role: UserRole.admin,
        builder: () => const GastosTicketsScreen(isAdminView: true),
      ),
      _ScreenSpec(
        fileName: '11_admin_avances',
        role: UserRole.admin,
        builder: () => const AdminAvancesScreen(),
      ),
      _ScreenSpec(
        fileName: '12_admin_nominas',
        role: UserRole.admin,
        builder: () => const AdminNominasScreen(),
      ),
      _ScreenSpec(
        fileName: '13_dev_panel',
        role: UserRole.dev,
        builder: () => const DevPanelScreen(),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const randomCount = int.fromEnvironment('RANDOM', defaultValue: 0);
  const customOutDir = String.fromEnvironment('OUT_DIR', defaultValue: '');
  final outRoot = customOutDir.isNotEmpty
      ? customOutDir
      : 'docs/screenshots/${_todayIsoLocal()}/${_readAppVersionTag()}/mobile';

  final themes = _resolveThemes();
  final baseScreens = _allScreens();
  final List<_ScreenSpec> screens;
  if (randomCount > 0 && randomCount < baseScreens.length) {
    final shuffled = List<_ScreenSpec>.from(baseScreens)..shuffle(math.Random());
    screens = shuffled.take(randomCount).toList();
  } else {
    screens = baseScreens;
  }

  final obras = buildTestScenarioObras();
  final empleados = buildTestScenarioEmpleados();
  final today = DateTime.now();
  final sim = buildRandomAttendanceForDate(
    targetDate: today,
    empleados: empleados,
    obras: obras,
    random: math.Random(42),
  );
  final activos = buildDemoActivosSeed(obraId: 'obra_01');
  final gastos = buildDemoGastosSeed(obraId: 'obra_01');
  final avances = [
    AvanceObraModel(
      id: 'av_01',
      obraId: 'obra_01',
      titulo: 'Colado de losa nivel 2 — Torre A',
      fasePlaneacion: 'Estructura',
      periodo: 'Semanal',
      porcentajeReal: 78,
      porcentajePlaneado: 75,
      descripcion: 'Cimbra, armado de acero y colado completado sin incidencias.',
      reportadoPor: 'Ing. Roberto Salazar Vega',
      fecha: today.subtract(const Duration(hours: 3)),
    ),
    AvanceObraModel(
      id: 'av_02',
      obraId: 'obra_01',
      titulo: 'Instalación hidráulica planta baja',
      fasePlaneacion: 'Instalaciones',
      periodo: 'Diario',
      porcentajeReal: 45,
      porcentajePlaneado: 55,
      descripcion: 'Pruebas de presión en tubería principal pendientes de válvula.',
      reportadoPor: 'Ing. Roberto Salazar Vega',
      fecha: today.subtract(const Duration(days: 1)),
    ),
  ];
  final solicitudes = [
    SolicitudCambioModel(
      id: 'sol_01',
      tipo: SolicitudCambioModel.tipoObraConfig,
      obraId: 'obra_01',
      targetId: 'obra_01',
      resumen: 'Ampliar radio de geocerca de 100 m a 140 m por zona de carga norte',
      datosAnteriores: const {'radioMetros': 100.0},
      datosPropuestos: const {'radioMetros': 140.0},
      solicitadoPor: 'supervisor@constructcheck.mx',
      fechaSolicitud: today.subtract(const Duration(hours: 2)),
    ),
  ];

  setUpAll(() async {
    await initializeDateFormatting('es');
    await _loadAppFonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });

  testWidgets('Generate automatic Flutter mobile screenshots (PNG)', (tester) async {
    // Realistic smartphone viewport: 390x844 @ 2x DPR (780x1688 Retina PNG)
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final boundaryKey = GlobalKey();
    int captured = 0;

    for (final themeSpec in themes) {
      final dir = Directory('$outRoot/${themeSpec.folder}');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }

      // On secondary theme (after first), capture key overview screens unless THEMES=all
      final themeScreens = (themes.length > 1 &&
              themeSpec != themes.first &&
              randomCount == 0 &&
              const String.fromEnvironment('THEMES', defaultValue: '') != 'all')
          ? screens
              .where((s) =>
                  s.fileName == '01_home' ||
                  s.fileName == '02_kiosco' ||
                  s.fileName == '04_supervisor' ||
                  s.fileName == '05_admin_hub')
              .toList()
          : screens;

      for (final spec in themeScreens) {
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

        // Allow animations & async Image.memory decoding to finish before rasterizing
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 160)),
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        // Rasterize real pixels to PNG on disk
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
            captured++;
          }
        });

        provider.dispose();
      }
    }

    expect(captured, greaterThan(0));
  });
}
