import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/network_status_badge.dart';

/// Clean Index Hub for Administrator linking all 5 interconnected modules:
/// 1. Asistencias y Obras (Core)
/// 2. Recursos Humanos (RH)
/// 3. Activos y Maquinaria (Assets)
/// 4. Gastos y Tickets de Compra
/// 5. Avances de Obra y Planeación
class AdminHubScreen extends StatelessWidget {
  const AdminHubScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await context.read<AppProvider>().logoutToKiosco();
    if (context.mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: const Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          tooltip: 'Ir al inicio',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
        ),
        title: const Text(
          'Panel Administrador',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: -0.2,
          ),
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
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Módulos de gestión',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Todos los módulos comparten obras y personal en tiempo real.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              BsCard(
                bodyPadding: EdgeInsets.zero,
                body: Column(
                  children: [
                    _AdminModuleRow(
                      icon: Icons.fact_check_outlined,
                      title: 'Asistencias y Obras',
                      subtitle: 'Control multi-obra, auditoría, sincronización y portal web',
                      badgeText: provider.pendingAuditoriaCount > 0
                          ? '${provider.pendingAuditoriaCount} pend.'
                          : '${provider.asistenciasHoyGlobal} hoy',
                      badgeVariant: provider.pendingAuditoriaCount > 0
                          ? BsVariant.danger
                          : BsVariant.success,
                      onTap: () => context.push('/admin/asistencias'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.groups_outlined,
                      title: 'Recursos Humanos (RH)',
                      subtitle: 'Expediente: foto, dirección, jornada, IMSS, vacaciones y permisos',
                      badgeText: '${provider.empleados.length}',
                      badgeVariant: BsVariant.secondary,
                      onTap: () => context.push('/admin/rh'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.local_shipping_outlined,
                      title: 'Activos y Maquinaria',
                      subtitle: 'Camionetas, equipo, kilometraje, fallas y refacciones',
                      badgeText: provider.activosConFallaCount > 0
                          ? '${provider.activosConFallaCount} alerta'
                          : '${provider.activos.length}',
                      badgeVariant: provider.activosConFallaCount > 0
                          ? BsVariant.warning
                          : BsVariant.secondary,
                      onTap: () => context.push('/admin/activos'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.receipt_long_outlined,
                      title: 'Gastos y Tickets',
                      subtitle: 'Comprobantes de compra de trabajadores para facturar o reembolsar',
                      badgeText: provider.gastosPendientesCount > 0
                          ? '${provider.gastosPendientesCount} nuevos'
                          : '${provider.gastosTickets.length}',
                      badgeVariant: provider.gastosPendientesCount > 0
                          ? BsVariant.warning
                          : BsVariant.secondary,
                      onTap: () => context.push('/admin/gastos'),
                    ),
                    const Divider(),
                    _AdminModuleRow(
                      icon: Icons.architecture_rounded,
                      title: 'Avances de Obra y Planeación',
                      subtitle: 'Planeación por fase y capturas de avance por día, semana o mes',
                      badgeText: '${provider.avancesObra.length}',
                      badgeVariant: BsVariant.secondary,
                      onTap: () => context.push('/admin/avances'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          decoration: const BoxDecoration(
            color: AppTheme.cardBg,
            border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
          ),
          child: OutlinedButton.icon(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Cerrar sesión y volver al inicio'),
          ),
        ),
      ),
    );
  }
}

class _AdminModuleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final BsVariant badgeVariant;
  final VoidCallback onTap;

  const _AdminModuleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeVariant,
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            BsBadge(text: badgeText, variant: badgeVariant),
            const SizedBox(width: 4),
            const Icon(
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
