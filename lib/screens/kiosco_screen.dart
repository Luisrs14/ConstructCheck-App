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
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              'Quiosco Trabajador · ${obra.horaEntrada}–${obra.horaSalida}',
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFFADB5BD),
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
                  : Icons.more_vert_rounded,
              color: provider.simulateGpsInObra
                  ? AppTheme.bsSuccessSoft
                  : Colors.white,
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
          // Bootstrap Alert Geofence Monitor
          GeofenceBanner(
            obra: obra,
            distanceMeters: provider.distanceToActiveObraMeters,
            isWithinGeofence: provider.isWithinGeofence,
            isSimulated: provider.simulateGpsInObra,
            isRefreshing: provider.isRefreshingLocation,
            locationError: provider.location.error,
            onRefresh: provider.refreshLocation,
          ),

          // Compact Bootstrap switch bar for indoor GPS simulation
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.bsRadius),
              border: Border.all(color: AppTheme.borderSubtle),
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
                  activeTrackColor: AppTheme.bsSuccess,
                  onChanged: provider.toggleSimulateGps,
                ),
              ],
            ),
          ),

          // Bootstrap Input-Group Search
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar trabajador por nombre, puesto o cuadrilla...',
                prefixIcon: const Icon(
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

          // Bootstrap Card + List-Group for Workers
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
                  border: Border.all(color: AppTheme.borderSubtle),
                  boxShadow: AppTheme.bsShadowSm,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Card Header
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        color: AppTheme.cardHeaderBg,
                        border: Border(
                          bottom: BorderSide(color: AppTheme.borderSubtle),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Personal en Obra',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          BsBadge(
                            text: '${filteredWorkers.length}',
                            variant: BsVariant.primary,
                            pill: true,
                          ),
                          const Spacer(),
                          const Text(
                            'Selecciona tu nombre',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // List Group Body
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
                                      size: 44,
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
            color: Colors.white,
            border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
          ),
          child: OutlinedButton.icon(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.switch_account_outlined, size: 19),
            label: const Text('Cambiar Tipo de Usuario (Inicio)'),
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
        avatar = CircleAvatar(
          radius: 23,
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
                    style: const TextStyle(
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
                              : '${lastAsistencia!.tipo} · ${timeFormat.format(lastAsistencia!.timestamp)}',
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bsPrimary,
                borderRadius: BorderRadius.circular(AppTheme.bsRadius),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.face_retouching_natural_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Checar',
                    style: TextStyle(
                      color: Colors.white,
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
    return CircleAvatar(
      radius: 23,
      backgroundColor: AppTheme.bsDark,
      child: Text(
        empleado.iniciales,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
  }
}
