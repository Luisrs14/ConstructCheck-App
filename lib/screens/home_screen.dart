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

    final double? dist = provider.distanceToActiveObraMeters;
    final bool hasGps = dist != null;
    final bool gpsOk = provider.isWithinGeofence && hasGps;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        shape: const Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppTheme.bsDark,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                color: AppTheme.inkOnDark,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'ConstructCheck',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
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
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact site + GPS header line
              Row(
                children: [
                  Expanded(
                    child: Text(
                      obra.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.4,
                      ),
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
              const SizedBox(height: 16),

              // ============================================================
              // PRIMARY QUICK ACTION: INSTANT CHECK-IN CAROUSEL
              // ============================================================
              TactileScale(
                onTap: () => context.push('/kiosco'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.bsDark,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppTheme.bsShadowHero,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.face_retouching_natural_rounded,
                          color: AppTheme.inkOnDark,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Check-In Rápido',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.inkOnDark,
                                letterSpacing: -0.3,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Ir al directorio de personal',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFFBDBDB8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppTheme.inkOnDark,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Active privileged session pill (only if signed in)
              if (role != UserRole.kiosco) ...[
                BsAlert(
                  variant: BsVariant.info,
                  icon: Icons.verified_user_outlined,
                  title: 'Sesión: ${role.label}',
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
                const SizedBox(height: 16),
              ],

              // ============================================================
              // CLEAN INDEX MENU (MINIMAL REUI STYLE)
              // ============================================================
              const Padding(
                padding: EdgeInsets.only(left: 12, bottom: 8),
                child: Text(
                  'Perfiles',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              BsCard(
                bodyPadding: EdgeInsets.zero,
                body: Column(
                  children: [
                    _IndexRow(
                      icon: Icons.badge_outlined,
                      title: 'Trabajador',
                      subtitle: 'Asistencia facial y geocerca',
                      onTap: () => context.push('/kiosco'),
                    ),
                    const Divider(),
                    _IndexRow(
                      icon: Icons.engineering_outlined,
                      title: 'Capataz',
                      subtitle: 'Alta de personal y operación en obra',
                      onTap: () {
                        if (role == UserRole.capataz || role == UserRole.admin) {
                          context.go('/capataz');
                        } else {
                          context.push('/login?rol=capataz');
                        }
                      },
                    ),
                    const Divider(),
                    _IndexRow(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Administrador',
                      subtitle: 'Asistencias, RH, activos, gastos y avances',
                      onTap: () {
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
              const SizedBox(height: 18),

              const Padding(
                padding: EdgeInsets.only(left: 12, bottom: 8),
                child: Text(
                  'Accesos de campo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              BsCard(
                bodyPadding: EdgeInsets.zero,
                body: _IndexRow(
                  icon: Icons.receipt_long_outlined,
                  title: 'Subir ticket de gasto',
                  subtitle: 'Enviar comprobante de compra a Administración',
                  onTap: () => context.push('/gastos/nuevo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _IndexRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: AppTheme.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
