import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/aviso_cambio_model.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';

/// Displays a centered blurred-backdrop modal notifying a Supervisor or Worker
/// about an Administrative change (geofence, schedule, or employee record) and
/// requiring an explicit checkbox confirmation before continuing.
Future<bool> showAvisoCambioModal(
  BuildContext context, {
  required AvisoCambioModel aviso,
  required bool paraTrabajador,
  required Future<void> Function() onConfirm,
}) async {
  final fmt = DateFormat('dd MMM yyyy · HH:mm');
  bool accepted = false;
  bool saving = false;

  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Confirmar lectura de cambios',
    barrierColor: Colors.black.withValues(alpha: 0.56),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, _, _) => const SizedBox.shrink(),
    transitionBuilder: (ctx, anim, _, _) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return PopScope(
        canPop: false,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 10 * curved.value,
            sigmaY: 10 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s16,
                    vertical: AppSpace.s24,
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
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: StatefulBuilder(
                        builder: (modalCtx, setModalState) {
                          final subtitle = paraTrabajador
                              ? 'El Administrador actualizó información importante de tu perfil en ${aviso.obraNombre}.'
                              : aviso.esCambioEmpleado &&
                                      (aviso.empleadoNombre?.isNotEmpty ??
                                          false)
                                  ? 'Cambios realizados al trabajador ${aviso.empleadoNombre} en ${aviso.obraNombre}.'
                                  : 'Cambios realizados por Administración en ${aviso.obraNombre}.';

                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpace.s24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppTheme.bsAccentSoft,
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.bsRadius,
                                        ),
                                      ),
                                      child: Icon(
                                        aviso.esCambioEmpleado
                                            ? Icons.badge_outlined
                                            : Icons.edit_location_alt_outlined,
                                        color: AppTheme.bsAccent,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.s16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: AppSpace.s8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              BsBadge(
                                                text: paraTrabajador
                                                    ? 'Aviso personal'
                                                    : aviso.esCambioEmpleado
                                                        ? 'Cambio a personal'
                                                        : 'Cambio en obra',
                                                variant: BsVariant.info,
                                              ),
                                              Text(
                                                fmt.format(aviso.fecha),
                                                style: AppType.caption,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: AppSpace.s8),
                                          Text(
                                            aviso.titulo,
                                            style: AppType.headline,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpace.s16),
                                Text(
                                  subtitle,
                                  style: AppType.body.copyWith(
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppSpace.s16),
                                Container(
                                  padding: const EdgeInsets.all(AppSpace.s16),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceBg,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.bsRadiusLg,
                                    ),
                                    border: Border.all(
                                      color: AppTheme.borderSubtle,
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Detalle de los cambios',
                                        style: AppType.captionStrong.copyWith(
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpace.s8),
                                      for (final line in aviso.detalles) ...[
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: AppSpace.s8,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 7,
                                                ),
                                                child: Container(
                                                  width: 6,
                                                  height: 6,
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.bsAccent,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(
                                                width: AppSpace.s8,
                                              ),
                                              Expanded(
                                                child: Text(
                                                  line,
                                                  style: AppType.bodyStrong,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpace.s16),
                                InkWell(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.bsRadius,
                                  ),
                                  onTap: saving
                                      ? null
                                      : () => setModalState(
                                            () => accepted = !accepted,
                                          ),
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpace.s8,
                                      vertical: AppSpace.s8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accepted
                                          ? AppTheme.bsAccentSoft
                                          : AppTheme.cardBg,
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.bsRadius,
                                      ),
                                      border: Border.all(
                                        color: accepted
                                            ? AppTheme.bsAccent
                                            : AppTheme.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Checkbox(
                                          value: accepted,
                                          activeColor: AppTheme.bsAccent,
                                          onChanged: saving
                                              ? null
                                              : (v) => setModalState(
                                                    () => accepted = v ?? false,
                                                  ),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Confirmo que he leído y entendido los cambios realizados.',
                                            style: AppType.bodyStrong.copyWith(
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpace.s16),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.bsAccent,
                                    foregroundColor: AppTheme.inkOnDark,
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed: (!accepted || saving)
                                      ? null
                                      : () async {
                                          setModalState(() => saving = true);
                                          try {
                                            await onConfirm();
                                            HapticFeedback.mediumImpact();
                                            if (modalCtx.mounted) {
                                              Navigator.of(modalCtx).pop(true);
                                            }
                                          } catch (_) {
                                            setModalState(() => saving = false);
                                          }
                                        },
                                  icon: saving
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.inkOnDark,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    saving
                                        ? 'Confirmando…'
                                        : 'Aceptar y continuar',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  return result == true;
}
