import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';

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
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        shape: Border(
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
              child: Icon(
                Icons.verified_user_outlined,
                color: AppTheme.inkOnDark,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            Text(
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
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ThemeTogglePill(
                isDusk: provider.isDuskTheme,
                onToggle: () => provider.toggleTheme(),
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
              // Obra header — badges ONLY for exceptions (Rule #6)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      obra.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  if (!gpsOk) ...[
                    const SizedBox(width: 8),
                    BsBadge(
                      text: hasGps ? 'Fuera radio' : 'Sin GPS',
                      variant: hasGps ? BsVariant.danger : BsVariant.warning,
                    ),
                  ],
                  if (showOfflineException) ...[
                    const SizedBox(width: 6),
                    BsBadge(
                      text: !provider.isOnline
                          ? 'Offline'
                          : '${provider.pendingSyncCount} sync',
                      variant: BsVariant.warning,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),

              // PRIMARY QUICK ACTION: Check-In Rápido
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
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.inkOnDark.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.face_retouching_natural_rounded,
                          color: AppTheme.inkOnDark,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Check-In Rápido',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkOnDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: AppTheme.inkOnDark,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              if (role != UserRole.kiosco) ...[
                BsAlert(
                  variant: BsVariant.info,
                  icon: Icons.verified_user_outlined,
                  title: role.label,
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

              // Clean Index menu — full rows clickable, plain copy (Rules #2, #4, #5, #8)
              BsCard(
                bodyPadding: EdgeInsets.zero,
                body: Column(
                  children: [
                    _IndexRow(
                      icon: Icons.badge_outlined,
                      title: 'Trabajador',
                      onTap: () => context.push('/kiosco'),
                    ),
                    const Divider(),
                    _IndexRow(
                      icon: Icons.engineering_outlined,
                      title: 'Capataz',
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
              const SizedBox(height: 14),

              BsCard(
                bodyPadding: EdgeInsets.zero,
                body: _IndexRow(
                  icon: Icons.receipt_long_outlined,
                  title: 'Subir ticket de gasto',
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
  final VoidCallback onTap;

  const _IndexRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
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
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            Icon(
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
