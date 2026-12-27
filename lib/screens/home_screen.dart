import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';

/// Dynamic, minimalist & modern main Index for ConstructCheck (v2.6).
/// Secondary/optional controls (theme switcher, session switch/logout,
/// active site selector, GPS simulation & manual sync) live in [AppSidePanel].
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AnimationController _entryController;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Buenos días';
    if (hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  Widget _stagger({
    required double start,
    required double end,
    required Widget child,
  }) {
    final curve = CurvedAnimation(
      parent: _entryController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.05),
          end: Offset.zero,
        ).animate(curve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final role = provider.currentRole;
    final bool isDusk = provider.isDuskTheme;

    final double? dist = provider.distanceToActiveObraMeters;
    final bool hasGps = dist != null;
    final bool gpsOk = provider.isWithinGeofence && hasGps;
    final int presentes = provider.trabajadoresPresentesHoyObraActiva;
    final int totalWorkers = provider.empleadosObraActiva.length;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;
    final int adminAlerts = provider.pendingAuditoriaCount +
        provider.gastosPendientesCount +
        provider.activosConFallaCount;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/'),
      body: SafeArea(
        child: Column(
          children: [
            // Minimalist floating top bar (options & theme live inside Side Panel)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  TactileScale(
                    onTap: () => _scaffoldKey.currentState?.openDrawer(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: AppTheme.borderSubtle),
                        boxShadow: AppTheme.bsShadowSm,
                      ),
                      child: Icon(
                        Icons.menu_rounded,
                        size: 21,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ConstructCheck',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.35,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          _greeting(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Compact status / session trigger -> opens Side Panel
                  TactileScale(
                    onTap: () => _scaffoldKey.currentState?.openDrawer(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.borderSubtle),
                        boxShadow: AppTheme.bsShadowSm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7.5,
                            height: 7.5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: showOfflineException
                                  ? AppTheme.bsWarning
                                  : AppTheme.bsAccent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            role != UserRole.kiosco
                                ? (role == UserRole.admin ? 'Admin' : 'Capataz')
                                : (showOfflineException
                                    ? (!provider.isOnline
                                        ? 'Offline'
                                        : '${provider.pendingSyncCount} sync')
                                    : 'Opciones'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Main scrollable index
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. DYNAMIC HERO CARD: Active Obra + Primary Check-In CTA
                    _stagger(
                      start: 0.0,
                      end: 0.55,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDusk
                                ? const [Color(0xFF212438), Color(0xFF171926)]
                                : const [Color(0xFF141414), Color(0xFF262A32)],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: isDusk
                                ? AppTheme.borderSubtle
                                : Colors.white.withValues(alpha: 0.06),
                          ),
                          boxShadow: AppTheme.bsShadowHero,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Site status strip (exception badges only, plus subtle tune shortcut)
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _HeroChip(
                                        dotColor: gpsOk
                                            ? const Color(0xFF34D399)
                                            : hasGps
                                                ? const Color(0xFFF87171)
                                                : const Color(0xFFFBBF24),
                                        label: gpsOk
                                            ? 'En zona'
                                            : hasGps
                                                ? 'Fuera de radio'
                                                : 'Sin GPS',
                                      ),
                                      _HeroChip(
                                        icon: Icons.groups_outlined,
                                        label: '$presentes/$totalWorkers hoy',
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Opciones de obra y tema',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      _scaffoldKey.currentState?.openDrawer(),
                                  icon: Icon(
                                    Icons.tune_rounded,
                                    size: 19,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              obra.nombre,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFF8FAFC),
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                height: 1.12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Turno ${obra.horaEntrada} – ${obra.horaSalida}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Integrated primary CTA: Check-In Rápido (Trabajador)
                            TactileScale(
                              onTap: () => context.push('/kiosco'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.bsAccent,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: AppTheme.bsAccentInk
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(
                                        Icons.face_retouching_natural_rounded,
                                        color: AppTheme.bsAccentInk,
                                        size: 21,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Check-In Rápido',
                                            style: TextStyle(
                                              color: AppTheme.bsAccentInk,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          Text(
                                            'Entrada y salida facial de trabajador',
                                            style: TextStyle(
                                              color: AppTheme.bsAccentInk
                                                  .withValues(alpha: 0.78),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: AppTheme.bsAccentInk,
                                      size: 21,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 2. BENTO GRID: Capataz & Administrador
                    _stagger(
                      start: 0.22,
                      end: 0.76,
                      child: Row(
                        children: [
                          Expanded(
                            child: _BentoProfileCard(
                              title: 'Capataz',
                              subtitle: 'Alta y geocerca',
                              icon: Icons.engineering_outlined,
                              accentColor: AppTheme.bsInfo,
                              activeSession: role == UserRole.capataz,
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
                            child: _BentoProfileCard(
                              title: 'Administrador',
                              subtitle: '5 módulos de obra',
                              icon: Icons.admin_panel_settings_outlined,
                              accentColor: AppTheme.bsAccent,
                              activeSession: role == UserRole.admin,
                              alertCount: adminAlerts,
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

                    const SizedBox(height: 12),

                    // 3. QUICK FIELD ACTION: Subir ticket de gasto
                    _stagger(
                      start: 0.4,
                      end: 0.9,
                      child: TactileScale(
                        pressedScale: 0.985,
                        onTap: () => context.push('/gastos/nuevo'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.borderSubtle),
                            boxShadow: AppTheme.bsShadowSm,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppTheme.bsWarningSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.receipt_long_outlined,
                                  color: AppTheme.bsWarning,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Subir ticket de gasto',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    Text(
                                      'Registra comprobantes con foto en obra',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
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
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Subtle Side Panel discovery pill
                    _stagger(
                      start: 0.55,
                      end: 1.0,
                      child: Center(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.textSecondary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text(
                            'Tema, sesión y ajustes en el panel lateral',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final Color? dotColor;
  final IconData? icon;
  final String label;

  const _HeroChip({
    this.dotColor,
    this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.8)),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFF1F5F9),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BentoProfileCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool activeSession;
  final int alertCount;
  final VoidCallback onTap;

  const _BentoProfileCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.activeSession,
    this.alertCount = 0,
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
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: activeSession
                ? accentColor.withValues(alpha: 0.55)
                : AppTheme.borderSubtle,
            width: activeSession ? 1.4 : 1,
          ),
          boxShadow: AppTheme.bsShadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accentColor, size: 22),
                ),
                const Spacer(),
                if (activeSession)
                  BsBadge(text: 'Activa', variant: BsVariant.success)
                else if (alertCount > 0)
                  BsBadge(text: '$alertCount', variant: BsVariant.warning)
                else
                  Icon(
                    Icons.north_east_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
