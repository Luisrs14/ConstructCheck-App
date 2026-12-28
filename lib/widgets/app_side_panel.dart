import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'network_status_badge.dart';
import 'smooth_segmented_control.dart';

/// Minimalist Side Panel (Drawer) integrated with Cosmic Light / Hallmark Dusk.
/// - Theme switcher (smooth sliding pill)
/// - Active site, GPS refresh & sync
/// - Minimalist Logout button (only when authenticated, no redundant navigation section)
/// - Fixed global "Opciones de prueba" toggle pinned at the bottom for every profile
class AppSidePanel extends StatelessWidget {
  final String currentRoute;

  const AppSidePanel({
    super.key,
    this.currentRoute = '/',
  });

  Future<void> _handleLogout(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final provider = context.read<AppProvider>();
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    await provider.logoutToKiosco();
    router.go('/');
  }

  Future<void> _handleSync(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final res = await provider.sincronizarAhora();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: res.success ? AppTheme.bsSuccess : AppTheme.bsWarning,
        content: Text(res.message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final role = provider.currentRole;
    final obra = provider.activeObra;
    final bool hasGps = provider.distanceToActiveObraMeters != null;
    final bool gpsOk = provider.isWithinGeofence && hasGps;
    final bool isDusk = provider.isDuskTheme;

    return Drawer(
      width: 304,
      backgroundColor: AppTheme.cardBg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Compact Brand Header
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: isDusk ? AppTheme.wellBg : AppTheme.bsDark,
                borderRadius: BorderRadius.circular(18),
                border: isDusk
                    ? Border.all(color: AppTheme.borderSubtle)
                    : null,
                boxShadow: AppTheme.bsShadowSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDusk
                              ? AppTheme.bsAccentSoft
                              : AppTheme.inkOnDark.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.verified_user_outlined,
                          color: isDusk
                              ? AppTheme.bsAccent
                              : AppTheme.inkOnDark,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'ConstructCheck',
                          style: TextStyle(
                            color: isDusk
                                ? AppTheme.textPrimary
                                : AppTheme.inkOnDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: isDusk
                              ? AppTheme.textSecondary
                              : AppTheme.inkOnDark.withValues(alpha: 0.75),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isDusk
                                ? AppTheme.cardBg
                                : AppTheme.inkOnDark.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                role == UserRole.admin
                                    ? Icons.admin_panel_settings_outlined
                                    : role == UserRole.supervisor
                                        ? Icons.engineering_outlined
                                        : Icons.badge_outlined,
                                size: 15,
                                color: isDusk
                                    ? AppTheme.bsAccent
                                    : AppTheme.inkOnDark,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  role == UserRole.kiosco
                                      ? 'Trabajador'
                                      : provider.currentIdentity,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDusk
                                        ? AppTheme.textPrimary
                                        : AppTheme.inkOnDark,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      NetworkStatusBadge(
                        isOnline: provider.isOnline,
                        pendingCount: provider.pendingSyncCount,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Scrollable Options
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                children: [
                  const _SectionLabel(label: 'TEMA'),
                  const SizedBox(height: 8),
                  SmoothSegmentedControl(
                    height: 42,
                    selectedIndex: isDusk ? 1 : 0,
                    onChanged: (idx) => provider.setDuskTheme(idx == 1),
                    items: const [
                      SmoothSegmentItem(
                        label: 'Cosmic Light',
                        icon: Icons.light_mode_outlined,
                      ),
                      SmoothSegmentItem(
                        label: 'Dusk',
                        icon: Icons.dark_mode_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  const _SectionLabel(label: 'OBRA Y UBICACIÓN'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.apartment_rounded,
                              size: 17,
                              color: AppTheme.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                obra.nombre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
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
                        const SizedBox(height: 4),
                        Text(
                          '${obra.horaEntrada}–${obra.horaSalida} · ${provider.empleadosObraActiva.length} activos',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (provider.obras.length > 1) ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: obra.id,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Obra activa',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            items: provider.obras
                                .map(
                                  (o) => DropdownMenuItem(
                                    value: o.id,
                                    child: Text(
                                      o.nombre,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) provider.setActiveObra(val);
                            },
                          ),
                        ],
                        if (provider.isTestMode) ...[
                          const SizedBox(height: 8),
                          const Divider(),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.gps_fixed_rounded,
                                size: 17,
                                color: AppTheme.bsWarning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Simular GPS en Obra',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: provider.simulateGpsInObra,
                                activeTrackColor: AppTheme.bsAccent,
                                onChanged: provider.toggleSimulateGps,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _PanelActionRow(
                    icon: Icons.my_location_rounded,
                    iconColor: AppTheme.bsAccent,
                    title: provider.isRefreshingLocation
                        ? 'Actualizando GPS…'
                        : 'Actualizar GPS',
                    trailingText: hasGps
                        ? '${provider.distanceToActiveObraMeters!.toStringAsFixed(0)} m'
                        : null,
                    onTap: provider.isRefreshingLocation
                        ? null
                        : () => provider.refreshLocation(),
                  ),
                  _PanelActionRow(
                    icon: Icons.sync_rounded,
                    iconColor: provider.pendingSyncCount > 0
                        ? AppTheme.bsWarning
                        : AppTheme.bsInfo,
                    title: provider.isSyncing
                        ? 'Sincronizando…'
                        : 'Sincronizar',
                    trailingText: provider.pendingSyncCount > 0
                        ? '${provider.pendingSyncCount}'
                        : null,
                    onTap: provider.isSyncing ? null : () => _handleSync(context),
                  ),

                  // Minimalist Logout button (only when a privileged session is active)
                  if (role != UserRole.kiosco) ...[
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    TactileScale(
                      pressedScale: 0.985,
                      onTap: () => _handleLogout(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.bsDangerSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.bsDangerBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: AppTheme.bsDanger,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Cerrar sesión',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.bsDanger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Fixed global setting (always pinned regardless of role/profile)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBg,
                border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        size: 18,
                        color: provider.isTestMode
                            ? AppTheme.bsWarning
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Opciones de prueba',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: provider.isTestMode,
                        activeTrackColor: AppTheme.bsWarning,
                        onChanged: provider.setTestMode,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ConstructCheck v2.8.0 · ${provider.isTestMode ? 'Prueba' : 'Producción'}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _PanelActionRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? trailingText;
  final VoidCallback? onTap;

  const _PanelActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: TactileScale(
        pressedScale: 0.985,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              if (trailingText != null)
                Text(
                  trailingText!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
