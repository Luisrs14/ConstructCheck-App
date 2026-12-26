import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/network_status_badge.dart';

class LoginScreen extends StatefulWidget {
  final String? initialRole;

  const LoginScreen({super.key, this.initialRole});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final initialIndex = widget.initialRole == 'admin' ? 1 : 0;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(() {
      if (_errorMessage != null) {
        setState(() => _errorMessage = null);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pinController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.loginWithEmailPassword(
      _emailController.text,
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      if (result.role == UserRole.admin) {
        context.go('/admin');
      } else {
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
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: AppTheme.bsDark, width: 2),
        ),
        title: const Text(
          'Guardar Contraseña (Modo Prueba)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              email,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.bsPrimary,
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
              backgroundColor: AppTheme.bsPrimary,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BsBadge(text: roleLabel, variant: badgeVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        email,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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
                      : 'Contraseña: (inicia sesión una vez o toca el lápiz)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: hasPass
                        ? AppTheme.bsSuccess
                        : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Editar contraseña de prueba',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.edit_outlined,
              size: 18,
              color: AppTheme.textSecondary,
            ),
            onPressed: () => _editDemoPassword(email, password),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: AppTheme.bsPrimary,
              side: const BorderSide(color: AppTheme.bsPrimary),
            ),
            onPressed: () {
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final titleText = widget.initialRole == 'admin'
        ? 'Acceso Administrador'
        : widget.initialRole == 'capataz'
            ? 'Acceso Capataz'
            : 'Iniciar Sesión';

    return Scaffold(
      appBar: AppBar(
        title: Text(titleText),
        leading: IconButton(
          tooltip: 'Volver al Inicio',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: NetworkStatusBadge(
                isOnline: provider.isOnline,
                pendingCount: provider.pendingSyncCount,
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.pin_outlined, size: 19), text: 'PIN Capataz'),
            Tab(
              icon: Icon(Icons.mail_outline_rounded, size: 19),
              text: 'Correo Corporativo',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_errorMessage != null)
            BsAlert(
              variant: BsVariant.danger,
              icon: Icons.error_outline_rounded,
              message: _errorMessage!,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: PIN Rápido de Obra (SHA-256 Offline Ready)
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: BsCard(
                    topAccentColor: AppTheme.bsPrimary,
                    header: const Row(
                      children: [
                        Icon(
                          Icons.engineering_outlined,
                          size: 20,
                          color: AppTheme.bsPrimary,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Acceso Rápido de Capataz',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Validación local SHA-256 compatible incluso sin conexión a internet.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'PIN de Obra (6 dígitos)',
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
                        const SizedBox(height: 12),
                        const BsAlert(
                          variant: BsVariant.info,
                          icon: Icons.info_outline_rounded,
                          message: 'PIN de prueba configurado: 123456',
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.bsPrimary,
                            foregroundColor: AppTheme.bsAccentInk,
                            minimumSize: const Size(double.infinity, 50),
                          ),
                          onPressed: _isLoading ? null : _submitPin,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.bsAccentInk,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 19),
                          label: const Text('Ingresar como Capataz'),
                        ),
                      ],
                    ),
                  ),
                ),

                // TAB 2: Firebase Auth Email & Password
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BsCard(
                        topAccentColor: AppTheme.bsDark,
                        header: const Row(
                          children: [
                            Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 20,
                              color: AppTheme.bsDark,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Inicio de Sesión Corporativo',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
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
                                hintText: 'admin@constructcheck.mx',
                                prefixIcon: Icon(Icons.email_outlined, size: 19),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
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
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.bsPrimary,
                                foregroundColor: AppTheme.bsAccentInk,
                                minimumSize: const Size(double.infinity, 50),
                              ),
                              onPressed: _isLoading ? null : _submitEmail,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.bsAccentInk,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.verified_user_outlined,
                                      size: 19,
                                    ),
                              label: const Text('Autenticar con Firebase'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Demo Credentials Card (Formwork concrete plate)
                      BsCard(
                        bodyPadding: EdgeInsets.zero,
                        header: const Row(
                          children: [
                            Icon(
                              Icons.science_outlined,
                              size: 16,
                              color: AppTheme.textPrimary,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Modo Prueba: Perfiles y Contraseñas',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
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
                              password: provider
                                  .demoPasswords['admin@constructcheck.mx'],
                              badgeVariant: BsVariant.dark,
                            ),
                            const Divider(),
                            _buildDemoAccountTile(
                              roleLabel: 'Capataz',
                              email: 'capataz@constructcheck.mx',
                              password: provider
                                  .demoPasswords['capataz@constructcheck.mx'],
                              badgeVariant: BsVariant.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              decoration: const BoxDecoration(
                color: AppTheme.cardBg,
                border: Border(top: BorderSide(color: AppTheme.bsDark, width: 2)),
              ),
              child: OutlinedButton.icon(
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.home_outlined, size: 19),
                label: const Text('Volver al Portal Principal'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
