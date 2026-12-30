import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/app_provider.dart';
import 'router/app_router.dart';
import 'services/auth_service.dart';
import 'services/connectivity_service.dart';
import 'services/firestore_service.dart';
import 'services/local_cache_service.dart';
import 'services/location_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Firebase App Check (Play Integrity in release, Debug provider in dev)
  if (!kIsWeb) {
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kReleaseMode
            ? const AndroidPlayIntegrityProvider()
            : const AndroidDebugProvider(),
        providerApple: const AppleDeviceCheckProvider(),
      );
    } catch (_) {
      // Non-fatal while App Check enforcement is still being enabled in Firebase Console
    }
  }

  // Enable Cloud Firestore offline persistence on mobile devices
  if (!kIsWeb) {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  }

  final cacheService = LocalCacheService();
  final authService = AuthService(cacheService);
  final firestoreService = FirestoreService();
  final locationService = LocationService();
  final connectivityService = ConnectivityService();

  final appProvider = AppProvider(
    firestoreService: firestoreService,
    authService: authService,
    locationService: locationService,
    cacheService: cacheService,
    connectivityService: connectivityService,
  );

  try {
    if (kIsWeb) {
      await appProvider.initialize().timeout(const Duration(seconds: 6));
    } else {
      await appProvider.initialize();
    }
  } catch (_) {
    // Guarantee UI always mounts even if browser iframe restricts localStorage/network
  }

  runApp(ConstructCheckApp(appProvider: appProvider));
}

class ConstructCheckApp extends StatefulWidget {
  final AppProvider appProvider;

  const ConstructCheckApp({
    super.key,
    required this.appProvider,
  });

  @override
  State<ConstructCheckApp> createState() => _ConstructCheckAppState();
}

class _ConstructCheckAppState extends State<ConstructCheckApp>
    with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = AppRouter.createRouter(widget.appProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      widget.appProvider.logoutToKiosco();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppProvider>.value(
      value: widget.appProvider,
      child: Consumer<AppProvider>(
        builder: (context, provider, _) {
          AppTheme.setDusk(provider.isDuskTheme);
          return MaterialApp.router(
            title: 'ConstructCheck',
            debugShowCheckedModeBanner: false,
            theme: provider.isDuskTheme
                ? AppTheme.duskTheme
                : AppTheme.cosmicLightTheme,
            themeAnimationDuration: const Duration(milliseconds: 280),
            themeAnimationCurve: Curves.easeOutCubic,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
