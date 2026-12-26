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
              'CONSTRUCTCHECK',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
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
          // Formwork concrete site-board header bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppTheme.cardBg,
              border: Border(
                bottom: BorderSide(color: AppTheme.bsDark, width: 2.5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppTheme.textPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        obra.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Turno ${obra.horaEntrada} a ${obra.horaSalida}, ${provider.empleadosObraActiva.length} trabajadores',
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
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'PORTAL DE ACCESO',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Selecciona tu perfil para abrir el módulo correspondiente.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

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
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 1. TRABAJADOR (Single primary safety-orange signal on screen)
                  _RoleCard(
                    title: 'TRABAJADOR',
                    badgeText: 'Quiosco Biométrico',
                    badgeVariant: BsVariant.success,
                    accentColor: AppTheme.bsPrimary,
                    icon: Icons.badge_outlined,
                    description:
                        'Registra tu entrada o salida diaria con validación facial 3D y geocerca GPS.',
                    buttonLabel: 'Ingresar como Trabajador',
                    isPrimaryAction: true,
                    onPressed: () => context.push('/kiosco'),
                  ),
                  const SizedBox(height: 16),

                  // 2. CAPATAZ
                  _RoleCard(
                    title: 'CAPATAZ',
                    badgeText: 'Operación de Obra',
                    badgeVariant: BsVariant.info,
                    accentColor: AppTheme.bsDark,
                    icon: Icons.engineering_outlined,
                    description:
                        'Da de alta personal con 5 fotos faciales, ajusta la geocerca y consulta asistencias.',
                    buttonLabel: 'Ingresar como Capataz',
                    isPrimaryAction: false,
                    onPressed: () {
                      if (role == UserRole.capataz || role == UserRole.admin) {
                        context.go('/capataz');
                      } else {
                        context.push('/login?rol=capataz');
                      }
                    },
                  ),
                  const SizedBox(height: 16),

                  // 3. ADMINISTRADOR
                  _RoleCard(
                    title: 'ADMINISTRADOR',
                    badgeText: 'Control Multi-Obra',
                    badgeVariant: BsVariant.dark,
                    accentColor: AppTheme.bsDark,
                    icon: Icons.admin_panel_settings_outlined,
                    description:
                        'Gestiona obras y personal, audita excepciones, sincroniza registros y abre el portal web.',
                    buttonLabel: 'Ingresar como Administrador',
                    isPrimaryAction: false,
                    onPressed: () {
                      if (role == UserRole.admin) {
                        context.go('/admin');
                      } else {
                        context.push('/login?rol=admin');
                      }
                    },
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
  final bool isPrimaryAction;
  final VoidCallback onPressed;

  const _RoleCard({
    required this.title,
    required this.badgeText,
    required this.badgeVariant,
    required this.accentColor,
    required this.icon,
    required this.description,
    required this.buttonLabel,
    required this.isPrimaryAction,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return BsCard(
      topAccentColor: accentColor,
      header: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.textPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppTheme.textPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ),
          BsBadge(
            text: badgeText,
            variant: badgeVariant,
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
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          if (isPrimaryAction)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.bsPrimary,
                foregroundColor: AppTheme.bsAccentInk,
                minimumSize: const Size(double.infinity, 48),
              ),
              onPressed: onPressed,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(buttonLabel),
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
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
