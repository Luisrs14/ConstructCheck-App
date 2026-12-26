import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_banner.dart';
import '../widgets/network_status_badge.dart';

class KioscoScreen extends StatefulWidget {
  const KioscoScreen({super.key});

  @override
  State<KioscoScreen> createState() => _KioscoScreenState();
}

class _KioscoScreenState extends State<KioscoScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obra = provider.activeObra;
    final allWorkers = provider.empleadosObraActiva;
    final normalizedQuery = _query.trim().toLowerCase();

    final filteredWorkers = normalizedQuery.isEmpty
        ? allWorkers
        : allWorkers.where((w) {
            return w.nombre.toLowerCase().contains(normalizedQuery) ||
                w.puesto.toLowerCase().contains(normalizedQuery) ||
                w.cuadrilla.toLowerCase().contains(normalizedQuery);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: const Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          tooltip: 'Volver al Inicio',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              'Quiosco (${obra.horaEntrada} a ${obra.horaSalida})',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(
              child: NetworkStatusBadge(
                isOnline: provider.isOnline,
                pendingCount: provider.pendingSyncCount,
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones GPS',
            icon: Icon(
              provider.simulateGpsInObra
                  ? Icons.gps_fixed_rounded
                  : Icons.more_horiz_rounded,
              color: provider.simulateGpsInObra
                  ? AppTheme.bsAccent
                  : AppTheme.textPrimary,
            ),
            onSelected: (value) {
              if (value == 'toggle_sim') {
                provider.toggleSimulateGps(!provider.simulateGpsInObra);
              } else if (value == 'refresh_gps') {
                provider.refreshLocation();
              } else if (value == 'home') {
                context.go('/');
              }
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem<String>(
                value: 'toggle_sim',
                checked: provider.simulateGpsInObra,
                child: const Text('Simular GPS en Obra'),
              ),
              const PopupMenuItem<String>(
                value: 'refresh_gps',
                child: Row(
                  children: [
                    Icon(Icons.my_location_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Actualizar ubicación GPS'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'home',
                child: Row(
                  children: [
                    Icon(Icons.home_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Ir al Portal Principal'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          GeofenceBanner(
            obra: obra,
            distanceMeters: provider.distanceToActiveObraMeters,
            isWithinGeofence: provider.isWithinGeofence,
            isSimulated: provider.simulateGpsInObra,
            isRefreshing: provider.isRefreshingLocation,
            locationError: provider.location.error,
            onRefresh: provider.refreshLocation,
          ),

          // Modern subtle GPS simulation switch row
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderSubtle, width: 1),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.science_outlined,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Simular GPS en Obra (pruebas interiores)',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: provider.simulateGpsInObra,
                  activeTrackColor: AppTheme.bsAccent,
                  onChanged: provider.toggleSimulateGps,
                ),
              ],
            ),
          ),

          // Clean ReUI search input
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, puesto o cuadrilla…',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 19,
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

          // Modern ReUI clean table/list container
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
                  border: Border.all(color: AppTheme.borderSubtle, width: 1),
                  boxShadow: AppTheme.bsShadowSm,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      decoration: const BoxDecoration(
                        color: AppTheme.cardHeaderBg,
                        border: Border(
                          bottom: BorderSide(color: AppTheme.ruleHair, width: 1),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Personal en obra',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          BsBadge(
                            text: '${filteredWorkers.length}',
                            variant: BsVariant.secondary,
                            pill: true,
                          ),
                          const Spacer(),
                          const Text(
                            'Toca para checar',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: filteredWorkers.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.person_search_outlined,
                                      size: 42,
                                      color: AppTheme.textSecondary,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      _query.isEmpty
                                          ? 'No hay trabajadores cargados para ${obra.nombre}.'
                                          : 'Sin coincidencias para "$_query".',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filteredWorkers.length,
                              separatorBuilder: (_, _) => const Divider(),
                              itemBuilder: (context, index) {
                                final worker = filteredWorkers[index];
                                final lastCheck = provider
                                    .getLastAsistenciaToday(worker.id);
                                return _WorkerListGroupItem(
                                  empleado: worker,
                                  lastAsistencia: lastCheck,
                                  onTap: () => context
                                      .push('/kiosco/escaner/${worker.id}'),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: AppTheme.cardBg,
            border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
          ),
          child: OutlinedButton.icon(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.switch_account_outlined, size: 18),
            label: const Text('Cambiar perfil'),
          ),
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
        avatar = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 44,
            height: 44,
            fit: BoxFit.cover,
          ),
        );
      } catch (_) {
        avatar = _buildInitialsAvatar();
      }
    } else {
      avatar = _buildInitialsAvatar();
    }

    return TactileScale(
      pressedScale: 0.985,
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
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${empleado.puesto}, ${empleado.cuadrilla}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: BsBadge(
                          text: !hasCheck
                              ? 'Sin checada hoy'
                              : '${lastAsistencia!.tipo} ${timeFormat.format(lastAsistencia!.timestamp)}',
                          variant: !hasCheck
                              ? BsVariant.secondary
                              : isEntrada
                                  ? BsVariant.success
                                  : BsVariant.warning,
                          icon: !hasCheck
                              ? Icons.schedule_rounded
                              : isEntrada
                                  ? Icons.login_rounded
                                  : Icons.logout_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bsDark,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.face_retouching_natural_rounded,
                    color: AppTheme.inkOnDark,
                    size: 16,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Checar',
                    style: TextStyle(
                      color: AppTheme.inkOnDark,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialsAvatar() {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.wellBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
      ),
      child: Text(
        empleado.iniciales,
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 14.5,
        ),
      ),
    );
  }
}
