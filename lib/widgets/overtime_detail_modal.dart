import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../models/solicitud_tiempo_extra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'smooth_segmented_control.dart';

/// Ventana emergente centrada con fondo difuminado (blur) y transición smooth
/// para auditar y resolver un registro de Tiempo Extra en la App móvil.
Future<void> showOvertimeDetailModal({
  required BuildContext context,
  required AppProvider provider,
  required SolicitudTiempoExtraModel solicitud,
  required String obraNombre,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ctrl = TextEditingController(text: solicitud.comentarioAdmin ?? '');
  int recipientIdx =
      solicitud.destinatarioComentarioAdmin == 'TRABAJADOR' ? 1 : 0;
  bool saving = false;

  await showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Cerrar detalle de tiempo extra',
    barrierColor: Colors.black.withValues(alpha: 0.52),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => StatefulBuilder(
      builder: (ctx, setModalState) {
        Future<void> submit(String nuevoEstado) async {
          if (saving) return;
          setModalState(() => saving = true);
          final txt = ctrl.text.trim();
          final destinatario = recipientIdx == 1 ? 'TRABAJADOR' : 'SUPERVISOR';
          try {
            await provider.resolverTiempoExtraAdmin(
              solicitudId: solicitud.id,
              nuevoEstado: nuevoEstado,
              comentarioAdmin: txt.isEmpty ? null : txt,
              destinatarioComentarioAdmin: txt.isEmpty ? null : destinatario,
            );
            if (ctx.mounted) Navigator.of(ctx).pop();
            final accion = nuevoEstado == 'APROBADO'
                ? 'aprobado'
                : nuevoEstado == 'RECHAZADO'
                    ? 'rechazado'
                    : 'enviado a respuesta del Supervisor';
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  'Tiempo extra de ${solicitud.empleadoNombre} (+${solicitud.horasExtra.toStringAsFixed(2)} h) $accion.',
                ),
              ),
            );
          } catch (e) {
            if (ctx.mounted) setModalState(() => saving = false);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppTheme.bsDanger,
                content: Text('No se pudo actualizar: $e'),
              ),
            );
          }
        }

        final estadoLabel = solicitud.esAprobado
            ? 'Aprobado'
            : solicitud.esRechazado
                ? 'Rechazado'
                : solicitud.pendienteAdmin
                    ? 'Listo para Admin'
                    : 'En espera de Supervisor';
        final estadoVariant = solicitud.esAprobado
            ? BsVariant.success
            : solicitud.esRechazado
                ? BsVariant.danger
                : solicitud.pendienteAdmin
                    ? BsVariant.info
                    : BsVariant.warning;

        return Stack(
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
                  color: AppTheme.cardBg,
                  elevation: 18,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: AppTheme.borderSubtle),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppTheme.bsWarning.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  Icons.more_time_rounded,
                                  color: AppTheme.bsWarning,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      solicitud.empleadoNombre,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '$obraNombre · ${solicitud.fechaClave}',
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
                                onPressed:
                                    saving ? null : () => Navigator.of(ctx).pop(),
                                icon: const Icon(Icons.close_rounded, size: 19),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              BsBadge(text: estadoLabel, variant: estadoVariant),
                              BsBadge(
                                text: solicitud.origen == 'EXPLICITO'
                                    ? 'Check-In/Out Extra'
                                    : 'Salida tardía detectada',
                                variant: solicitud.origen == 'EXPLICITO'
                                    ? BsVariant.success
                                    : BsVariant.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Official vs Actual vs Overtime 3-column strip
                          Row(
                            children: [
                              Expanded(
                                child: _TimeStatCell(
                                  label: 'Salida oficial',
                                  value: solicitud.horaSalidaEsperada ?? '—',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _TimeStatCell(
                                  label: 'Registro real',
                                  value: solicitud.horaSalidaReal ?? '—',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _TimeStatCell(
                                  label: 'Tiempo extra',
                                  value:
                                      '+${solicitud.horasExtra.toStringAsFixed(2)} h',
                                  highlighted: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Supervisor Comment box
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderSubtle),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.comment_outlined,
                                      size: 14,
                                      color: AppTheme.textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Comentarios del Supervisor',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  (solicitud.comentarioSupervisor ?? '')
                                          .trim()
                                          .isNotEmpty
                                      ? solicitud.comentarioSupervisor!
                                      : 'El supervisor aún no ha enviado comentarios.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Recipient switch (Supervisor vs Trabajador)
                          Text(
                            'Dirigir comentario a:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SmoothSegmentedControl(
                            height: 38,
                            selectedIndex: recipientIdx,
                            onChanged: (idx) =>
                                setModalState(() => recipientIdx = idx),
                            items: const [
                              SmoothSegmentItem(
                                label: 'Supervisor',
                                icon: Icons.engineering_outlined,
                              ),
                              SmoothSegmentItem(
                                label: 'Trabajador',
                                icon: Icons.person_outline_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: ctrl,
                            maxLines: 2,
                            enabled: !saving,
                            decoration: InputDecoration(
                              hintText: recipientIdx == 0
                                  ? 'Nota o pregunta para el Supervisor...'
                                  : 'Comentario directo para el Trabajador...',
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 3 Action buttons: Rechazar / Esperar Supervisor / Aprobar
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.bsDanger,
                                    side: BorderSide(
                                      color: AppTheme.bsDanger
                                          .withValues(alpha: 0.5),
                                    ),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                  onPressed:
                                      saving ? null : () => submit('RECHAZADO'),
                                  child: const Text(
                                    'Rechazar',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                  onPressed: saving
                                      ? null
                                      : () => submit('PENDIENTE_SUPERVISOR'),
                                  child: const Text(
                                    'Esperar Sup.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.bsSuccess,
                                    foregroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                  onPressed:
                                      saving ? null : () => submit('APROBADO'),
                                  child: const Text(
                                    'Aprobar',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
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
  ctrl.dispose();
}

class _TimeStatCell extends StatelessWidget {
  final String label;
  final String value;
  final bool highlighted;

  const _TimeStatCell({
    required this.label,
    required this.value,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: highlighted
            ? AppTheme.bsAccent.withValues(alpha: 0.12)
            : AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: highlighted
              ? AppTheme.bsAccent.withValues(alpha: 0.4)
              : AppTheme.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: highlighted ? AppTheme.bsAccent : AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
