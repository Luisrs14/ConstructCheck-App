import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/network_status_badge.dart';

class LoginScreen extends StatefulWidget {
  final String? initialRole;

  const LoginScreen({super.key, this.initialRole});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late int _selectedTab;
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialRole == 'admin' ? 1 : 0;
  }

  @override
  void dispose() {
    _pinController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_selectedTab == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedTab = index;
      _errorMessage = null;
    });
  }

  Future<void> _submitPin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithPin(_pinController.text);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      context.go('/capataz');
    } else {
      setState(() => _errorMessage = result.errorMessage);
    }
  }

  Future<void> _submitEmail() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final expectedRole = widget.initialRole == 'admin'
        ? UserRole.admin
        : widget.initialRole == 'capataz'
            ? UserRole.capataz
            : null;

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithEmailPassword(
      _emailController.text,
      _passwordController.text,
      expectedRole: expectedRole,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      if (result.role == UserRole.admin) {
        context.go('/admin');
      } else if (result.role == UserRole.capataz) {
        context.go('/capataz');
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        title: const Text(
          'Guardar contraseña (modo prueba)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              email,
              style: TextStyle(
                fontWeight: FontWeight.w600,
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
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 40),
              backgroundColor: AppTheme.bsDark,
            ),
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

  Widget _buildDemoAccountTile({
    required String roleLabel,
    required String email,
    required String? password,
    required BsVariant badgeVariant,
  }) {
    final hasPass = password != null && password.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BsBadge(text: roleLabel, variant: badgeVariant),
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
                  hasPass
                      ? 'Contraseña actual: $password'
                      : 'Inicia sesión una vez o toca el lápiz',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: hasPass
                        ? AppTheme.bsAccent
                        : AppTheme.textSecondary,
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
            onPressed: () => _editDemoPassword(email, password),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              _emailController.text = email;
              if (hasPass) {
                _passwordController.text = password;
              }
            },
            child: const Text('Usar', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _logoutFromLogin() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.read<AppProvider>().logoutToKiosco();
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool hasActiveSession = provider.currentRole != UserRole.kiosco;
    final titleText = widget.initialRole == 'admin'
        ? 'Acceso Administrador'
        : widget.initialRole == 'capataz'
            ? 'Acceso Capataz'
            : 'Iniciar sesión';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        title: Text(
          titleText,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        leading: IconButton(
          tooltip: 'Volver al Inicio',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            context.go('/');
          },
        ),
        actions: [
          if (hasActiveSession)
            IconButton(
              tooltip: 'Cerrar sesión actual',
              icon: Icon(Icons.logout_rounded, color: AppTheme.bsDanger),
              onPressed: _logoutFromLogin,
            ),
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
      body: Column(
        children: [
          // Animated segmented pill switcher (Micro-interactions style)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle, width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SegmentButton(
                      label: 'PIN Capataz',
                      icon: Icons.pin_outlined,
                      selected: _selectedTab == 0,
                      onTap: () => _switchTab(0),
                    ),
                  ),
                  Expanded(
                    child: _SegmentButton(
                      label: 'Correo Firebase',
                      icon: Icons.mail_outline_rounded,
                      selected: _selectedTab == 1,
                      onTap: () => _switchTab(1),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_errorMessage != null)
            BsAlert(
              variant: BsVariant.danger,
              icon: Icons.error_outline_rounded,
              message: _errorMessage!,
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            ),

          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _selectedTab == 0
                  ? SingleChildScrollView(
                      key: const ValueKey('pin_tab'),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(16),
                      child: BsCard(
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Acceso rápido de Capataz',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Validación local SHA-256 compatible sin conexión a internet.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'PIN de obra (6 dígitos)',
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
                              onSubmitted: (_) => _submitPin(),
                            ),
                            if (provider.isTestMode) ...[
                              const SizedBox(height: 12),
                              const BsAlert(
                                variant: BsVariant.warning,
                                icon: Icons.science_outlined,
                                message: 'PIN de prueba configurado: 123456',
                              ),
                            ],
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _isLoading ? null : _submitPin,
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
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      key: const ValueKey('email_tab'),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BsCard(
                            body: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Inicio de sesión corporativo',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Autentícate con tu cuenta asignada.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 18),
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
                                  decoration: const InputDecoration(
                                    hintText: 'usuario@constructcheck.mx',
                                    prefixIcon:
                                        Icon(Icons.email_outlined, size: 19),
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
                                  onSubmitted: (_) => _submitEmail(),
                                  decoration: InputDecoration(
                                    hintText: 'Ingresa tu contraseña',
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 19,
                                    ),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 19,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _isLoading ? null : _submitEmail,
                                  icon: _isLoading
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.inkOnDark,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.verified_user_outlined,
                                          size: 18,
                                        ),
                                  label: const Text('Iniciar sesión'),
                                ),
                              ],
                            ),
                          ),
                          if (provider.isTestMode) ...[
                            const SizedBox(height: 14),
                            BsCard(
                              bodyPadding: EdgeInsets.zero,
                              header: Row(
                                children: [
                                  Icon(
                                    Icons.science_outlined,
                                    size: 16,
                                    color: AppTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Modo prueba: perfiles y contraseñas',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              body: Column(
                                children: [
                                  _buildDemoAccountTile(
                                    roleLabel: 'Admin',
                                    email: 'admin@constructcheck.mx',
                                    password: provider.demoPasswords[
                                        'admin@constructcheck.mx'],
                                    badgeVariant: BsVariant.dark,
                                  ),
                                  const Divider(),
                                  _buildDemoAccountTile(
                                    roleLabel: 'Capataz',
                                    email: 'capataz@constructcheck.mx',
                                    password: provider.demoPasswords[
                                        'capataz@constructcheck.mx'],
                                    badgeVariant: BsVariant.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
          KeyboardSafeActionBar(
            label: hasActiveSession
                ? 'Cerrar sesión y volver al inicio'
                : 'Volver al inicio',
            compactLabel: hasActiveSession ? 'Cerrar sesión' : 'Volver',
            icon: hasActiveSession
                ? Icons.logout_rounded
                : Icons.home_outlined,
            destructive: hasActiveSession,
            isKeyboardOpen: keyboardOpen,
            onPressed: hasActiveSession
                ? _logoutFromLogin
                : () => context.go('/'),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected ? AppTheme.bsShadowSm : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
