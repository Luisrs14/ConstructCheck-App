import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/keyboard_safe_action_bar.dart';

/// Production-clean unified Login Index (`/`).
/// Users select their exact profile (Trabajador, Capataz, Administrador)
/// and authenticate strictly into that profile's module.
/// Optional controls (Theme, Test Mode toggle, active site, GPS, sync) live in [AppSidePanel].
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AnimationController _entryController;

  UserRole _selectedProfile = UserRole.kiosco;
  int _capatazMethod = 0; // 0 = PIN de obra, 1 = Correo Capataz

  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _pinController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _selectProfile(UserRole profile) {
    if (_selectedProfile == profile) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedProfile = profile;
      _errorMessage = null;
      _pinController.clear();
      _emailController.clear();
      _passwordController.clear();
    });
  }

  Future<void> _enterKiosco() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final provider = context.read<AppProvider>();
    // Keep kiosk isolated from any leftover privileged session
    if (provider.currentRole != UserRole.kiosco) {
      await provider.logoutToKiosco();
    }
    if (mounted) context.push('/kiosco');
  }

  Future<void> _submitCapatazPin() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithPin(_pinController.text);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success && result.role == UserRole.capataz) {
      _pinController.clear();
      context.go('/capataz');
    } else {
      setState(() => _errorMessage = result.errorMessage);
    }
  }

  Future<void> _submitEmailForRole(UserRole expectedRole) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithEmailPassword(
      _emailController.text,
      _passwordController.text,
      expectedRole: expectedRole,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success && result.role == expectedRole) {
      _passwordController.clear();
      if (expectedRole == UserRole.admin) {
        context.go('/admin');
      } else if (expectedRole == UserRole.capataz) {
        context.go('/capataz');
      }
    } else {
      setState(() => _errorMessage = result.errorMessage);
    }
  }

  Future<void> _logoutCurrentSession() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) {
      setState(() => _errorMessage = null);
    }
  }

  Future<void> _editDemoPassword(String email, String? currentPassword) async {
    final ctrl = TextEditingController(text: currentPassword ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Contraseña de prueba',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              email,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.bsAccent,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Contraseña actual en Firebase',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 40)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      await context.read<AppProvider>().saveDemoPassword(email, ctrl.text);
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final activeRole = provider.currentRole;
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/'),
      body: SafeArea(
        bottom: !keyboardOpen,
        child: Column(
          children: [
            // Ultra-clean top bar (options, theme & test mode toggle live in Side Panel)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  TactileScale(
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      _scaffoldKey.currentState?.openDrawer();
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderSubtle),
                        boxShadow: AppTheme.bsShadowSm,
                      ),
                      child: Icon(
                        Icons.menu_rounded,
                        size: 20,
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
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          obra.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (provider.isTestMode)
                    TactileScale(
                      onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      child: const BsBadge(
                        text: 'Prueba',
                        variant: BsVariant.warning,
                        icon: Icons.science_outlined,
                      ),
                    )
                  else if (showOfflineException)
                    BsBadge(
                      text: !provider.isOnline
                          ? 'Offline'
                          : '${provider.pendingSyncCount} sync',
                      variant: BsVariant.warning,
                    ),
                ],
              ),
            ),

            // Main clean Login Surface
            Expanded(
              child: FadeTransition(
                opacity: CurvedAnimation(
                  parent: _entryController,
                  curve: Curves.easeOutCubic,
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    keyboardOpen ? 10 : 22,
                    18,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!keyboardOpen) ...[
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.bsDark,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: AppTheme.bsShadowHero,
                            ),
                            child: Icon(
                              Icons.verified_user_outlined,
                              color: AppTheme.inkOnDark,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Iniciar sesión',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Selecciona tu perfil para abrir tu espacio',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],

                      // Clean 3-profile Segmented Selector
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppTheme.wellBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            _ProfileSegment(
                              label: 'Trabajador',
                              icon: Icons.badge_outlined,
                              selected: _selectedProfile == UserRole.kiosco,
                              onTap: () => _selectProfile(UserRole.kiosco),
                            ),
                            _ProfileSegment(
                              label: 'Capataz',
                              icon: Icons.engineering_outlined,
                              selected: _selectedProfile == UserRole.capataz,
                              onTap: () => _selectProfile(UserRole.capataz),
                            ),
                            _ProfileSegment(
                              label: 'Admin',
                              icon: Icons.admin_panel_settings_outlined,
                              selected: _selectedProfile == UserRole.admin,
                              onTap: () => _selectProfile(UserRole.admin),
                            ),
                          ],
                        ),
                      ),

                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        BsAlert(
                          variant: BsVariant.danger,
                          icon: Icons.error_outline_rounded,
                          message: _errorMessage!,
                        ),
                      ],

                      const SizedBox(height: 16),

                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: KeyedSubtree(
                          key: ValueKey(_selectedProfile),
                          child: switch (_selectedProfile) {
                            UserRole.kiosco => _buildTrabajadorCard(provider),
                            UserRole.capataz =>
                              _buildCapatazCard(provider, activeRole),
                            UserRole.admin =>
                              _buildAdminCard(provider, activeRole),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Always reachable bar when keyboard is deployed (never hidden behind keyboard)
            if (keyboardOpen)
              KeyboardSafeActionBar(
                label: activeRole != UserRole.kiosco
                    ? 'Cerrar sesión'
                    : 'Cambiar a Trabajador',
                compactLabel: activeRole != UserRole.kiosco
                    ? 'Cerrar sesión'
                    : 'Modo Trabajador',
                icon: activeRole != UserRole.kiosco
                    ? Icons.logout_rounded
                    : Icons.badge_outlined,
                destructive: activeRole != UserRole.kiosco,
                isKeyboardOpen: true,
                onPressed: activeRole != UserRole.kiosco
                    ? _logoutCurrentSession
                    : () => _selectProfile(UserRole.kiosco),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrabajadorCard(AppProvider provider) {
    final obra = provider.activeObra;
    final double? dist = provider.distanceToActiveObraMeters;
    final bool hasGps = dist != null;
    final bool gpsOk = provider.isWithinGeofence && hasGps;
    final int presentes = provider.trabajadoresPresentesHoyObraActiva;
    final int total = provider.empleadosObraActiva.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(20),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.bsAccentSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.face_retouching_natural_rounded,
                      color: AppTheme.bsAccent,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Check-In de Obra',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Turno ${obra.horaEntrada}–${obra.horaSalida} · $presentes/$total presentes',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!gpsOk)
                    BsBadge(
                      text: hasGps ? 'Fuera radio' : 'Sin GPS',
                      variant: hasGps ? BsVariant.danger : BsVariant.warning,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.bsAccent,
                  foregroundColor: AppTheme.bsAccentInk,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                onPressed: _enterKiosco,
                icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                label: const Text('Entrar al carrusel de Check-In'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BsCard(
          bodyPadding: EdgeInsets.zero,
          body: TactileScale(
            pressedScale: 0.985,
            onTap: () => context.push('/gastos/nuevo'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.wellBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.receipt_long_outlined,
                      size: 18,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Subir ticket de gasto',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCapatazCard(AppProvider provider, UserRole activeRole) {
    if (activeRole == UserRole.capataz) {
      return _ActiveRoleSessionCard(
        roleTitle: 'Sesión activa de Capataz',
        identity: provider.currentIdentity,
        primaryLabel: 'Abrir panel de Capataz',
        onContinue: () => context.go('/capataz'),
        onLogout: _logoutCurrentSession,
      );
    }

    final capatazPass = provider.demoPasswords['capataz@constructcheck.mx'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(18),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sub-switcher: PIN offline vs Correo Capataz
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppTheme.wellBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    _MiniMethodTab(
                      label: 'PIN de Obra',
                      selected: _capatazMethod == 0,
                      onTap: () => setState(() {
                        _capatazMethod = 0;
                        _errorMessage = null;
                      }),
                    ),
                    _MiniMethodTab(
                      label: 'Correo Capataz',
                      selected: _capatazMethod == 1,
                      onTap: () => setState(() {
                        _capatazMethod = 1;
                        _errorMessage = null;
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (_capatazMethod == 0) ...[
                Text(
                  'PIN de 6 dígitos',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 12,
                  ),
                  decoration: const InputDecoration(
                    hintText: '••••••',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                    counterText: '',
                  ),
                  onSubmitted: (_) => _submitCapatazPin(),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submitCapatazPin,
                  icon: _isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.inkOnDark,
                          ),
                        )
                      : const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Ingresar como Capataz'),
                ),
              ] else ...[
                _buildEmailPasswordFields(
                  hintEmail: 'capataz@constructcheck.mx',
                  submitLabel: 'Ingresar como Capataz',
                  onSubmit: () => _submitEmailForRole(UserRole.capataz),
                ),
              ],
            ],
          ),
        ),

        // Test-mode helpers ONLY visible when Test Mode is enabled in Side Panel
        if (provider.isTestMode) ...[
          const SizedBox(height: 12),
          if (_capatazMethod == 0)
            BsAlert(
              variant: BsVariant.warning,
              icon: Icons.science_outlined,
              title: 'Modo prueba activo',
              message: 'PIN de obra configurado: 123456',
              trailing: TextButton(
                onPressed: () {
                  _pinController.text = '123456';
                },
                child: const Text(
                  'Usar',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            )
          else
            _DemoCredentialStrip(
              roleLabel: 'Capataz',
              email: 'capataz@constructcheck.mx',
              password: capatazPass,
              onUse: () {
                _emailController.text = 'capataz@constructcheck.mx';
                if (capatazPass != null && capatazPass.isNotEmpty) {
                  _passwordController.text = capatazPass;
                }
              },
              onEdit: () =>
                  _editDemoPassword('capataz@constructcheck.mx', capatazPass),
            ),
        ],
      ],
    );
  }

  Widget _buildAdminCard(AppProvider provider, UserRole activeRole) {
    if (activeRole == UserRole.admin) {
      return _ActiveRoleSessionCard(
        roleTitle: 'Sesión activa de Administrador',
        identity: provider.currentIdentity,
        primaryLabel: 'Abrir panel de Administrador',
        onContinue: () => context.go('/admin'),
        onLogout: _logoutCurrentSession,
      );
    }

    final adminPass = provider.demoPasswords['admin@constructcheck.mx'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(18),
          body: _buildEmailPasswordFields(
            hintEmail: 'admin@constructcheck.mx',
            submitLabel: 'Ingresar como Administrador',
            onSubmit: () => _submitEmailForRole(UserRole.admin),
          ),
        ),

        // Test-mode helper ONLY visible when Test Mode is enabled in Side Panel
        if (provider.isTestMode) ...[
          const SizedBox(height: 12),
          _DemoCredentialStrip(
            roleLabel: 'Admin',
            email: 'admin@constructcheck.mx',
            password: adminPass,
            onUse: () {
              _emailController.text = 'admin@constructcheck.mx';
              if (adminPass != null && adminPass.isNotEmpty) {
                _passwordController.text = adminPass;
              }
            },
            onEdit: () =>
                _editDemoPassword('admin@constructcheck.mx', adminPass),
          ),
        ],
      ],
    );
  }

  Widget _buildEmailPasswordFields({
    required String hintEmail,
    required String submitLabel,
    required VoidCallback onSubmit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Correo electrónico',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: hintEmail,
            prefixIcon: const Icon(Icons.email_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Contraseña',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          decoration: InputDecoration(
            hintText: 'Ingresa tu contraseña',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 19,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _isLoading ? null : onSubmit,
          icon: _isLoading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.inkOnDark,
                  ),
                )
              : const Icon(Icons.verified_user_outlined, size: 18),
          label: Text(submitLabel),
        ),
      ],
    );
  }
}

class _ProfileSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ProfileSegment({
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
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppTheme.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected ? AppTheme.bsShadowSm : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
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
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniMethodTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MiniMethodTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected ? AppTheme.bsShadowSm : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveRoleSessionCard extends StatelessWidget {
  final String roleTitle;
  final String identity;
  final String primaryLabel;
  final VoidCallback onContinue;
  final VoidCallback onLogout;

  const _ActiveRoleSessionCard({
    required this.roleTitle,
    required this.identity,
    required this.primaryLabel,
    required this.onContinue,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return BsCard(
      bodyPadding: const EdgeInsets.all(20),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.bsAccentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: AppTheme.bsAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roleTitle,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      identity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onContinue,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(primaryLabel),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.bsDanger,
              side: BorderSide(color: AppTheme.bsDangerBorder),
            ),
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 17),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}

class _DemoCredentialStrip extends StatelessWidget {
  final String roleLabel;
  final String email;
  final String? password;
  final VoidCallback onUse;
  final VoidCallback onEdit;

  const _DemoCredentialStrip({
    required this.roleLabel,
    required this.email,
    required this.password,
    required this.onUse,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final hasPass = password != null && password!.isNotEmpty;
    return BsCard(
      bodyPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      body: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BsBadge(
                      text: 'Prueba · $roleLabel',
                      variant: BsVariant.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  hasPass
                      ? 'Contraseña: $password'
                      : 'Toca el lápiz para guardar contraseña de prueba',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: hasPass ? AppTheme.bsAccent : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Editar contraseña de prueba',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.edit_outlined,
              size: 18,
              color: AppTheme.textSecondary,
            ),
            onPressed: onEdit,
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: onUse,
            child: const Text('Usar', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
