import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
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
        toolbarHeight: 68,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              obra.nombre,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Horario: ${obra.horaEntrada} - ${obra.horaSalida}  •  Quiosco Biométrico',
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.white70,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: NetworkStatusBadge(
              isOnline: provider.isOnline,
              pendingCount: provider.pendingSyncCount,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de prueba GPS',
            icon: Icon(
              provider.simulateGpsInObra
                  ? Icons.gps_fixed_rounded
                  : Icons.tune_rounded,
              color: provider.simulateGpsInObra
                  ? AppTheme.greenSoft
                  : Colors.white,
            ),
            onSelected: (value) {
              if (value == 'toggle_sim') {
                provider.toggleSimulateGps(!provider.simulateGpsInObra);
              } else if (value == 'refresh_gps') {
                provider.refreshLocation();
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
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Traffic-light GPS Geofence Monitor Banner
          GeofenceBanner(
            obra: obra,
            distanceMeters: provider.distanceToActiveObraMeters,
            isWithinGeofence: provider.isWithinGeofence,
            isSimulated: provider.simulateGpsInObra,
            isRefreshing: provider.isRefreshingLocation,
            locationError: provider.location.error,
            onRefresh: provider.refreshLocation,
          ),

          // Discrete inline switch for "Simular GPS en Obra"
          Container(
            color: AppTheme.navyPrimary.withValues(alpha: 0.05),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.science_outlined,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Simular GPS en Obra (pruebas interiores/emulador)',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: provider.simulateGpsInObra,
                  activeTrackColor: AppTheme.greenSuccess,
                  onChanged: provider.toggleSimulateGps,
                ),
              ],
            ),
          ),

          // Instant Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar trabajador por nombre, puesto o cuadrilla...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.navyPrimary,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Limpiar búsqueda',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Text(
                  'PERSONAL EN OBRA (${filteredWorkers.length})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.navyPrimary,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                Text(
                  'Toca tu tarjeta para checar',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),

          // Workers List
          Expanded(
            child: filteredWorkers.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.engineering_outlined,
                            size: 56,
                            color: AppTheme.navyPrimary.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty
                                ? 'No hay trabajadores cargados para ${obra.nombre}.'
                                : 'No se encontraron coincidencias para "$_query".',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                    itemCount: filteredWorkers.length,
                    itemBuilder: (context, index) {
                      final worker = filteredWorkers[index];
                      final lastCheck =
                          provider.getLastAsistenciaToday(worker.id);
                      return _WorkerKioscoCard(
                        empleado: worker,
                        lastAsistencia: lastCheck,
                        onTap: () => context.push('/kiosco/escaner/${worker.id}'),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.navyPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 58),
            ),
            onPressed: () => context.push('/login'),
            icon: const Icon(Icons.admin_panel_settings_rounded, size: 22),
            label: const Text('Acceso Capataz / Admin (PIN o Correo)'),
          ),
        ),
      ),
    );
  }
}

class _WorkerKioscoCard extends StatelessWidget {
  final EmpleadoModel empleado;
  final AsistenciaModel? lastAsistencia;
  final VoidCallback onTap;

  const _WorkerKioscoCard({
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
          radius: 28,
          backgroundColor: AppTheme.navyPrimary,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (_) {
        avatar = _buildInitialsAvatar();
      }
    } else {
      avatar = _buildInitialsAvatar();
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      empleado.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${empleado.puesto}  •  ${empleado.cuadrilla}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: !hasCheck
                            ? AppTheme.surfaceBg
                            : isEntrada
                                ? AppTheme.greenSoft
                                : AppTheme.orangeSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            !hasCheck
                                ? Icons.schedule_rounded
                                : isEntrada
                                    ? Icons.login_rounded
                                    : Icons.logout_rounded,
                            size: 14,
                            color: !hasCheck
                                ? AppTheme.textSecondary
                                : isEntrada
                                    ? AppTheme.greenSuccess
                                    : AppTheme.orangeAction,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              !hasCheck
                                  ? 'Sin checada hoy'
                                  : 'Última: ${lastAsistencia!.tipo} ${timeFormat.format(lastAsistencia!.timestamp)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: !hasCheck
                                    ? AppTheme.textSecondary
                                    : isEntrada
                                        ? AppTheme.greenSuccess
                                        : AppTheme.orangeAction,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.navyPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.face_retouching_natural_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInitialsAvatar() {
    return CircleAvatar(
      radius: 28,
      backgroundColor: AppTheme.navyPrimary,
      child: Text(
        empleado.iniciales,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 18,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
