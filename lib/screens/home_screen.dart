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

    final int totalWorkers = provider.empleadosObraActiva.length;
    final int presentesHoy = provider.trabajadoresPresentesHoyObraActiva;
    final double attendanceRatio =
        totalWorkers > 0 ? (presentesHoy / totalWorkers).clamp(0.0, 1.0) : 0.0;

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
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppTheme.bsDark,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                color: AppTheme.inkOnDark,
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'ConstructCheck',
              style: TextStyle(
                fontSize: 17,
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
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean greeting & active site line
              Text(
                obra.nombre,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.6,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Selecciona tu perfil para comenzar.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Active privileged session chip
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
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Salir',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // ============================================================
              // BENTO ROW 1: HERO DARK CARD — TRABAJADOR (QUIOSCO BIOMÉTRICO)
              // ============================================================
              TactileScale(
                onTap: () => context.push('/kiosco'),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.bsDark,
                    borderRadius: BorderRadius.circular(AppTheme.bsRadiusXl),
                    boxShadow: AppTheme.bsShadowHero,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.face_retouching_natural_rounded,
                              color: AppTheme.inkOnDark,
                              size: 21,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: gpsOk
                                  ? AppTheme.bsAccentSoft
                                  : hasGps
                                      ? AppTheme.bsDangerSoft
                                      : AppTheme.bsWarningSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              gpsOk
                                  ? 'Geocerca activa'
                                  : hasGps
                                      ? 'Fuera de radio'
                                      : 'Sin señal GPS',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: gpsOk
                                    ? AppTheme.bsAccentSoftInk
                                    : hasGps
                                        ? AppTheme.bsDangerText
                                        : AppTheme.bsWarningText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Trabajador',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkOnDark,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Quiosco biométrico con validación facial 3D y registro de entrada o salida.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.inkOnDark.withValues(alpha: 0.72),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Abrir Quiosco de Asistencia',
                              style: TextStyle(
                                color: AppTheme.bsDark,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppTheme.bsDark,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ============================================================
              // BENTO ROW 2: 2-COL LIVE SITE TELEMETRY TILES
              // ============================================================
              Row(
                children: [
                  Expanded(
                    child: _BentoMetricTile(
                      label: 'Presentes hoy',
                      value: '$presentesHoy / $totalWorkers',
                      sublabel: 'Personal activo',
                      progress: attendanceRatio,
                      icon: Icons.people_outline_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BentoMetricTile(
                      label: 'Turno de obra',
                      value: '${obra.horaEntrada}–${obra.horaSalida}',
                      sublabel: hasGps
                          ? 'GPS ${dist.toStringAsFixed(0)} m / ${obra.radioMetros.toStringAsFixed(0)} m'
                          : 'Radio ${obra.radioMetros.toStringAsFixed(0)} m',
                      icon: Icons.schedule_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ============================================================
              // BENTO ROW 3: 2-COL MANAGEMENT ROLES (CAPATAZ & ADMIN)
              // ============================================================
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _BentoRoleTile(
                        title: 'Capataz',
                        subtitle: 'Alta con 5 fotos, geocerca y registros.',
                        tag: 'PIN u obra',
                        icon: Icons.engineering_outlined,
                        onTap: () {
                          if (role == UserRole.capataz ||
                              role == UserRole.admin) {
                            context.go('/capataz');
                          } else {
                            context.push('/login?rol=capataz');
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _BentoRoleTile(
                        title: 'Administrador',
                        subtitle: 'Multi-obra, auditoría y portal web.',
                        tag: 'Corporativo',
                        icon: Icons.admin_panel_settings_outlined,
                        onTap: () {
                          if (role == UserRole.admin) {
                            context.go('/admin');
                          } else {
                            context.push('/login?rol=admin');
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BentoMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String sublabel;
  final double? progress;
  final IconData icon;

  const _BentoMetricTile({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.icon,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
        boxShadow: AppTheme.bsShadowSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: AppTheme.textSecondary),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          if (progress != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: AppTheme.wellBg,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppTheme.bsAccent),
              ),
            ),
            const SizedBox(height: 5),
          ],
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BentoRoleTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tag;
  final IconData icon;
  final VoidCallback onTap;

  const _BentoRoleTile({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
          border: Border.all(color: AppTheme.borderSubtle, width: 1),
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
                    color: AppTheme.wellBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 19, color: AppTheme.textPrimary),
                ),
                const Spacer(),
                const Icon(
                  Icons.north_east_rounded,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 12),
            BsBadge(
              text: tag,
              variant: BsVariant.secondary,
              pill: true,
            ),
          ],
        ),
      ),
    );
  }
}
