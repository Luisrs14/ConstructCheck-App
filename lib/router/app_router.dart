import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../models/asistencia_model.dart';
import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../screens/admin_activos_screen.dart';
import '../screens/admin_avances_screen.dart';
import '../screens/admin_hub_screen.dart';
import '../screens/admin_rh_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/capataz_screen.dart';
import '../screens/comprobante_screen.dart';
import '../screens/escaner_screen.dart';
import '../screens/gastos_tickets_screen.dart';
import '../screens/home_screen.dart';
import '../screens/kiosco_screen.dart';
import '../screens/login_screen.dart';

class AppRouter {
  static GoRouter createRouter(AppProvider appProvider) {
    return GoRouter(
      initialLocation: '/',
      refreshListenable: appProvider,
      redirect: (BuildContext context, GoRouterState state) {
        final location = state.matchedLocation;
        final role = appProvider.currentRole;

        if (location.startsWith('/admin')) {
          if (role != UserRole.admin) {
            return '/login?rol=admin';
          }
        }

        if (location.startsWith('/capataz')) {
          if (role != UserRole.capataz && role != UserRole.admin) {
            return '/login?rol=capataz';
          }
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/',
          name: 'home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/kiosco',
          name: 'kiosco',
          builder: (context, state) => const KioscoScreen(),
        ),
        GoRoute(
          path: '/kiosco/escaner/:empleadoId',
          name: 'escaner',
          builder: (context, state) {
            final empleadoId = state.pathParameters['empleadoId'] ?? '';
            return EscanerScreen(empleadoId: empleadoId);
          },
        ),
        GoRoute(
          path: '/kiosco/comprobante',
          name: 'comprobante',
          builder: (context, state) {
            final asistencia = state.extra is AsistenciaModel
                ? state.extra as AsistenciaModel
                : null;
            return ComprobanteScreen(asistencia: asistencia);
          },
        ),
        GoRoute(
          path: '/gastos/nuevo',
          name: 'gastos_nuevo',
          builder: (context, state) =>
              const GastosTicketsScreen(isAdminView: false),
        ),
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, state) {
            final rol = state.uri.queryParameters['rol'];
            return LoginScreen(initialRole: rol);
          },
        ),
        GoRoute(
          path: '/capataz',
          name: 'capataz',
          builder: (context, state) => const CapatazScreen(),
        ),
        GoRoute(
          path: '/admin',
          name: 'admin_hub',
          builder: (context, state) => const AdminHubScreen(),
        ),
        GoRoute(
          path: '/admin/asistencias',
          name: 'admin_asistencias',
          builder: (context, state) => const AdminScreen(),
        ),
        GoRoute(
          path: '/admin/rh',
          name: 'admin_rh',
          builder: (context, state) => const AdminRhScreen(),
        ),
        GoRoute(
          path: '/admin/activos',
          name: 'admin_activos',
          builder: (context, state) => const AdminActivosScreen(),
        ),
        GoRoute(
          path: '/admin/gastos',
          name: 'admin_gastos',
          builder: (context, state) =>
              const GastosTicketsScreen(isAdminView: true),
        ),
        GoRoute(
          path: '/admin/avances',
          name: 'admin_avances',
          builder: (context, state) => const AdminAvancesScreen(),
        ),
      ],
    );
  }
}
