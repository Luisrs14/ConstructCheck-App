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
                    horizontal: 18,
                    vertical: 24,
                  ),
                  child: Material(
                    color: AppTheme.cardBg,
                    elevation: 22,
                    borderRadius: BorderRadius.circular(22),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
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
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: AppTheme.bsAccentSoft,
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: Icon(
                                        aviso.esCambioEmpleado
                                            ? Icons.badge_outlined
                                            : Icons.edit_location_alt_outlined,
                                        color: AppTheme.bsAccent,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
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
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            aviso.titulo,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  subtitle,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                    height: 1.38,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: AppTheme.wellBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.borderSubtle,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Detalle de los cambios',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.3,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      for (final line in aviso.detalles) ...[
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 6),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 5,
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
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  line,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppTheme.textPrimary,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: saving
                                      ? null
                                      : () => setModalState(
                                            () => accepted = !accepted,
                                          ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accepted
                                          ? AppTheme.bsSuccess
                                              .withValues(alpha: 0.1)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: accepted
                                            ? AppTheme.bsSuccess
                                            : AppTheme.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Checkbox(
                                          value: accepted,
                                          activeColor: AppTheme.bsSuccess,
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
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.bsDark,
                                    foregroundColor: AppTheme.inkOnDark,
                                    minimumSize: const Size(0, 46),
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
                                      fontWeight: FontWeight.w700,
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
