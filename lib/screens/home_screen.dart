import 'package:flutter/foundation.dart' show kIsWeb;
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
import '../widgets/smooth_segmented_control.dart';

/// Production-clean unified Login Index (`/`).
/// - Trabajador enters Check-In carousel directly with a single button (no credentials).
/// - Supervisor & Admin authenticate strictly into their respective profile.
/// - Switching profiles or returning to Home closes any active privileged session automatically.
/// - ONLY the hamburger button opens [AppSidePanel].
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AnimationController _entryController;

  int _selectedProfileIdx = 0; // 0 = Trabajador, 1 = Supervisor, 2 = Admin, 3 = Dev (solo modo prueba)
  int _profileDirection = 1;
  int _supervisorMethod = 0; // 0 = PIN de obra, 1 = Correo
  int _methodDirection = 1;

  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  UserRole _selectedProfileFor(bool isTestMode) {
    final safeIdx = !isTestMode && _selectedProfileIdx > 2 ? 0 : _selectedProfileIdx;
    return switch (safeIdx) {
      1 => UserRole.supervisor,
      2 => UserRole.admin,
      3 => UserRole.dev,
      _ => UserRole.kiosco,
    };
  }

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    )..forward();

    // Ensure any previous privileged session is closed upon entering the login index
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<AppProvider>();
      if (provider.currentRole != UserRole.kiosco) {
        provider.logoutToKiosco();
      }
    });
  }

  @override
  void dispose() {
    _entryController.dispose();
    _pinController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _selectProfileIndex(int index) async {
    if (_selectedProfileIdx == index) return;
    FocusManager.instance.primaryFocus?.unfocus();

    // Auto-close any active privileged session whenever switching profiles
    final provider = context.read<AppProvider>();
    if (provider.currentRole != UserRole.kiosco) {
      await provider.logoutToKiosco();
    }

    if (!mounted) return;
    setState(() {
      _profileDirection = index > _selectedProfileIdx ? 1 : -1;
      _selectedProfileIdx = index;
      _errorMessage = null;
      _pinController.clear();
      _emailController.clear();
      _passwordController.clear();
    });
  }

  Future<void> _enterKiosco() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final provider = context.read<AppProvider>();
    if (provider.currentRole != UserRole.kiosco) {
      await provider.logoutToKiosco();
    }
    if (mounted) context.push('/kiosco');
  }

  Future<void> _submitSupervisorPin() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithPin(_pinController.text);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success && result.role == UserRole.supervisor) {
      _pinController.clear();
      context.go('/supervisor');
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
      } else if (expectedRole == UserRole.dev) {
        context.go('/dev');
      } else if (expectedRole == UserRole.supervisor) {
        context.go('/supervisor');
      }
    } else {
      setState(() => _errorMessage = result.errorMessage);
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
            // Clean top bar: ONLY hamburger button opens the side panel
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
                    const BsBadge(
                      text: 'Prueba',
                      variant: BsVariant.warning,
                      icon: Icons.science_outlined,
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

            // Main Login Surface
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
                    keyboardOpen ? 10 : 24,
                    18,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: keyboardOpen
                            ? const SizedBox.shrink()
                            : Column(
                                children: [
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
                                  const SizedBox(height: 20),
                                ],
                              ),
                      ),

                      // Smooth sliding-pill profile selector (3 in Production, 4 with Dev in Test Mode)
                      SmoothSegmentedControl(
                        selectedIndex: !provider.isTestMode && _selectedProfileIdx > 2
                            ? 0
                            : _selectedProfileIdx,
                        onChanged: _selectProfileIndex,
                        items: [
                          const SmoothSegmentItem(
                            label: 'Trabajador',
                            icon: Icons.badge_outlined,
                          ),
                          const SmoothSegmentItem(
                            label: 'Supervisor',
                            icon: Icons.engineering_outlined,
                          ),
                          const SmoothSegmentItem(
                            label: 'Admin',
                            icon: Icons.admin_panel_settings_outlined,
                          ),
                          if (provider.isTestMode)
                            const SmoothSegmentItem(
                              label: 'Dev',
                              icon: Icons.developer_mode_rounded,
                            ),
                        ],
                      ),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: _errorMessage != null
                            ? Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: BsAlert(
                                  variant: BsVariant.danger,
                                  icon: Icons.error_outline_rounded,
                                  message: _errorMessage!,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      const SizedBox(height: 16),

                      SmoothContentSwitcher(
                        direction: _profileDirection,
                        child: KeyedSubtree(
                          key: ValueKey(_selectedProfileFor(provider.isTestMode)),
                          child: switch (_selectedProfileFor(provider.isTestMode)) {
                            UserRole.kiosco => _buildTrabajadorCard(provider),
                            UserRole.supervisor =>
                              _buildSupervisorCard(provider),
                            UserRole.admin => _buildAdminCard(provider),
                            UserRole.dev => _buildDevCard(provider),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Always reachable bar ONLY when keyboard is deployed
            if (keyboardOpen)
              KeyboardSafeActionBar(
                label: 'Cambiar a Trabajador',
                compactLabel: 'Trabajador',
                icon: Icons.badge_outlined,
                isKeyboardOpen: true,
                onPressed: () => _selectProfileIndex(0),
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
                          '${obra.horaEntrada}–${obra.horaSalida} · $presentes/$total presentes',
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
                label: const Text('Entrar a Check-In'),
              ),
            ],
          ),
        ),
        if (provider.empleadosAutorizadosGastos.isNotEmpty) ...[
          const SizedBox(height: 12),
          BsCard(
            bodyPadding: EdgeInsets.zero,
            body: TactileScale(
              pressedScale: 0.985,
              onTap: () => context.push('/gastos/nuevo'),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                        'Subir ticket de gasto (comisión)',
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
      ],
    );
  }

  Widget _buildEmulatorQuickRoleCard({
    required IconData icon,
    required String title,
    required String buttonLabel,
    required VoidCallback onEnter,
  }) {
    return BsCard(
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
                child: Icon(icon, color: AppTheme.bsAccent, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Acceso directo en emulador (sin afectar tu sesión web)',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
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
            onPressed: onEnter,
            icon: const Icon(Icons.arrow_forward_rounded, size: 20),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }

  Widget _buildSupervisorCard(AppProvider provider) {
    if (kIsWeb) {
      return _buildEmulatorQuickRoleCard(
        icon: Icons.engineering_outlined,
        title: 'Panel de Supervisor',
        buttonLabel: 'Entrar como Supervisor',
        onEnter: () {
          provider.enterEmulatorRole(UserRole.supervisor);
          context.go('/supervisor');
        },
      );
    }

    final supervisorPass =
        provider.demoPasswords['supervisor@constructcheck.mx'] ??
            provider.demoPasswords['capataz@constructcheck.mx'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(18),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SmoothSegmentedControl(
                height: 40,
                borderRadius: 11,
                selectedIndex: _supervisorMethod,
                onChanged: (idx) => setState(() {
                  _methodDirection = idx > _supervisorMethod ? 1 : -1;
                  _supervisorMethod = idx;
                  _errorMessage = null;
                }),
                items: const [
                  SmoothSegmentItem(label: 'PIN de Obra'),
                  SmoothSegmentItem(label: 'Correo'),
                ],
              ),
              const SizedBox(height: 18),
              SmoothContentSwitcher(
                direction: _methodDirection,
                child: _supervisorMethod == 0
                    ? Column(
                        key: const ValueKey('sup_pin'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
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
                            onSubmitted: (_) => _submitSupervisorPin(),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _isLoading ? null : _submitSupervisorPin,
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
                            label: const Text('Ingresar como Supervisor'),
                          ),
                        ],
                      )
                    : KeyedSubtree(
                        key: const ValueKey('sup_email'),
                        child: _buildEmailPasswordFields(
                          hintEmail: 'supervisor@constructcheck.mx',
                          submitLabel: 'Ingresar como Supervisor',
                          onSubmit: () =>
                              _submitEmailForRole(UserRole.supervisor),
                        ),
                      ),
              ),
            ],
          ),
        ),

        // Test-mode helpers ONLY visible when Test Mode is enabled in Side Panel
        if (provider.isTestMode) ...[
          const SizedBox(height: 12),
          if (_supervisorMethod == 0)
            BsAlert(
              variant: BsVariant.warning,
              icon: Icons.science_outlined,
              title: 'Modo prueba',
              message: 'PIN de obra: 123456',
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
              roleLabel: 'Supervisor',
              email: 'supervisor@constructcheck.mx',
              password: supervisorPass,
              onUse: () {
                _emailController.text = 'supervisor@constructcheck.mx';
                if (supervisorPass != null && supervisorPass.isNotEmpty) {
                  _passwordController.text = supervisorPass;
                }
              },
              onEdit: () => _editDemoPassword(
                'supervisor@constructcheck.mx',
                supervisorPass,
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildAdminCard(AppProvider provider) {
    if (kIsWeb) {
      return _buildEmulatorQuickRoleCard(
        icon: Icons.admin_panel_settings_outlined,
        title: 'Panel de Administrador',
        buttonLabel: 'Entrar como Administrador',
        onEnter: () {
          provider.enterEmulatorRole(UserRole.admin);
          context.go('/admin');
        },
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

  Widget _buildDevCard(AppProvider provider) {
    if (kIsWeb) {
      return _buildEmulatorQuickRoleCard(
        icon: Icons.developer_mode_rounded,
        title: 'Panel Dev (Kanban · PRD · SDLC)',
        buttonLabel: 'Entrar como Desarrollador',
        onEnter: () {
          provider.enterEmulatorRole(UserRole.dev);
          context.go('/dev');
        },
      );
    }

    final devPass = provider.demoPasswords['dev@constructcheck.mx'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BsCard(
          bodyPadding: const EdgeInsets.all(18),
          body: _buildEmailPasswordFields(
            hintEmail: 'dev@constructcheck.mx',
            submitLabel: 'Ingresar como Desarrollador',
            onSubmit: () => _submitEmailForRole(UserRole.dev),
          ),
        ),
        const SizedBox(height: 12),
        _DemoCredentialStrip(
          roleLabel: 'Dev',
          email: 'dev@constructcheck.mx',
          password: devPass,
          onUse: () {
            _emailController.text = 'dev@constructcheck.mx';
            if (devPass != null && devPass.isNotEmpty) {
              _passwordController.text = devPass;
            }
          },
          onEdit: () => _editDemoPassword('dev@constructcheck.mx', devPass),
        ),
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
              : const Icon(Icons.login_rounded, size: 18),
          label: Text(submitLabel),
        ),
      ],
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
      bodyPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      body: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BsBadge(text: roleLabel, variant: BsVariant.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        email,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  hasPass ? 'Clave: $password' : 'Toca el lápiz para guardar',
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
            onPressed: onEdit,
            icon: Icon(
              Icons.edit_outlined,
              size: 18,
              color: AppTheme.textSecondary,
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: onUse,
            child: const Text('Usar', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
