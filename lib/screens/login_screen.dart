import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/network_status_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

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
    _tabController = TabController(length: 2, vsync: this);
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Acceso Capataz / Admin'),
        leading: IconButton(
          tooltip: 'Volver al Quiosco',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kiosco'),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: NetworkStatusBadge(
              isOnline: provider.isOnline,
              pendingCount: provider.pendingSyncCount,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.pin_rounded), text: 'PIN DE OBRA'),
            Tab(icon: Icon(Icons.mail_lock_rounded), text: 'CORREO FIREBASE'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_errorMessage != null)
            Container(
              width: double.infinity,
              color: AppTheme.redSoft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppTheme.redDanger,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: AppTheme.redDanger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: PIN Rápido de Obra (SHA-256 Offline Ready)
                SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 10),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppTheme.navyPrimary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.engineering_rounded,
                            size: 48,
                            color: AppTheme.navyPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Acceso Rápido de Capataz',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Validación local SHA-256 compatible con modo sin conexión.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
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
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 12,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'PIN de Obra (6 dígitos)',
                          hintText: '••••••',
                          prefixIcon: Icon(Icons.lock_rounded),
                          counterText: '',
                        ),
                        onSubmitted: (_) => _submitPin(),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'PIN de prueba configurado: 123456',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 22),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.orangeAction,
                          minimumSize: const Size(double.infinity, 58),
                        ),
                        onPressed: _isLoading ? null : _submitPin,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.login_rounded),
                        label: const Text('INGRESAR COMO CAPATAZ'),
                      ),
                    ],
                  ),
                ),

                // TAB 2: Firebase Auth Email & Password
                SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      const Text(
                        'Inicio de Sesión Corporativo',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Inicia sesión con tu cuenta de Firebase Auth asignada.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Correo Electrónico',
                          hintText: 'admin@constructcheck.mx',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitEmail(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.password_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                            ),
                            onPressed: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(
                              Icons.admin_panel_settings_rounded,
                              size: 16,
                            ),
                            label: const Text('admin@constructcheck.mx'),
                            onPressed: () {
                              _emailController.text = 'admin@constructcheck.mx';
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.engineering_rounded,
                              size: 16,
                            ),
                            label: const Text('capataz@constructcheck.mx'),
                            onPressed: () {
                              _emailController.text =
                                  'capataz@constructcheck.mx';
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.navyPrimary,
                          minimumSize: const Size(double.infinity, 58),
                        ),
                        onPressed: _isLoading ? null : _submitEmail,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.verified_user_rounded),
                        label: const Text('AUTENTICAR CON FIREBASE'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: OutlinedButton.icon(
                onPressed: () => context.go('/kiosco'),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Regresar a Modo Quiosco'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
