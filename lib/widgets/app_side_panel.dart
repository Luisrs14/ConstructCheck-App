import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'network_status_badge.dart';

/// Modern Side Panel (Drawer) integrated with Cosmic Light / Hallmark Dusk.
/// Holds all secondary/optional controls so the main index stays clean & minimal:
/// - Theme selector (Cosmic Light / Dusk)
/// - Session switcher & Logout
/// - Active site, GPS simulation/refresh & manual sync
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
      width: 312,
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
            // Branded Header Card
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              padding: const EdgeInsets.all(16),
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
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDusk
                              ? AppTheme.bsAccentSoft
                              : AppTheme.inkOnDark.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.verified_user_outlined,
                          color: isDusk
                              ? AppTheme.bsAccent
                              : AppTheme.inkOnDark,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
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
                            Text(
                              'Opciones y sesión',
                              style: TextStyle(
                                color: isDusk
                                    ? AppTheme.textSecondary
                                    : AppTheme.inkOnDark.withValues(alpha: 0.7),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar panel',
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
                  const SizedBox(height: 14),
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
                                    : role == UserRole.capataz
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
                                      ? 'Modo Quiosco'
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
                  // 1. APPEARANCE (Cosmic Light / Dusk) + MODE (Producción / Prueba)
                  const _SectionLabel(label: 'PREFERENCIAS'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.wellBg,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        _ThemeOptionChip(
                          label: 'Cosmic Light',
                          icon: Icons.light_mode_outlined,
                          selected: !isDusk,
                          onTap: () {
                            if (isDusk) provider.setDuskTheme(false);
                          },
                        ),
                        _ThemeOptionChip(
                          label: 'Dusk',
                          icon: Icons.dark_mode_outlined,
                          selected: isDusk,
                          onTap: () {
                            if (!isDusk) provider.setDuskTheme(true);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.science_outlined,
                          size: 17,
                          color: provider.isTestMode
                              ? AppTheme.bsWarning
                              : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Modo prueba',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                provider.isTestMode
                                    ? 'GPS simulado y cuentas demo activos'
                                    : 'Modo producción limpio',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: provider.isTestMode,
                          activeTrackColor: AppTheme.bsWarning,
                          onChanged: provider.setTestMode,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 2. SESSION & NAVIGATION
                  const _SectionLabel(label: 'SESIÓN Y NAVEGACIÓN'),
                  const SizedBox(height: 6),
                  if (currentRoute != '/')
                    _PanelTile(
                      icon: Icons.home_outlined,
                      iconColor: AppTheme.bsAccent,
                      title: 'Inicio de sesión',
                      subtitle: 'Cambiar de perfil en la pantalla inicial',
                      onTap: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).pop();
                        context.go('/');
                      },
                    ),
                  if (role != UserRole.kiosco) ...[
                    _PanelTile(
                      icon: role == UserRole.admin
                          ? Icons.admin_panel_settings_outlined
                          : Icons.engineering_outlined,
                      iconColor: AppTheme.bsAccent,
                      title: 'Ir a ${role.label}',
                      subtitle: provider.currentIdentity,
                      onTap: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).pop();
                        context.go(role == UserRole.admin ? '/admin' : '/capataz');
                      },
                    ),
                    _PanelTile(
                      icon: Icons.logout_rounded,
                      iconColor: AppTheme.bsDanger,
                      title: 'Cerrar sesión',
                      subtitle: 'Salir de ${role.label}',
                      danger: true,
                      onTap: () => _handleLogout(context),
                    ),
                  ],

                  const SizedBox(height: 18),

                  // 3. SITE, GPS & SYNC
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
                          'Turno ${obra.horaEntrada}–${obra.horaSalida} · ${provider.empleadosObraActiva.length} trabajadores',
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
                              labelText: 'Cambiar obra activa',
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
                  _PanelTile(
                    icon: Icons.my_location_rounded,
                    iconColor: AppTheme.bsAccent,
                    title: provider.isRefreshingLocation
                        ? 'Actualizando GPS…'
                        : 'Actualizar ubicación GPS',
                    subtitle: hasGps
                        ? 'A ${provider.distanceToActiveObraMeters!.toStringAsFixed(0)} m de la obra'
                        : 'Obtener posición actual',
                    onTap: provider.isRefreshingLocation
                        ? null
                        : () => provider.refreshLocation(),
                  ),
                  _PanelTile(
                    icon: Icons.sync_rounded,
                    iconColor: provider.pendingSyncCount > 0
                        ? AppTheme.bsWarning
                        : AppTheme.bsInfo,
                    title: provider.isSyncing
                        ? 'Sincronizando…'
                        : 'Sincronizar datos',
                    subtitle: provider.pendingSyncCount > 0
                        ? '${provider.pendingSyncCount} registro(s) pendientes'
                        : 'Al día con la nube',
                    onTap: provider.isSyncing ? null : () => _handleSync(context),
                  ),
                ],
              ),
            ),

            // Minimal Footer
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
              ),
              child: Text(
                'ConstructCheck v2.7 · ${provider.isTestMode ? 'Modo prueba' : 'Producción'}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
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

class _ThemeOptionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected ? AppTheme.bsShadowSm : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color:
                        selected ? AppTheme.textPrimary : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool danger;

  const _PanelTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color:
                            danger ? AppTheme.bsDanger : AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
