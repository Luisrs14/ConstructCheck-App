import 'dart:ui' show ImageFilter;

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'network_status_badge.dart';
import 'smooth_segmented_control.dart';

/// Minimalist Side Panel (Drawer) integrated with Cosmic Light / Hallmark Dusk.
/// Zero redundant actions already available on user screens:
/// - Clean header showing ONLY app name + clean role name (Trabajador / Supervisor / Administrador), no X button
/// - Global visual theme switcher (Cosmic Light / Dusk)
/// - Unique utility: "Cómo llegar a la obra" (opens site coordinates in Maps) + active site selector if >1 sites
/// - Minimalist Logout button (only when authenticated)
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

  Future<void> _openSiteDirections(
    BuildContext context,
    double lat,
    double lng,
  ) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<T?> _showBlurredConfirmDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool closeDrawerFirst = false,
  }) {
    final rootNav = Navigator.of(context, rootNavigator: true);
    if (closeDrawerFirst) {
      Navigator.of(context).pop();
    }
    return showGeneralDialog<T>(
      context: rootNav.context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, _) => Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: const SizedBox.expand(),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: builder(ctx),
            ),
          ),
        ],
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static Future<void> showSeedThreeObrasDialog(
    BuildContext context,
    AppProvider provider, {
    bool closeDrawer = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    bool running = false;
    final confirmed = await _showBlurredConfirmDialog<bool>(
      context: context,
      closeDrawerFirst: closeDrawer,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Confirmar carga de escenario'),
          content: const Text(
            'Se crearán o actualizarán 3 obras de prueba, cada una con 7 trabajadores y 1 supervisor (24 personas en total).\n\n'
            '¿Deseas continuar y escribir estos datos en Firebase?',
          ),
          actions: [
            TextButton(
              onPressed: running ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: running
                  ? null
                  : () {
                      setDialogState(() => running = true);
                      Navigator.of(ctx).pop(true);
                    },
              icon: const Icon(Icons.domain_add_rounded, size: 18),
              label: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final res = await provider.cargarEscenarioTresObrasTest();
    final msg = res.error ??
        'Escenario cargado: ${res.obrasCreadas} obras y ${res.empleadosCreados} colaboradores.';
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  static Future<void> showRandomWorkersPerObraDialog(
    BuildContext context,
    AppProvider provider, {
    bool closeDrawer = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final obrasCount = provider.obras.isEmpty ? 1 : provider.obras.length;
    bool running = false;

    final confirmed = await _showBlurredConfirmDialog<bool>(
      context: context,
      closeDrawerFirst: closeDrawer,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Cargar 7 empleados por obra'),
          content: Text(
            'Se agregarán 7 empleados nuevos por cada obra ($obrasCount obra(s) = ${obrasCount * 7} empleados) con:\n\n'
            '• Nombres completos únicos aleatorios\n'
            '• Puestos de obra y cuadrillas aleatorias\n'
            '• Salarios diarios realistas\n\n'
            '¿Deseas confirmar y guardarlos en Firebase?',
          ),
          actions: [
            TextButton(
              onPressed: running ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: running
                  ? null
                  : () {
                      setDialogState(() => running = true);
                      Navigator.of(ctx).pop(true);
                    },
              icon: const Icon(Icons.group_add_rounded, size: 18),
              label: const Text('Confirmar y crear'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final res = await provider.cargarSieteEmpleadosAleatoriosPorObra();
    final msg = res.error ??
        'Se crearon ${res.empleadosCreados} empleados aleatorios (7 por cada una de las ${res.obrasProcesadas} obra(s)).';
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  static Future<void> showRandomAttendanceDialog(
    BuildContext context,
    AppProvider provider, {
    bool closeDrawer = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    DateTime selectedDate = DateTime.now();
    bool isRunning = false;

    final resultDate = await _showBlurredConfirmDialog<DateTime>(
      context: context,
      closeDrawerFirst: closeDrawer,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          const diasEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
          final diaLabel = diasEs[(selectedDate.weekday - 1).clamp(0, 6)];
          final formattedDate =
              '$diaLabel ${DateFormat('dd/MM/yyyy').format(selectedDate)}';
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text('Confirmar simulación Check-In/Out'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Se generarán registros aleatorios para los ${provider.empleados.length} trabajadores actuales:',
                  style: TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  '• ~80% Check-In/Out normal a tiempo\n'
                  '• ~20% retardos (y alguna falta de salida)\n'
                  '• ~10% auditorías de contingencia y tiempo extra',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                Text(
                  'Día a simular:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  onPressed: isRunning
                      ? null
                      : () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 60)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 14)),
                          );
                          if (picked != null) {
                            setDialogState(() => selectedDate = picked);
                          }
                        },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(formattedDate),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isRunning ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: isRunning
                    ? null
                    : () {
                        setDialogState(() => isRunning = true);
                        Navigator.of(ctx).pop(selectedDate);
                      },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Confirmar y generar'),
              ),
            ],
          );
        },
      ),
    );

    if (resultDate == null) return;
    final sim = await provider.simularAsistenciasAleatoriasFecha(resultDate);
    final dateStr = DateFormat('dd/MM/yyyy').format(resultDate);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Simulación $dateStr: ${sim.registrosCreados} registros '
          '(${sim.normales} normales, ${sim.retardos} retardos, '
          '${sim.auditorias} auditorías, ${sim.tiemposExtra} tiempo extra).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final role = provider.currentRole;
    final obra = provider.activeObra;
    final bool isDusk = provider.isDuskTheme;

    return Drawer(
      width: 296,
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
            // Clean Brand Header: App Name + Role Name only (no email, no login method, no X button)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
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
                                        : role == UserRole.dev
                                            ? Icons.developer_mode_rounded
                                            : Icons.badge_outlined,
                                size: 15,
                                color: isDusk
                                    ? AppTheme.bsAccent
                                    : AppTheme.inkOnDark,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  role.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDusk
                                        ? AppTheme.textPrimary
                                        : AppTheme.inkOnDark,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!provider.isOnline ||
                          provider.pendingSyncCount > 0) ...[
                        const SizedBox(width: 8),
                        NetworkStatusBadge(
                          isOnline: provider.isOnline,
                          pendingCount: provider.pendingSyncCount,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Non-redundant global utilities only
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                children: [
                  const _SectionLabel(label: 'TEMA'),
                  const SizedBox(height: 8),
                  SmoothSegmentedControl(
                    height: 44,
                    selectedIndex: switch (provider.themeMode) {
                      AppThemeMode.cosmicLight => 0,
                      AppThemeMode.dusk => 1,
                      AppThemeMode.closewise => 2,
                    },
                    onChanged: (idx) {
                      final next = switch (idx) {
                        0 => AppThemeMode.cosmicLight,
                        1 => AppThemeMode.dusk,
                        _ => AppThemeMode.closewise,
                      };
                      provider.setThemeMode(next);
                    },
                    items: const [
                      SmoothSegmentItem(
                        label: 'Light',
                        icon: Icons.light_mode_outlined,
                      ),
                      SmoothSegmentItem(
                        label: 'Dusk',
                        icon: Icons.dark_mode_outlined,
                      ),
                      SmoothSegmentItem(
                        label: 'Closewise',
                        icon: Icons.auto_awesome_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  const _SectionLabel(label: 'UTILIDADES'),
                  const SizedBox(height: 8),
                  // Unique feature not present on normal screens: 1-tap navigation directions to site
                  _PanelActionRow(
                    icon: Icons.directions_outlined,
                    iconColor: AppTheme.bsAccent,
                    title: 'Cómo llegar a la obra',
                    subtitle: obra.nombre,
                    onTap: () => _openSiteDirections(
                      context,
                      obra.latitud,
                      obra.longitud,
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
                          horizontal: 12,
                          vertical: 10,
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

                  // Minimalist Logout button (only when authenticated)
                  if (role != UserRole.kiosco) ...[
                    const SizedBox(height: 16),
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
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: provider.isTestMode
                        ? ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 235),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.cardBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppTheme.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.gps_fixed_rounded,
                                          size: 16,
                                          color: AppTheme.bsWarning,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Simular GPS en Obra',
                                            style: TextStyle(
                                              fontSize: 12,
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
                                  ),
                                  const SizedBox(height: 6),
                                  _PanelActionRow(
                                    icon: Icons.domain_add_rounded,
                                    iconColor: AppTheme.bsWarning,
                                    title: 'Cargar 3 obras de prueba',
                                    subtitle:
                                        '7 trabajadores + 1 supervisor c/u',
                                    onTap: () => showSeedThreeObrasDialog(
                                      context,
                                      provider,
                                      closeDrawer: true,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _PanelActionRow(
                                    icon: Icons.group_add_rounded,
                                    iconColor: AppTheme.bsWarning,
                                    title: '7 empleados random / obra',
                                    subtitle:
                                        'Nombres, puestos y cuadrillas al azar',
                                    onTap: () =>
                                        showRandomWorkersPerObraDialog(
                                      context,
                                      provider,
                                      closeDrawer: true,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _PanelActionRow(
                                    icon: Icons.shuffle_rounded,
                                    iconColor: AppTheme.bsWarning,
                                    title: 'Check-In/Out aleatorio',
                                    subtitle:
                                        '80% normal · 20% retardo · elegir día',
                                    onTap: () => showRandomAttendanceDialog(
                                      context,
                                      provider,
                                      closeDrawer: true,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Divider(height: 1),
                                  const SizedBox(height: 6),
                                ],
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  _PanelActionRow(
                    icon: Icons.verified_user_outlined,
                    iconColor: AppTheme.bsAccent,
                    title: 'Privacidad, Términos y Cuenta',
                    subtitle: 'LFPDPPP · Licencia · Eliminar cuenta',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/legal');
                    },
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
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
                    'ConstructCheck v3.7.0 · ${provider.isTestMode ? 'Prueba' : 'Producción'}',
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
  final String? subtitle;
  final VoidCallback? onTap;

  const _PanelActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.surfaceBg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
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
              Icons.open_in_new_rounded,
              size: 16,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
