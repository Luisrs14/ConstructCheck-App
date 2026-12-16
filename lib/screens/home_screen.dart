import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/network_status_badge.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final role = provider.currentRole;

    final bool hasGps = provider.distanceToActiveObraMeters != null;
    final bool gpsOk = provider.isWithinGeofence && hasGps;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.domain_verification_rounded, size: 22),
            SizedBox(width: 8),
            Text(
              'ConstructCheck',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: NetworkStatusBadge(
                isOnline: provider.isOnline,
                pendingCount: provider.pendingSyncCount,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Bootstrap sub-navbar / obra status strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        obra.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Turno ${obra.horaEntrada} – ${obra.horaSalida} · ${provider.empleadosObraActiva.length} trabajadores',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                BsBadge(
                  text: gpsOk
                      ? 'GPS OK'
                      : hasGps
                          ? 'Fuera radio'
                          : 'Sin GPS',
                  variant: gpsOk
                      ? BsVariant.success
                      : hasGps
                          ? BsVariant.danger
                          : BsVariant.warning,
                  pill: true,
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Portal de Acceso',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Selecciona el tipo de usuario para abrir tu módulo correspondiente.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Active session banner if signed in as Capataz or Admin
                  if (role != UserRole.kiosco) ...[
                    BsAlert(
                      variant: BsVariant.info,
                      icon: Icons.verified_user_outlined,
                      title: 'Sesión activa: ${role.label}',
                      message: provider.currentIdentity,
                      trailing: TextButton(
                        onPressed: () => provider.logoutToKiosco(),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.bsInfoText,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'Salir',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 1. TRABAJADOR
                  _RoleCard(
                    title: 'Trabajador',
                    badgeText: 'Quiosco Biométrico',
                    badgeVariant: BsVariant.success,
                    accentColor: AppTheme.bsSuccess,
                    icon: Icons.badge_outlined,
                    description:
                        'Registra tu entrada o salida diaria con validación facial 3D y verificación de geocerca.',
                    buttonLabel: 'Ingresar como Trabajador',
                    buttonColor: AppTheme.bsSuccess,
                    onPressed: () => context.push('/kiosco'),
                  ),
                  const SizedBox(height: 14),

                  // 2. CAPATAZ
                  _RoleCard(
                    title: 'Capataz',
                    badgeText: 'Operación de Obra',
                    badgeVariant: BsVariant.primary,
                    accentColor: AppTheme.bsPrimary,
                    icon: Icons.engineering_outlined,
                    description:
                        'Da de alta personal con 5 fotos faciales, ajusta geocerca/horarios y revisa asistencias.',
                    buttonLabel: 'Ingresar como Capataz',
                    buttonColor: AppTheme.bsPrimary,
                    onPressed: () {
                      if (role == UserRole.capataz || role == UserRole.admin) {
                        context.go('/capataz');
                      } else {
                        context.push('/login?rol=capataz');
                      }
                    },
                  ),
                  const SizedBox(height: 14),

                  // 3. ADMINISTRADOR
                  _RoleCard(
                    title: 'Administrador',
                    badgeText: 'Control Multi-Obra',
                    badgeVariant: BsVariant.dark,
                    accentColor: AppTheme.bsDark,
                    icon: Icons.admin_panel_settings_outlined,
                    description:
                        'Gestiona obras y personal, audita excepciones, sincroniza registros y abre el Dashboard Web.',
                    buttonLabel: 'Ingresar como Administrador',
                    buttonColor: AppTheme.bsDark,
                    onPressed: () {
                      if (role == UserRole.admin) {
                        context.go('/admin');
                      } else {
                        context.push('/login?rol=admin');
                      }
                    },
                  ),

                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text(
                    'ConstructCheck v2.1 · Control de Asistencia Biométrica en Obra',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String badgeText;
  final BsVariant badgeVariant;
  final Color accentColor;
  final IconData icon;
  final String description;
  final String buttonLabel;
  final Color buttonColor;
  final VoidCallback onPressed;

  const _RoleCard({
    required this.title,
    required this.badgeText,
    required this.badgeVariant,
    required this.accentColor,
    required this.icon,
    required this.description,
    required this.buttonLabel,
    required this.buttonColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return BsCard(
      topAccentColor: accentColor,
      header: Row(
        children: [
          Icon(icon, size: 20, color: accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          BsBadge(
            text: badgeText,
            variant: badgeVariant,
            pill: true,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            description,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
            ),
            onPressed: onPressed,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
