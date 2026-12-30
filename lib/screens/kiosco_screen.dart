import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_panel.dart';
import '../widgets/aviso_cambio_dialog.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_banner.dart';
import '../widgets/keyboard_safe_action_bar.dart';
import '../widgets/network_status_badge.dart';

class KioscoScreen extends StatefulWidget {
  const KioscoScreen({super.key});

  @override
  State<KioscoScreen> createState() => _KioscoScreenState();
}

class _KioscoScreenState extends State<KioscoScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  late final PageController _carouselController;
  AppProvider? _liveProviderRef;

  String _query = '';
  bool _useCarousel = true;
  int _carouselIndex = 0;
  bool _showingWorkerAviso = false;

  @override
  void initState() {
    super.initState();
    _carouselController = PageController(viewportFraction: 0.84);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _liveProviderRef = context.read<AppProvider>();
      _liveProviderRef!.startLiveLocationTracking();
    });
  }

  @override
  void dispose() {
    _liveProviderRef?.stopLiveLocationTracking();
    _searchController.dispose();
    _carouselController.dispose();
    super.dispose();
  }

  Future<bool> _drainWorkerAvisos(
    AppProvider provider,
    EmpleadoModel worker,
  ) async {
    if (_showingWorkerAviso || !mounted) return false;
    final pending = provider.avisosPendientesTrabajador(worker.id);
    if (pending.isEmpty) return true;

    _showingWorkerAviso = true;
    try {
      for (final aviso in pending) {
        if (!mounted) return false;
        final accepted = await showAvisoCambioModal(
          context,
          aviso: aviso,
          paraTrabajador: true,
          onConfirm: () => provider.confirmarLecturaAvisoTrabajador(aviso.id),
        );
        if (!accepted) return false;
      }
      return true;
    } finally {
      _showingWorkerAviso = false;
    }
  }

  Future<void> _openWorkerWithAvisosCheck(
    AppProvider provider,
    EmpleadoModel worker,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await _drainWorkerAvisos(provider, worker);
    if (ok && mounted) {
      context.push('/kiosco/escaner/${worker.id}');
    }
  }

  Future<void> _confirmBindPersonalPhone(
    BuildContext context,
    AppProvider provider,
    EmpleadoModel worker,
  ) async {
    if (worker.tieneDispositivoVinculado &&
        worker.dispositivoVinculadoId != provider.deviceId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: const Text(
            'Este trabajador ya está vinculado a otro celular. Solicita al Administrador desvincularlo en RH.',
          ),
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Vincular este celular',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '¿Deseas enlazar este teléfono únicamente al perfil de ${worker.nombre}?\n\n'
          '• En este celular solo aparecerá tu perfil para hacer Check-In y Check-Out.\n'
          '• Tus registros se sincronizan en tiempo real con el celular compartido del Supervisor.\n'
          '• Si cambias de equipo, el Administrador puede desvincularlo desde RH.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Vincular mi celular'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    final err = await provider.vincularEsteCelular(worker);
    if (!mounted) return;
    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        backgroundColor: err == null ? AppTheme.bsSuccess : AppTheme.bsDanger,
        content: Text(
          err ?? 'Celular vinculado a ${worker.nombre}. Ahora estás en modo personal.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final linkedWorker = provider.linkedEmpleado;
    final bool isPersonalMode =
        provider.isPersonalPhoneMode && linkedWorker != null;
    if (isPersonalMode &&
        provider.avisosPendientesTrabajador(linkedWorker.id).isNotEmpty &&
        !_showingWorkerAviso) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _drainWorkerAvisos(provider, linkedWorker);
      });
    }
    final allWorkers = provider.empleadosObraActiva;
    final normalizedQuery = _query.trim().toLowerCase();
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool showOfflineException =
        !provider.isOnline || provider.pendingSyncCount > 0;

    final filteredWorkers = normalizedQuery.isEmpty
        ? allWorkers
        : allWorkers.where((w) {
            return w.nombre.toLowerCase().contains(normalizedQuery) ||
                w.puesto.toLowerCase().contains(normalizedQuery) ||
                w.cuadrilla.toLowerCase().contains(normalizedQuery);
          }).toList();

    final bool showCarouselMode =
        _useCarousel && !keyboardOpen && normalizedQuery.isEmpty;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.surfaceBg,
      drawer: const AppSidePanel(currentRoute: '/kiosco'),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          tooltip: 'Volver al Inicio',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            context.go('/');
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isPersonalMode ? 'Mi Check-In Personal' : obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              isPersonalMode
                  ? '${obra.nombre} · ${obra.horaEntrada}–${obra.horaSalida}'
                  : 'Check-In · ${obra.horaEntrada}–${obra.horaSalida}',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (showOfflineException)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: NetworkStatusBadge(
                  isOnline: provider.isOnline,
                  pendingCount: provider.pendingSyncCount,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Abrir panel de opciones',
            icon: Icon(
              provider.isTestMode && provider.simulateGpsInObra
                  ? Icons.tune_rounded
                  : Icons.menu_rounded,
              color: provider.isTestMode && provider.simulateGpsInObra
                  ? AppTheme.bsAccent
                  : AppTheme.textPrimary,
            ),
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              _scaffoldKey.currentState?.openDrawer();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (!keyboardOpen)
            GeofenceBanner(
              obra: obra,
              distanceMeters: provider.distanceToActiveObraMeters,
              isWithinGeofence: provider.isWithinGeofence,
              isSimulated: provider.simulateGpsInObra,
              isRefreshing: provider.isRefreshingLocation,
              locationError: provider.location.error,
              showTestHint: provider.isTestMode,
              userLat: provider.effectiveLatitud,
              userLng: provider.effectiveLongitud,
              isLiveTracking: provider.isLiveLocationActive,
              showInteractiveMap: true,
              onRefresh: provider.refreshLocation,
            ),

          if (!keyboardOpen && !provider.isOnline)
            BsOfflineBanner(
              pendingCount: provider.pendingSyncCount,
              onRetry: () {
                provider.sincronizarAhora();
              },
            ),

          if (isPersonalMode) ...[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.bsSuccessSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.bsSuccessBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.phonelink_lock_rounded,
                            size: 16,
                            color: AppTheme.bsSuccessText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Celular vinculado a tu perfil · Sincronizado con el Kiosco de obra',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.bsSuccessText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _WorkerCarouselCard(
                        empleado: linkedWorker,
                        lastAsistencia:
                            provider.getLastAsistenciaToday(linkedWorker.id),
                        completedRegularShift: provider
                            .hasCompletedRegularShiftToday(linkedWorker.id),
                        hasOpenOvertime:
                            provider.hasOpenOvertimeToday(linkedWorker.id),
                        onTap: () =>
                            _openWorkerWithAvisosCheck(provider, linkedWorker),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '¿Cambiaste de teléfono? El Administrador puede desvincular este dispositivo en RH.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Search + View mode toggle (Carrusel / Lista)
            Padding(
              padding: EdgeInsets.fromLTRB(12, keyboardOpen ? 10 : 2, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Buscar trabajador...',
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppTheme.textSecondary,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Limpiar búsqueda',
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (!keyboardOpen && normalizedQuery.isEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppTheme.wellBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ViewToggleBtn(
                            icon: Icons.view_carousel_outlined,
                            tooltip: 'Carrusel',
                            selected: _useCarousel,
                            onTap: () => setState(() => _useCarousel = true),
                          ),
                          _ViewToggleBtn(
                            icon: Icons.view_list_rounded,
                            tooltip: 'Lista',
                            selected: !_useCarousel,
                            onTap: () => setState(() => _useCarousel = false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Main Worker Selection Area: Carousel OR List
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: filteredWorkers.isEmpty
                    ? KeyedSubtree(
                        key: const ValueKey('kiosco_empty'),
                        child: _query.isEmpty
                            ? BsEmptyState(
                                icon: Icons.groups_outlined,
                                title: 'Sin personal en ${obra.nombre}',
                                subtitle:
                                    'Aún no hay trabajadores asignados a esta obra. Solicita al Supervisor darlos de alta.',
                              )
                            : BsEmptyState(
                                icon: Icons.person_search_outlined,
                                title: 'Sin coincidencias para "$_query"',
                                subtitle:
                                    'Prueba buscar por otra cuadrilla o puesto, o limpia el filtro.',
                                suggestions: allWorkers
                                    .map((w) => w.cuadrilla)
                                    .where((c) => c.trim().isNotEmpty)
                                    .toSet()
                                    .take(3)
                                    .toList(),
                                onSuggestionTap: (chip) {
                                  _searchController.text = chip;
                                  setState(() => _query = chip);
                                },
                                actionLabel: 'Limpiar búsqueda',
                                onAction: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      )
                    : showCarouselMode
                        ? KeyedSubtree(
                            key: const ValueKey('kiosco_carousel'),
                            child:
                                _buildWorkerCarousel(provider, filteredWorkers),
                          )
                        : KeyedSubtree(
                            key: const ValueKey('kiosco_list'),
                            child: _buildWorkerList(provider, filteredWorkers),
                          ),
              ),
            ),
          ],

          if (keyboardOpen)
            KeyboardSafeActionBar(
              label: 'Volver al Inicio',
              compactLabel: 'Volver',
              icon: Icons.arrow_back_rounded,
              isKeyboardOpen: true,
              onPressed: () => context.go('/'),
            ),
        ],
      ),
    );
  }

  Widget _buildWorkerCarousel(
    AppProvider provider,
    List<EmpleadoModel> workers,
  ) {
    final safeIndex = _carouselIndex.clamp(0, workers.length - 1);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Row(
            children: [
              Text(
                'Desliza y selecciona tu perfil',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '${safeIndex + 1} / ${workers.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _carouselController,
            itemCount: workers.length,
            onPageChanged: (idx) => setState(() => _carouselIndex = idx),
            itemBuilder: (context, index) {
              final worker = workers[index];
              final lastCheck = provider.getLastAsistenciaToday(worker.id);
              final bool isFocused = index == safeIndex;

              return AnimatedScale(
                scale: isFocused ? 1.0 : 0.94,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 10,
                  ),
                  child: _WorkerCarouselCard(
                    empleado: worker,
                    lastAsistencia: lastCheck,
                    completedRegularShift:
                        provider.hasCompletedRegularShiftToday(worker.id),
                    hasOpenOvertime: provider.hasOpenOvertimeToday(worker.id),
                    onBindPhone: () =>
                        _confirmBindPersonalPhone(context, provider, worker),
                    onTap: () => _openWorkerWithAvisosCheck(provider, worker),
                  ),
                ),
              );
            },
          ),
        ),
        if (workers.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 10, top: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                workers.length.clamp(0, 8),
                (i) {
                  final active = i == (safeIndex % workers.length.clamp(1, 8));
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active ? AppTheme.bsAccent : AppTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWorkerList(
    AppProvider provider,
    List<EmpleadoModel> workers,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
          border: Border.all(color: AppTheme.borderSubtle),
          boxShadow: AppTheme.bsShadowSm,
        ),
        clipBehavior: Clip.antiAlias,
        child: ListView.separated(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: workers.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (context, index) {
            final worker = workers[index];
            final lastCheck = provider.getLastAsistenciaToday(worker.id);
            return _WorkerListGroupItem(
              empleado: worker,
              lastAsistencia: lastCheck,
              onTap: () => _openWorkerWithAvisosCheck(provider, worker),
            );
          },
        ),
      ),
    );
  }
}

class _ViewToggleBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ViewToggleBtn({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: selected ? AppTheme.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected ? AppTheme.bsShadowSm : null,
          ),
          child: Icon(
            icon,
            size: 18,
            color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _WorkerCarouselCard extends StatelessWidget {
  final EmpleadoModel empleado;
  final AsistenciaModel? lastAsistencia;
  final bool completedRegularShift;
  final bool hasOpenOvertime;
  final VoidCallback onTap;
  final VoidCallback? onBindPhone;

  const _WorkerCarouselCard({
    required this.empleado,
    required this.lastAsistencia,
    this.completedRegularShift = false,
    this.hasOpenOvertime = false,
    required this.onTap,
    this.onBindPhone,
  });

  @override
  Widget build(BuildContext context) {
    final timeFormat = DateFormat('HH:mm');
    final hasCheck = lastAsistencia != null;
    final isEntrada = lastAsistencia?.esEntrada ?? false;
    final nextAction = !hasCheck
        ? 'Registrar Entrada'
        : hasOpenOvertime
            ? 'Salida Tiempo Extra'
            : completedRegularShift
                ? 'Entrada Tiempo Extra'
                : isEntrada
                    ? 'Registrar Salida'
                    : 'Registrar Entrada';

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact =
            constraints.hasBoundedHeight && constraints.maxHeight < 340;
        final double avatarRadius = compact ? 28 : 40;
        final double pad = compact ? 14 : 20;

        Widget avatar;
        if (empleado.fotoBase64 != null && empleado.fotoBase64!.isNotEmpty) {
          try {
            final bytes = base64Decode(empleado.fotoBase64!);
            avatar = CircleAvatar(
              radius: avatarRadius,
              backgroundColor: AppTheme.bsDark,
              backgroundImage: MemoryImage(bytes),
            );
          } catch (_) {
            avatar = _initialsAvatar(radius: avatarRadius);
          }
        } else {
          avatar = _initialsAvatar(radius: avatarRadius);
        }

        return TactileScale(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.all(pad),
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.borderSubtle),
              boxShadow: AppTheme.bsShadowSm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                avatar,
                SizedBox(height: compact ? 8 : 14),
                Text(
                  empleado.nombre,
                  textAlign: TextAlign.center,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 17 : 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${empleado.puesto} · ${empleado.cuadrilla}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(height: compact ? 8 : 12),
                BsBadge(
                  text: !hasCheck
                      ? 'Sin registro hoy'
                      : '${lastAsistencia!.tipo}${lastAsistencia!.esTiempoExtra ? ' TE' : ''} · ${timeFormat.format(lastAsistencia!.timestamp)}',
                  variant: !hasCheck
                      ? BsVariant.secondary
                      : lastAsistencia!.esTiempoExtra
                          ? BsVariant.info
                          : isEntrada
                              ? BsVariant.success
                              : BsVariant.warning,
                  icon: !hasCheck
                      ? Icons.schedule_rounded
                      : lastAsistencia!.esTiempoExtra
                          ? Icons.more_time_rounded
                          : isEntrada
                              ? Icons.login_rounded
                              : Icons.logout_rounded,
                ),
                const Spacer(),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: completedRegularShift
                        ? const Color(0xFF0E7490)
                        : AppTheme.bsAccent,
                    foregroundColor: completedRegularShift
                        ? Colors.white
                        : AppTheme.bsAccentInk,
                    minimumSize: Size(double.infinity, compact ? 44 : 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: onTap,
                  icon: Icon(
                    completedRegularShift
                        ? Icons.more_time_rounded
                        : Icons.face_retouching_natural_rounded,
                    size: 19,
                  ),
                  label: Text(nextAction),
                ),
                if (onBindPhone != null) ...[
                  SizedBox(height: compact ? 2 : 6),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.textSecondary,
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onBindPhone,
                    icon: Icon(
                      empleado.tieneDispositivoVinculado
                          ? Icons.phonelink_lock_rounded
                          : Icons.smartphone_rounded,
                      size: 14,
                    ),
                    label: Text(
                      empleado.tieneDispositivoVinculado
                          ? 'Celular ya vinculado'
                          : 'Vincular a este celular',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _initialsAvatar({double radius = 40}) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.wellBg,
      child: Text(
        empleado.iniciales,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w800,
          fontSize: radius >= 36 ? 24 : 18,
        ),
      ),
    );
  }
}

class _WorkerListGroupItem extends StatelessWidget {
  final EmpleadoModel empleado;
  final AsistenciaModel? lastAsistencia;
  final VoidCallback onTap;

  const _WorkerListGroupItem({
    required this.empleado,
    required this.lastAsistencia,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final timeFormat = DateFormat('HH:mm');
    final hasCheck = lastAsistencia != null;
    final isEntrada = lastAsistencia?.esEntrada ?? false;

    Widget avatar;
    if (empleado.fotoBase64 != null && empleado.fotoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(empleado.fotoBase64!);
        avatar = CircleAvatar(
          radius: 22,
          backgroundColor: AppTheme.bsDark,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (_) {
        avatar = _buildInitialsAvatar();
      }
    } else {
      avatar = _buildInitialsAvatar();
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    empleado.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${empleado.puesto} · ${empleado.cuadrilla}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (hasCheck) ...[
                    const SizedBox(height: 5),
                    BsBadge(
                      text:
                          '${lastAsistencia!.tipo} · ${timeFormat.format(lastAsistencia!.timestamp)}',
                      variant: isEntrada ? BsVariant.success : BsVariant.warning,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bsAccent,
                borderRadius: BorderRadius.circular(AppTheme.bsRadius),
              ),
              child: Icon(
                Icons.face_retouching_natural_rounded,
                color: AppTheme.bsAccentInk,
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialsAvatar() {
    return CircleAvatar(
      radius: 22,
      backgroundColor: AppTheme.wellBg,
      child: Text(
        empleado.iniciales,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}
