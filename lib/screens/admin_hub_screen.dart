import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/keyboard_safe_action_bar.dart';

/// Clean Index Hub for Administrator linking all interconnected modules.
/// Secondary controls (theme, GPS, sync, test toggle) live in [AppSidePanel].
class AdminHubScreen extends StatelessWidget {
  const AdminHubScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (context.mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      drawer: const AppSidePanel(currentRoute: '/admin'),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Administrador',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              provider.currentIdentity,
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: Icon(Icons.logout_rounded, color: AppTheme.bsDanger),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: BsCard(
                bodyPadding: EdgeInsets.zero,
                body: Column(
                  children: [
                    _AdminModuleRow(
                      icon: Icons.approval_outlined,
                      title: 'Aprobaciones',
                      quietCount: '${provider.solicitudesCambio.length}',
                      exceptionText: provider.solicitudesPendientesCount > 0
                          ? '${provider.solicitudesPendientesCount} pend.'
                          : null,
                      exceptionVariant: BsVariant.warning,
                      onTap: () => context.push('/admin/aprobaciones'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.fact_check_outlined,
                      title: 'Asistencias y Obras',
                      quietCount: '${provider.asistenciasHoyGlobal} hoy',
                      exceptionText: provider.pendingAuditoriaCount > 0
                          ? '${provider.pendingAuditoriaCount} auditar'
                          : null,
                      exceptionVariant: BsVariant.danger,
                      onTap: () => context.push('/admin/asistencias'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.groups_outlined,
                      title: 'Recursos Humanos',
                      quietCount: '${provider.empleados.length}',
                      onTap: () => context.push('/admin/rh'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.local_shipping_outlined,
                      title: 'Activos y Maquinaria',
                      quietCount: '${provider.activos.length}',
                      exceptionText: provider.activosConFallaCount > 0
                          ? '${provider.activosConFallaCount} alerta'
                          : null,
                      exceptionVariant: BsVariant.warning,
                      onTap: () => context.push('/admin/activos'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.receipt_long_outlined,
                      title: 'Gastos y Tickets',
                      quietCount: '${provider.gastosTickets.length}',
                      exceptionText: provider.gastosPendientesCount > 0
                          ? '${provider.gastosPendientesCount} pend.'
                          : null,
                      exceptionVariant: BsVariant.warning,
                      onTap: () => context.push('/admin/gastos'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.architecture_rounded,
                      title: 'Avances de Obra',
                      quietCount: '${provider.avancesObra.length}',
                      onTap: () => context.push('/admin/avances'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (keyboardOpen)
            KeyboardSafeActionBar(
              label: 'Cerrar sesión',
              compactLabel: 'Cerrar sesión',
              icon: Icons.logout_rounded,
              destructive: true,
              isKeyboardOpen: true,
              onPressed: () => _logout(context),
            ),
        ],
      ),
    );
  }
}

class _AdminModuleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String quietCount;
  final String? exceptionText;
  final BsVariant exceptionVariant;
  final VoidCallback onTap;

  const _AdminModuleRow({
    required this.icon,
    required this.title,
    required this.quietCount,
    this.exceptionText,
    this.exceptionVariant = BsVariant.warning,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppTheme.textPrimary),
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
            const SizedBox(width: 8),
            if (exceptionText != null)
              BsBadge(text: exceptionText!, variant: exceptionVariant)
            else
              Text(
                quietCount,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
