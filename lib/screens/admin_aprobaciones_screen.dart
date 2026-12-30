import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/asistencia_model.dart';
import '../models/gasto_ticket_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_diff_preview.dart';
import '../widgets/overtime_detail_modal.dart';
import '../widgets/smooth_segmented_control.dart';

/// Centro Unificado de Aprobaciones del Administrador (App móvil):
/// Lista minimalista en todas las categorías -> al tocar cualquier fila abre
/// ventana emergente centrada con fondo difuminado (blur) y transición smooth,
/// incluyendo tabla comparativa exacta (Actual -> Propuesto) para Cambios Obra/RH.
class AdminAprobacionesScreen extends StatefulWidget {
  const AdminAprobacionesScreen({super.key});

  @override
  State<AdminAprobacionesScreen> createState() =>
      _AdminAprobacionesScreenState();
}

class _AdminAprobacionesScreenState extends State<AdminAprobacionesScreen> {
  int _tab = 0; // 0 = Pendientes, 1 = Historial
  String _category = 'ALL'; // ALL | CAMBIOS | HORAS_EXTRA | PRESUPUESTO | RETARDOS

  int _parseMin(String hhmm, int fallback) {
    final p = hhmm.split(':');
    if (p.length < 2) return fallback;
    final h = int.tryParse(p[0].trim());
    final m = int.tryParse(p[1].trim());
    return (h == null || m == null) ? fallback : h * 60 + m;
  }

  /// Centered smooth blurred modal shell shared across all approval types.
  Future<void> _showBlurredApprovalModal({
    required WidgetBuilder builder,
  }) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Cerrar detalle',
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, _) => Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: const SizedBox.expand(),
            ),
          ),
          Center(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                24,
                16,
                24 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Material(
                color: AppTheme.cardBg, // Strictly 100% solid opaque surface
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.bsRadiusXl),
                  side: BorderSide(color: AppTheme.borderSubtle, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpace.s24),
                    child: builder(ctx),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  List<({String label, String before, String after, bool changed})>
      _buildCambioDiffs(
    SolicitudCambioModel item,
    Map<String, ObraModel> obraMap,
  ) {
    final prev = item.datosAnteriores;
    final next = item.datosPropuestos;

    String fmtNum(dynamic v, [int dec = 5]) {
      final n = v is num ? v.toDouble() : double.tryParse('$v');
      return n != null ? n.toStringAsFixed(dec) : '—';
    }

    String fmtVal(dynamic v) {
      if (v == null || '$v'.trim().isEmpty) return '—';
      if (v is bool) return v ? 'Sí' : 'No';
      return '$v';
    }

    if (item.tipo == SolicitudCambioModel.tipoObraConfig) {
      final liveObra = obraMap[item.targetId.isNotEmpty ? item.targetId : item.obraId];
      final oldLat = prev['latitud'] ?? liveObra?.latitud;
      final oldLng = prev['longitud'] ?? liveObra?.longitud;
      final oldRadio = prev['radioMetros'] ?? liveObra?.radioMetros;
      final oldIn = prev['horaEntrada'] ?? liveObra?.horaEntrada;
      final oldOut = prev['horaSalida'] ?? liveObra?.horaSalida;

      final newLat = next['latitud'] ?? oldLat;
      final newLng = next['longitud'] ?? oldLng;
      final newRadio = next['radioMetros'] ?? oldRadio;
      final newIn = next['horaEntrada'] ?? oldIn;
      final newOut = next['horaSalida'] ?? oldOut;

      final oldLatD = oldLat is num ? oldLat.toDouble() : double.tryParse('$oldLat');
      final newLatD = newLat is num ? newLat.toDouble() : double.tryParse('$newLat');
      final oldLngD = oldLng is num ? oldLng.toDouble() : double.tryParse('$oldLng');
      final newLngD = newLng is num ? newLng.toDouble() : double.tryParse('$newLng');
      final oldRadD = oldRadio is num ? oldRadio.toDouble() : double.tryParse('$oldRadio');
      final newRadD = newRadio is num ? newRadio.toDouble() : double.tryParse('$newRadio');

      return [
        (
          label: 'Latitud',
          before: fmtNum(oldLat),
          after: fmtNum(newLat),
          changed: oldLatD != null && newLatD != null && (oldLatD - newLatD).abs() > 0.000001,
        ),
        (
          label: 'Longitud',
          before: fmtNum(oldLng),
          after: fmtNum(newLng),
          changed: oldLngD != null && newLngD != null && (oldLngD - newLngD).abs() > 0.000001,
        ),
        (
          label: 'Radio geocerca',
          before: oldRadD != null ? '${oldRadD.round()} m' : '—',
          after: newRadD != null ? '${newRadD.round()} m' : '—',
          changed: oldRadD != null && newRadD != null && oldRadD.round() != newRadD.round(),
        ),
        (
          label: 'Hora entrada',
          before: fmtVal(oldIn),
          after: fmtVal(newIn),
          changed: fmtVal(oldIn) != fmtVal(newIn),
        ),
        (
          label: 'Hora salida',
          before: fmtVal(oldOut),
          after: fmtVal(newOut),
          changed: fmtVal(oldOut) != fmtVal(newOut),
        ),
      ];
    }

    if (item.tipo == SolicitudCambioModel.tipoEmpleadoCrear) {
      final oName = obraMap['${next['obraId'] ?? item.obraId}']?.nombre ?? fmtVal(next['obraId']);
      final hasFace = next['perfilFacialRegistrado'] == true || next['faceDescriptor'] != null;
      return [
        (label: 'Nombre', before: 'Nuevo', after: fmtVal(next['nombre']), changed: true),
        (label: 'Puesto', before: '—', after: fmtVal(next['puesto']), changed: true),
        (label: 'Cuadrilla', before: '—', after: fmtVal(next['cuadrilla']), changed: true),
        (label: 'Obra', before: '—', after: oName, changed: true),
        if (next['jornada'] != null)
          (label: 'Jornada', before: '—', after: fmtVal(next['jornada']), changed: true),
        (
          label: 'Biometría',
          before: 'Sin registro',
          after: hasFace ? 'Capturada' : 'Pendiente',
          changed: hasFace,
        ),
      ];
    }

    if (item.tipo == SolicitudCambioModel.tipoEmpleadoEditar) {
      const fields = [
        ('nombre', 'Nombre'),
        ('puesto', 'Puesto'),
        ('cuadrilla', 'Cuadrilla'),
        ('jornada', 'Jornada'),
      ];
      return [
        for (final (k, lbl) in fields)
          if (prev.containsKey(k) || next.containsKey(k))
            (
              label: lbl,
              before: fmtVal(prev[k]),
              after: fmtVal(next[k] ?? prev[k]),
              changed: fmtVal(prev[k]) != fmtVal(next[k] ?? prev[k]),
            ),
      ];
    }

    return [
      (
        label: 'Colaborador',
        before: fmtVal(prev['nombre']),
        after: fmtVal(prev['nombre'] ?? item.resumen),
        changed: false,
      ),
      (
        label: 'Perfil facial',
        before: prev['perfilFacialRegistrado'] == true ? 'Registrado anterior' : 'Sin rostro',
        after: 'Actualizado',
        changed: true,
      ),
    ];
  }

  Future<void> _openCambioModal(
    SolicitudCambioModel item,
    Map<String, ObraModel> obraMap,
  ) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final notaCtrl = TextEditingController(text: item.notaAdmin ?? '');
    final diffs = _buildCambioDiffs(item, obraMap);
    final fmt = DateFormat('dd MMM · HH:mm');
    final obraNombre = obraMap[item.obraId]?.nombre ?? item.obraId;
    final title = item.tipo == SolicitudCambioModel.tipoObraConfig
        ? obraNombre
        : '${item.datosPropuestos['nombre'] ?? item.resumen}';
    final liveObra = obraMap[item.targetId.isNotEmpty ? item.targetId : item.obraId];
    double? parseCoord(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('$v');

    final oldLatD = parseCoord(item.datosAnteriores['latitud']) ?? liveObra?.latitud;
    final oldLngD = parseCoord(item.datosAnteriores['longitud']) ?? liveObra?.longitud;
    final oldRadD = parseCoord(item.datosAnteriores['radioMetros']) ?? liveObra?.radioMetros;

    final latD = parseCoord(item.datosPropuestos['latitud']) ?? oldLatD;
    final lngD = parseCoord(item.datosPropuestos['longitud']) ?? oldLngD;
    final newRadD = parseCoord(item.datosPropuestos['radioMetros']) ?? oldRadD;
    final bool hasGeofencePreview =
        item.tipo == SolicitudCambioModel.tipoObraConfig &&
            oldLatD != null &&
            oldLngD != null &&
            oldRadD != null &&
            latD != null &&
            lngD != null &&
            newRadD != null;
    final fotoB64 = item.datosPropuestos['fotoBase64']?.toString();
    bool saving = false;

    await _showBlurredApprovalModal(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> submit(bool aprobar) async {
            if (saving) return;
            setModalState(() => saving = true);
            try {
              await provider.resolverSolicitudCambio(
                solicitud: item,
                aprobar: aprobar,
                notaAdmin: notaCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
                  content: Text(
                    aprobar
                        ? 'Cambio aprobado y aplicado.'
                        : 'Solicitud rechazada. Se mantuvo el estado vigente.',
                  ),
                ),
              );
            } catch (e) {
              if (ctx.mounted) setModalState(() => saving = false);
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppTheme.bsDanger,
                  content: Text('No se pudo procesar: $e'),
                ),
              );
            }
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.bsAccent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.fact_check_rounded,
                      color: AppTheme.bsAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            BsBadge(
                              text: item.tipoLabel,
                              variant: BsVariant.info,
                            ),
                            if (!item.isPendiente)
                              BsBadge(
                                text: item.isAprobada ? 'Aprobada' : 'Rechazada',
                                variant: item.isAprobada
                                    ? BsVariant.success
                                    : BsVariant.danger,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.solicitadoPor} · ${fmt.format(item.fechaSolicitud)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (hasGeofencePreview) ...[
                GeofenceDiffPreview(
                  oldLat: oldLatD,
                  oldLng: oldLngD,
                  oldRadius: oldRadD,
                  newLat: latD,
                  newLng: lngD,
                  newRadius: newRadD,
                ),
                const SizedBox(height: 12),
              ],

              // Explicit Before -> After Diff Table
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      color: AppTheme.cardBg,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              'CAMPO',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'ACTUAL',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'PROPUESTO',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final d in diffs)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: d.changed
                              ? AppTheme.bsAccent.withValues(alpha: 0.08)
                              : Colors.transparent,
                          border: Border(
                            top: BorderSide(color: AppTheme.borderSubtle),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                d.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                d.before,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: d.changed
                                  ? AppTheme.bsAccent
                                  : AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              flex: 3,
                              child: Text(
                                d.after,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: d.changed
                                      ? AppTheme.bsAccent
                                      : AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              if (item.tipo == SolicitudCambioModel.tipoObraConfig &&
                  latD != null &&
                  lngD != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final uri = Uri.parse(
                        'https://www.google.com/maps/search/?api=1&query=${latD.toStringAsFixed(6)},${lngD.toStringAsFixed(6)}',
                      );
                      launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.location_on_outlined, size: 16),
                    label: const Text('Ver punto propuesto en Maps'),
                  ),
                ),
              ],

              if (fotoB64 != null && fotoB64.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(
                      fotoB64.contains(',') ? fotoB64.split(',').last : fotoB64,
                    ),
                    height: 170,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],

              if (item.isPendiente) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: notaCtrl,
                  maxLines: 2,
                  enabled: !saving,
                  decoration: const InputDecoration(hintText: 'Comentarios'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.bsDanger,
                          side: BorderSide(
                            color: AppTheme.bsDanger.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(false),
                        child: const Text(
                          'Rechazar',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.bsSuccess,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(true),
                        child: const Text(
                          'Aprobar y aplicar',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (item.resueltoPor != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Resuelto por ${item.resueltoPor}${item.notaAdmin != null && item.notaAdmin!.isNotEmpty ? ' · ${item.notaAdmin}' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
    notaCtrl.dispose();
  }

  Future<void> _openGastoModal(
    GastoTicketModel g,
    Map<String, ObraModel> obraMap,
  ) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final notaCtrl = TextEditingController(text: g.notaAdmin ?? '');
    final obraNombre = obraMap[g.obraId]?.nombre ?? g.obraId;
    final bool isPend = g.estado == 'Pendiente';
    bool saving = false;

    await _showBlurredApprovalModal(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> submit(bool aprobar) async {
            if (saving) return;
            setModalState(() => saving = true);
            try {
              final clean = notaCtrl.text.trim();
              await provider.resolverGastoTicket(
                ticketId: g.id,
                estado: aprobar ? 'Aprobado' : 'Rechazado',
                notaAdmin: clean.isNotEmpty
                    ? clean
                    : (aprobar ? 'Aprobado por Admin' : 'Rechazado por Admin'),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor:
                      aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
                  content: Text(
                    '${g.concepto}: ${aprobar ? 'Aprobado' : 'Rechazado'}.',
                  ),
                ),
              );
            } catch (e) {
              if (ctx.mounted) setModalState(() => saving = false);
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppTheme.bsDanger,
                  content: Text('Error al actualizar gasto: $e'),
                ),
              );
            }
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.bsSuccess.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.payments_outlined,
                      color: AppTheme.bsSuccess,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              g.concepto,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            BsBadge(
                              text: g.tipoGasto == 'PETICION_DINERO'
                                  ? 'Requisición'
                                  : 'Comprobación',
                              variant: g.tipoGasto == 'PETICION_DINERO'
                                  ? BsVariant.warning
                                  : BsVariant.info,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$obraNombre · ${g.empleadoNombre}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ModalStatBox(
                      label: 'Monto',
                      value: '\$${g.monto.toStringAsFixed(0)}',
                      accent: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModalStatBox(
                      label: 'Categoría',
                      value: g.categoria,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModalStatBox(
                      label: 'Factura',
                      value: g.requiereFactura
                          ? (g.rfcFactura?.isNotEmpty == true ? g.rfcFactura! : 'Sí')
                          : 'No',
                    ),
                  ),
                ],
              ),
              if (g.fotoTicketBase64 != null &&
                  g.fotoTicketBase64!.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(
                      g.fotoTicketBase64!.contains(',')
                          ? g.fotoTicketBase64!.split(',').last
                          : g.fotoTicketBase64!,
                    ),
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
              if (isPend) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: notaCtrl,
                  maxLines: 2,
                  enabled: !saving,
                  decoration: const InputDecoration(hintText: 'Comentarios'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.bsDanger,
                          side: BorderSide(
                            color: AppTheme.bsDanger.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(false),
                        child: const Text(
                          'Rechazar',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.bsSuccess,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(true),
                        child: const Text(
                          'Aprobar',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
    notaCtrl.dispose();
  }

  Future<void> _openRetardoModal(
    AsistenciaModel a,
    int minLate,
    Map<String, ObraModel> obraMap,
  ) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final obra = obraMap[a.obraId] ?? provider.activeObra;
    final evKey = a.requiereAuditoria ? 'audit_${a.id}' : 'retardo_${a.id}';
    final nota = provider.notaForEventualidad(evKey);
    final resolved = a.estadoAuditoria == 'APROBADO' ||
        a.estadoAuditoria == 'RECHAZADO' ||
        (nota?.descartada ?? false);
    final notaCtrl = TextEditingController(
      text: a.motivoAuditoria ?? nota?.comentarioAdmin ?? '',
    );
    final fmt = DateFormat('dd MMM · HH:mm');
    bool saving = false;

    await _showBlurredApprovalModal(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> submit(bool aprobar) async {
            if (saving) return;
            setModalState(() => saving = true);
            try {
              final clean = notaCtrl.text.trim();
              final motivo = clean.isNotEmpty
                  ? clean
                  : (aprobar
                      ? (a.requiereAuditoria
                          ? 'Contingencia validada por Admin'
                          : 'Retardo (+$minLate min) justificado por Admin')
                      : (a.requiereAuditoria
                          ? 'Contingencia rechazada por Admin'
                          : 'Retardo (+$minLate min) sin justificar'));

              await provider.resolverAuditoriaExcepcion(
                asistencia: a,
                aprobar: aprobar,
                motivoAuditoria: motivo,
              );
              await provider.descartarEventualidad(evKey);

              if (ctx.mounted) Navigator.of(ctx).pop();
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor:
                      aprobar ? AppTheme.bsSuccess : AppTheme.bsWarning,
                  content: Text(
                    '${a.empleadoNombre}: ${aprobar ? 'validado / justificado' : 'rechazado'}.',
                  ),
                ),
              );
            } catch (e) {
              if (ctx.mounted) setModalState(() => saving = false);
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppTheme.bsDanger,
                  content: Text('Error al resolver: $e'),
                ),
              );
            }
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (a.requiereAuditoria
                              ? AppTheme.bsDanger
                              : AppTheme.bsWarning)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: a.requiereAuditoria
                          ? AppTheme.bsDanger
                          : AppTheme.bsWarning,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              a.empleadoNombre,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            BsBadge(
                              text: a.requiereAuditoria
                                  ? 'Contingencia 60s'
                                  : 'Retardo +$minLate min',
                              variant: a.requiereAuditoria
                                  ? BsVariant.danger
                                  : BsVariant.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${obra.nombre} · ${fmt.format(a.timestamp)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ModalStatBox(
                      label: 'Entrada oficial',
                      value: obra.horaEntrada,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModalStatBox(
                      label: 'Registro real',
                      value: DateFormat('HH:mm').format(a.timestamp),
                      accent: true,
                    ),
                  ),
                ],
              ),
              if ((a.motivoExcepcion ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Text(
                    a.motivoExcepcion!,
                    style: TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
                  ),
                ),
              ],
              if ((nota?.comentarioSupervisor ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Text(
                    'Supervisor: ${nota!.comentarioSupervisor}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.bsAccent,
                    ),
                  ),
                ),
              ],
              if (a.fotoEvidenciaBase64 != null &&
                  a.fotoEvidenciaBase64!.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(
                      a.fotoEvidenciaBase64!.contains(',')
                          ? a.fotoEvidenciaBase64!.split(',').last
                          : a.fotoEvidenciaBase64!,
                    ),
                    height: 170,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
              if (!resolved) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: notaCtrl,
                  maxLines: 2,
                  enabled: !saving,
                  decoration: const InputDecoration(hintText: 'Comentarios'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.bsDanger,
                          side: BorderSide(
                            color: AppTheme.bsDanger.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(false),
                        child: Text(
                          a.requiereAuditoria ? 'Rechazar' : 'Sin justificar',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.bsSuccess,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: saving ? null : () => submit(true),
                        child: Text(
                          a.requiereAuditoria ? 'Validar' : 'Justificar',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
    notaCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obraMap = {for (final o in provider.obras) o.id: o};
    final bool onlyPending = _tab == 0;

    // 1. Cambios Obra / RH
    final cambioItems = provider.solicitudesCambio
        .where((s) => onlyPending ? s.isPendiente : !s.isPendiente)
        .toList();

    // 2. Horas Extra
    final otItems = provider.solicitudesTiempoExtra.where((s) {
      final isPend = s.pendienteSupervisor || s.pendienteAdmin;
      return onlyPending ? isPend : !isPend;
    }).toList()
      ..sort((a, b) => b.horasExtra.compareTo(a.horasExtra));

    // 3. Presupuesto / Gastos
    final gastoItems = provider.gastosTickets.where((g) {
      final isPend = g.estado == 'Pendiente';
      return onlyPending ? isPend : !isPend;
    }).toList();

    // 4. Retardos (Late) y Contingencias 60s
    final retardoItems = <({AsistenciaModel a, int minLate})>[];
    for (final a in provider.asistencias) {
      final obra = obraMap[a.obraId] ?? provider.activeObra;
      int minLate = 0;
      if (a.esEntrada && !a.esTiempoExtra) {
        final sched = _parseMin(obra.horaEntrada, 8 * 60);
        final actual = a.timestamp.hour * 60 + a.timestamp.minute;
        if (actual > sched + obra.toleranciaDespuesMinutos) {
          minLate = actual - sched;
        }
      }
      final isLate = minLate > 0;
      if (!a.requiereAuditoria && !isLate) continue;

      final evKey = a.requiereAuditoria ? 'audit_${a.id}' : 'retardo_${a.id}';
      final nota = provider.notaForEventualidad(evKey);
      final resolved = a.estadoAuditoria == 'APROBADO' ||
          a.estadoAuditoria == 'RECHAZADO' ||
          (nota?.descartada ?? false);
      if (onlyPending ? !resolved : resolved) {
        retardoItems.add((a: a, minLate: minLate));
      }
    }

    // Pending badge totals
    final pendCambios = provider.solicitudesPendientesCount;
    final pendOt = provider.solicitudesTiempoExtra
        .where((s) => s.pendienteSupervisor || s.pendienteAdmin)
        .length;
    final pendGastos = provider.gastosPendientesCount;
    final pendRetardos = provider.pendingRetardosYContingenciasCount;
    final totalPending = pendCambios + pendOt + pendGastos + pendRetardos;

    final showCambios = _category == 'ALL' || _category == 'CAMBIOS';
    final showOt = _category == 'ALL' || _category == 'HORAS_EXTRA';
    final showGastos = _category == 'ALL' || _category == 'PRESUPUESTO';
    final showRetardos = _category == 'ALL' || _category == 'RETARDOS';

    final visibleCount = (showCambios ? cambioItems.length : 0) +
        (showOt ? otItems.length : 0) +
        (showGastos ? gastoItems.length : 0) +
        (showRetardos ? retardoItems.length : 0);

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Centro de Aprobaciones',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SmoothSegmentedControl(
              selectedIndex: _tab,
              onChanged: (idx) => setState(() => _tab = idx),
              items: [
                SmoothSegmentItem(
                  label: 'Pendientes',
                  badgeCount: totalPending,
                ),
                const SmoothSegmentItem(label: 'Historial'),
              ],
            ),
          ),
          // Category filter pills
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _CatChip(
                  label: 'Todas',
                  count: cambioItems.length +
                      otItems.length +
                      gastoItems.length +
                      retardoItems.length,
                  selected: _category == 'ALL',
                  onTap: () => setState(() => _category = 'ALL'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Obra / RH',
                  count: cambioItems.length,
                  selected: _category == 'CAMBIOS',
                  onTap: () => setState(() => _category = 'CAMBIOS'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Horas Extra',
                  count: otItems.length,
                  selected: _category == 'HORAS_EXTRA',
                  onTap: () => setState(() => _category = 'HORAS_EXTRA'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Presupuesto',
                  count: gastoItems.length,
                  selected: _category == 'PRESUPUESTO',
                  onTap: () => setState(() => _category = 'PRESUPUESTO'),
                ),
                const SizedBox(width: 6),
                _CatChip(
                  label: 'Retardos',
                  count: retardoItems.length,
                  selected: _category == 'RETARDOS',
                  onTap: () => setState(() => _category = 'RETARDOS'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: visibleCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: BsAlert(
                        variant: BsVariant.success,
                        icon: Icons.check_circle_outline_rounded,
                        message: onlyPending
                            ? 'Todo al día. No hay aprobaciones pendientes en esta categoría.'
                            : 'Sin registros resueltos en esta categoría.',
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    children: [
                      // 1. CAMBIOS OBRA / RH (FIRST — Minimal rows -> Blur Diff Modal)
                      if (showCambios && cambioItems.isNotEmpty) ...[
                        _SectionHeader(
                          title: 'Cambios Obra / RH',
                          count: cambioItems.length,
                          icon: Icons.fact_check_outlined,
                          color: AppTheme.bsAccent,
                        ),
                        const SizedBox(height: 8),
                        for (final item in cambioItems)
                          _SlimApprovalTile(
                            dotColor: item.isAprobada
                                ? AppTheme.bsSuccess
                                : item.isRechazada
                                    ? AppTheme.bsDanger
                                    : AppTheme.bsAccent,
                            title: item.tipo == SolicitudCambioModel.tipoObraConfig
                                ? (obraMap[item.obraId]?.nombre ?? item.obraId)
                                : '${item.datosPropuestos['nombre'] ?? item.resumen}',
                            subtitle: obraMap[item.obraId]?.nombre ?? item.obraId,
                            badgeText: item.tipoLabel,
                            badgeVariant: BsVariant.info,
                            onTap: () => _openCambioModal(item, obraMap),
                          ),
                        const SizedBox(height: 14),
                      ],

                      // 2. HORAS EXTRA (Minimal rows -> Blur Modal)
                      if (showOt && otItems.isNotEmpty) ...[
                        _SectionHeader(
                          title: 'Horas Extra',
                          count: otItems.length,
                          icon: Icons.more_time_rounded,
                          color: AppTheme.bsWarning,
                        ),
                        const SizedBox(height: 8),
                        for (final ot in otItems.take(30))
                          _SlimApprovalTile(
                            dotColor: ot.esAprobado
                                ? AppTheme.bsSuccess
                                : ot.esRechazado
                                    ? AppTheme.bsDanger
                                    : ot.pendienteAdmin
                                        ? AppTheme.bsAccent
                                        : AppTheme.bsWarning,
                            title: ot.empleadoNombre,
                            subtitle: obraMap[ot.obraId]?.nombre ?? ot.obraId,
                            badgeText: '+${ot.horasExtra.toStringAsFixed(2)} h',
                            badgeVariant: BsVariant.info,
                            onTap: () => showOvertimeDetailModal(
                              context: context,
                              provider: provider,
                              solicitud: ot,
                              obraNombre:
                                  obraMap[ot.obraId]?.nombre ?? ot.obraId,
                            ),
                          ),
                        const SizedBox(height: 14),
                      ],

                      // 3. PRESUPUESTO Y GASTOS (Minimal rows -> Blur Modal)
                      if (showGastos && gastoItems.isNotEmpty) ...[
                        _SectionHeader(
                          title: 'Presupuesto y Gastos',
                          count: gastoItems.length,
                          icon: Icons.payments_outlined,
                          color: AppTheme.bsSuccess,
                        ),
                        const SizedBox(height: 8),
                        for (final g in gastoItems.take(30))
                          _SlimApprovalTile(
                            dotColor: g.estado == 'Aprobado' ||
                                    g.estado == 'Reembolsado'
                                ? AppTheme.bsSuccess
                                : g.estado == 'Rechazado'
                                    ? AppTheme.bsDanger
                                    : AppTheme.bsWarning,
                            title: g.concepto,
                            subtitle:
                                '${obraMap[g.obraId]?.nombre ?? g.obraId} · ${g.empleadoNombre}',
                            badgeText: '\$${g.monto.toStringAsFixed(0)}',
                            badgeVariant: BsVariant.success,
                            onTap: () => _openGastoModal(g, obraMap),
                          ),
                        const SizedBox(height: 14),
                      ],

                      // 4. RETARDOS Y CONTINGENCIAS 60s (Minimal rows -> Blur Modal)
                      if (showRetardos && retardoItems.isNotEmpty) ...[
                        _SectionHeader(
                          title: 'Retardos y Auditorías',
                          count: retardoItems.length,
                          icon: Icons.warning_amber_rounded,
                          color: AppTheme.bsDanger,
                        ),
                        const SizedBox(height: 8),
                        for (final entry in retardoItems.take(40))
                          _SlimApprovalTile(
                            dotColor: entry.a.estadoAuditoria == 'APROBADO'
                                ? AppTheme.bsSuccess
                                : entry.a.estadoAuditoria == 'RECHAZADO'
                                    ? AppTheme.bsDanger
                                    : entry.a.requiereAuditoria
                                        ? AppTheme.bsDanger
                                        : AppTheme.bsWarning,
                            title: entry.a.empleadoNombre,
                            subtitle: obraMap[entry.a.obraId]?.nombre ??
                                entry.a.obraId,
                            badgeText: entry.a.requiereAuditoria
                                ? '60s'
                                : '+${entry.minLate} min',
                            badgeVariant: entry.a.requiereAuditoria
                                ? BsVariant.danger
                                : BsVariant.warning,
                            onTap: () => _openRetardoModal(
                              entry.a,
                              entry.minLate,
                              obraMap,
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SlimApprovalTile extends StatelessWidget {
  final Color dotColor;
  final String title;
  final String subtitle;
  final String badgeText;
  final BsVariant badgeVariant;
  final VoidCallback onTap;

  const _SlimApprovalTile({
    required this.dotColor,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeVariant,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: AppTheme.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: AppTheme.borderSubtle),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                BsBadge(text: badgeText, variant: badgeVariant),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModalStatBox extends StatelessWidget {
  final String label;
  final String value;
  final bool accent;

  const _ModalStatBox({
    required this.label,
    required this.value,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: accent
            ? AppTheme.bsAccent.withValues(alpha: 0.1)
            : AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: accent
              ? AppTheme.bsAccent.withValues(alpha: 0.4)
              : AppTheme.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: accent ? AppTheme.bsAccent : AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CatChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _CatChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.bsAccent : AppTheme.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.bsAccent : AppTheme.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color color;

  const _SectionHeader({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        BsBadge(text: '$count', variant: BsVariant.dark),
      ],
    );
  }
}
