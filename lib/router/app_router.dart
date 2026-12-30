import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/asistencia_model.dart';
import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../screens/admin_activos_screen.dart';
import '../screens/admin_aprobaciones_screen.dart';
import '../screens/admin_avances_screen.dart';
import '../screens/admin_hub_screen.dart';
import '../screens/admin_nominas_screen.dart';
import '../screens/admin_rh_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/comprobante_screen.dart';
import '../screens/dev_panel_screen.dart';
import '../screens/escaner_screen.dart';
import '../screens/gastos_tickets_screen.dart';
import '../screens/home_screen.dart';
import '../screens/kiosco_screen.dart';
import '../screens/login_screen.dart';
import '../screens/supervisor_screen.dart';
import '../widgets/legal_consent_gate.dart';

CustomTransitionPage<void> _smoothPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 210),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.035, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class AppRouter {
  static GoRouter createRouter(AppProvider appProvider) {
    return GoRouter(
      initialLocation: '/',
      refreshListenable: appProvider,
      redirect: (BuildContext context, GoRouterState state) {
        final location = state.matchedLocation;
        final role = appProvider.currentRole;

        if (location == '/capataz') {
          if (kIsWeb || role == UserRole.supervisor) return '/supervisor';
          return '/';
        }

        if (location.startsWith('/admin')) {
          if (kIsWeb) {
            if (role != UserRole.admin) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                appProvider.enterEmulatorRole(UserRole.admin);
              });
            }
            return null;
          }
          if (role != UserRole.admin) {
            return '/';
          }
        }

        if (location.startsWith('/supervisor')) {
          if (kIsWeb) {
            if (role != UserRole.supervisor) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                appProvider.enterEmulatorRole(UserRole.supervisor);
              });
            }
            return null;
          }
          if (role != UserRole.supervisor) {
            return '/';
          }
        }

        if (location.startsWith('/dev')) {
          if (kIsWeb) {
            if (role != UserRole.dev) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                appProvider.enterEmulatorRole(UserRole.dev);
              });
            }
            return null;
          }
          if (role != UserRole.dev) {
            return '/';
          }
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/',
          name: 'home',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const HomeScreen(),
          ),
        ),
        GoRoute(
          path: '/kiosco',
          name: 'kiosco',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const KioscoScreen(),
          ),
        ),
        GoRoute(
          path: '/kiosco/escaner/:empleadoId',
          name: 'escaner',
          pageBuilder: (context, state) {
            final empleadoId = state.pathParameters['empleadoId'] ?? '';
            return _smoothPage(
              state: state,
              child: EscanerScreen(empleadoId: empleadoId),
            );
          },
        ),
        GoRoute(
          path: '/kiosco/comprobante',
          name: 'comprobante',
          pageBuilder: (context, state) {
            final asistencia = state.extra is AsistenciaModel
                ? state.extra as AsistenciaModel
                : null;
            return _smoothPage(
              state: state,
              child: ComprobanteScreen(asistencia: asistencia),
            );
          },
        ),
        GoRoute(
          path: '/gastos/nuevo',
          name: 'gastos_nuevo',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const GastosTicketsScreen(isAdminView: false),
          ),
        ),
        GoRoute(
          path: '/login',
          name: 'login',
          pageBuilder: (context, state) {
            final rol = state.uri.queryParameters['rol'];
            return _smoothPage(
              state: state,
              child: LoginScreen(initialRole: rol),
            );
          },
        ),
        GoRoute(
          path: '/legal',
          name: 'legal',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const LegalComplianceScreen(),
          ),
        ),
        GoRoute(
          path: '/supervisor',
          name: 'supervisor',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const SupervisorScreen(),
          ),
        ),
        GoRoute(
          path: '/admin',
          name: 'admin_hub',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminHubScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/aprobaciones',
          name: 'admin_aprobaciones',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminAprobacionesScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/asistencias',
          name: 'admin_asistencias',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/rh',
          name: 'admin_rh',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminRhScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/activos',
          name: 'admin_activos',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminActivosScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/gastos',
          name: 'admin_gastos',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const GastosTicketsScreen(isAdminView: true),
          ),
        ),
        GoRoute(
          path: '/admin/nominas',
          name: 'admin_nominas',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const AdminNominasScreen(),
          ),
        ),
        GoRoute(
          path: '/admin/avances',
          name: 'admin_avances',
          pageBuilder: (context, state) {
            final obraId = state.uri.queryParameters['obraId'];
            return _smoothPage(
              state: state,
              child: AdminAvancesScreen(initialObraId: obraId),
            );
          },
        ),
        GoRoute(
          path: '/dev',
          name: 'dev_panel',
          pageBuilder: (context, state) => _smoothPage(
            state: state,
            child: const DevPanelScreen(),
          ),
        ),
      ],
    );
  }
}
