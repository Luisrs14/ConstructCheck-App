import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/avance_obra_model.dart';
import '../models/mensaje_obra_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'quick_photo_sheet.dart';

/// Collapsed-by-default milestone/task card shared by Admin and Supervisor.
/// Collapsed state shows ONLY: task title, automatic progress %, and expand button.
/// Expanding reveals validation lines (subtasks) with live countdowns, photo evidence,
/// and role-specific actions (Supervisor submits evidence; Admin validates/rejects).
class ObraMetaCollapsibleCard extends StatefulWidget {
  final AvanceObraModel meta;
  final bool isAdmin;
  final VoidCallback? onDeleteMeta;
  final void Function({
    required String base64,
    required String title,
    required String author,
    required String dateLabel,
  }) onOpenPhoto;

  const ObraMetaCollapsibleCard({
    super.key,
    required this.meta,
    required this.isAdmin,
    this.onDeleteMeta,
    required this.onOpenPhoto,
  });

  @override
  State<ObraMetaCollapsibleCard> createState() =>
      _ObraMetaCollapsibleCardState();
}

class _ObraMetaCollapsibleCardState extends State<ObraMetaCollapsibleCard> {
  bool _expanded = false;
  bool _busy = false;

  Future<void> _openSubmitEvidenceSheet(
    SubtareaAvanceModel sub, {
    required bool solicitarTerminacion,
  }) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final notaCtrl = TextEditingController();
    String? fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        solicitarTerminacion
                            ? 'Solicitar cierre con evidencia'
                            : 'Registrar avance del día',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                Text(
                  '${widget.meta.titulo} · ${sub.titulo}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                if (fotoBase64 != null && fotoBase64!.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      base64Decode(fotoBase64!),
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final captured = await showModalBottomSheet<String?>(
                            context: ctx,
                            isScrollControlled: true,
                            backgroundColor: AppTheme.cardBg,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (_) => QuickPhotoSheet(
                              title: solicitarTerminacion
                                  ? 'Evidencia de terminación'
                                  : 'Foto de avance diario',
                              preferBackCamera: true,
                            ),
                          );
                          if (captured != null && captured.isNotEmpty) {
                            setModalState(() => fotoBase64 = captured);
                          }
                        },
                  icon: Icon(
                    fotoBase64 == null
                        ? Icons.camera_alt_outlined
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    fotoBase64 == null
                        ? 'Tomar o subir foto de evidencia'
                        : 'Foto lista (cambiar)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notaCtrl,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: solicitarTerminacion
                        ? 'Resumen de terminación'
                        : 'Comentario de avance de hoy',
                    hintText: solicitarTerminacion
                        ? 'Ej. Estructura armada y revisada, lista para aprobación.'
                        : 'Ej. Se avanzó el 60% del armado del eje norte.',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: solicitarTerminacion
                        ? AppTheme.bsSuccess
                        : AppTheme.bsAccent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 46),
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          if ((fotoBase64 == null || fotoBase64!.isEmpty) &&
                              notaCtrl.text.trim().isEmpty) {
                            messenger.showSnackBar(
                              const SnackBar(
                                behavior: SnackBarBehavior.floating,
                                showCloseIcon: true,
                                duration: Duration(seconds: 3),
                                content: Text(
                                  'Adjunta una foto o escribe un comentario de avance.',
                                ),
                              ),
                            );
                            return;
                          }
                          setModalState(() => saving = true);
                          try {
                            await provider.enviarEvidenciaSubtarea(
                              avance: widget.meta,
                              subtareaId: sub.id,
                              fotoBase64: fotoBase64,
                              nota: notaCtrl.text.trim(),
                              solicitarTerminacion: solicitarTerminacion,
                            );
                            HapticFeedback.mediumImpact();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _showCompactToast(
                              solicitarTerminacion
                                  ? 'Evidencia de terminación enviada al Admin.'
                                  : 'Avance diario registrado en bitácora.',
                            );
                          } catch (e) {
                            if (ctx.mounted) {
                              setModalState(() => saving = false);
                            }
                            _showCompactToast('No se pudo guardar: $e', isError: true);
                          }
                        },
                  icon: Icon(
                    solicitarTerminacion
                        ? Icons.task_alt_rounded
                        : Icons.save_outlined,
                    size: 18,
                  ),
                  label: Text(
                    saving
                        ? 'Guardando…'
                        : solicitarTerminacion
                            ? 'Enviar para completar'
                            : 'Guardar avance',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    notaCtrl.dispose();
  }

  void _showCompactToast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          showCloseIcon: true,
          closeIconColor: Colors.white.withValues(alpha: 0.72),
          duration: const Duration(milliseconds: 3400),
          backgroundColor: isError ? AppTheme.bsDanger : AppTheme.bsDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          content: Text(
            message,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      );
  }

  Future<void> _openAdminCommentDialog(SubtareaAvanceModel sub) async {
    final provider = context.read<AppProvider>();
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Comentario en bitácora'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Indicaciones para el Supervisor',
            hintText: 'Ej. Recuerda revisar nivelación antes de colar.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && text.isNotEmpty) {
      await provider.agregarComentarioAdminSubtarea(
        avance: widget.meta,
        subtareaId: sub.id,
        nota: text,
      );
      _showCompactToast('Comentario guardado en la línea.');
    }
  }

  Future<void> _undoSubtarea(SubtareaAvanceModel sub) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AppProvider>().deshacerValidacionSubtarea(
            avance: widget.meta,
            subtareaId: sub.id,
          );
      HapticFeedback.lightImpact();
      _showCompactToast('Validación revertida. Avance recalculado.');
    } catch (e) {
      _showCompactToast('No se pudo deshacer: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolveSubtarea(SubtareaAvanceModel sub, bool aprobar) async {
    if (_busy) return;
    if (aprobar && !sub.tieneEvidencia) {
      _showCompactToast(
        'Esperando evidencia del Supervisor antes de completar esta línea.',
        isError: true,
      );
      return;
    }
    final provider = context.read<AppProvider>();
    String? notaAdmin;

    if (!aprobar) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.cardBg,
          title: const Text('Solicitar corrección'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Indicación al Supervisor (opcional)',
              hintText: 'Ej. Falta foto de nivelación de extremo norte.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.bsDanger),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Solicitar corrección'),
            ),
          ],
        ),
      );
      notaAdmin = ctrl.text.trim();
      ctrl.dispose();
      if (ok != true) return;
    }

    setState(() => _busy = true);
    try {
      await provider.resolverSubtareaAdmin(
        avance: widget.meta,
        subtareaId: sub.id,
        aprobar: aprobar,
        notaAdmin: notaAdmin,
      );
      HapticFeedback.lightImpact();
      _showCompactToast(
        aprobar
            ? 'Línea completada. Avance actualizado automáticamente.'
            : 'Se solicitó corrección al Supervisor.',
      );
    } catch (e) {
      _showCompactToast('No se pudo actualizar: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAddSubtareaDialog() async {
    final provider = context.read<AppProvider>();
    final titleCtrl = TextEditingController();
    DateTime deadline = DateTime.now().add(const Duration(days: 3));

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.cardBg,
          title: const Text('Añadir línea de validación'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (titleCtrl.text.trim().isNotEmpty) {
                    Navigator.of(ctx).pop(true);
                  }
                },
                decoration: const InputDecoration(
                  labelText: 'Descripción de la subtarea',
                  hintText: 'Ej. Armado de varilla y estribos',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: deadline,
                    firstDate: DateTime.now().subtract(const Duration(days: 7)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setDialogState(
                      () => deadline = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        18,
                        0,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.event_outlined, size: 17),
                label: Text(
                  'Fecha límite: ${DateFormat('dd MMM yyyy').format(deadline)}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              icon: const Icon(Icons.save_outlined, size: 16),
              label: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    titleCtrl.dispose();
    if (added == true && title.isNotEmpty) {
      await provider.agregarSubtareaAvance(
        avance: widget.meta,
        titulo: title,
        fechaLimite: deadline,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.meta;
    final pct = meta.porcentajeCalculado.round();
    final estado = meta.estadoCalculado;
    final inReviewCount = meta.subtareasEnRevisionCount;
    final fmtDay = DateFormat('dd MMM');
    final fmtFull = DateFormat('dd MMM · HH:mm');

    final badgeVariant = estado == AvanceObraModel.estadoCompletado
        ? BsVariant.success
        : estado == AvanceObraModel.estadoEnCurso
            ? BsVariant.info
            : BsVariant.secondary;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (widget.isAdmin && inReviewCount > 0)
              ? const Color(0xFFEA580C).withValues(alpha: 0.65)
              : AppTheme.borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // COLLAPSED HEADER ROW: Only Task Name + Progress % + Expand Button
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  if (widget.isAdmin && inReviewCount > 0) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEA580C),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      meta.titulo,
                      maxLines: _expanded ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BsBadge(
                    text: '$pct%',
                    variant: badgeVariant,
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            ),
          ),

          // EXPANDED BODY: Progress bar + Validation Lines + Role Actions
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Container(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppTheme.borderSubtle, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      BsBadge(
                        text: meta.fasePlaneacion,
                        variant: BsVariant.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          meta.subtareas.isEmpty
                              ? 'Sin líneas de validación'
                              : '${meta.subtareasValidadasCount}/${meta.subtareas.length} líneas validadas',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (meta.descripcion.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      meta.descripcion,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (pct / 100.0).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppTheme.wellBg,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        pct >= 100 ? AppTheme.bsSuccess : AppTheme.bsAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (meta.subtareas.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Text(
                        widget.isAdmin
                            ? 'Añade líneas de validación con fecha límite para calcular el avance automáticamente.'
                            : 'El Administrador aún no ha agregado líneas de validación para esta tarea.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < meta.subtareas.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _buildSubtareaRow(meta.subtareas[i], fmtDay, fmtFull),
                    ],

                  if (widget.isAdmin) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: _busy ? null : _openAddSubtareaDialog,
                          icon: const Icon(Icons.add_task_rounded, size: 16),
                          label: const Text('Añadir línea'),
                        ),
                        const Spacer(),
                        if (widget.onDeleteMeta != null)
                          IconButton(
                            tooltip: 'Eliminar meta',
                            visualDensity: VisualDensity.compact,
                            onPressed: _busy ? null : widget.onDeleteMeta,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: AppTheme.bsDanger,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtareaRow(
    SubtareaAvanceModel sub,
    DateFormat fmtDay,
    DateFormat fmtFull,
  ) {
    final overdue = sub.isOverdue();
    final countdown = sub.countdownLabel();
    final statusBadge = switch (sub.estado) {
      SubtareaAvanceModel.estadoValidada =>
        const BsBadge(text: 'Completada', variant: BsVariant.success),
      SubtareaAvanceModel.estadoEvidenciaEnviada =>
        const BsBadge(text: 'Por aprobar', variant: BsVariant.warning),
      SubtareaAvanceModel.estadoEnCurso =>
        const BsBadge(text: 'En avance', variant: BsVariant.info),
      SubtareaAvanceModel.estadoRechazada =>
        const BsBadge(text: 'Corregir', variant: BsVariant.danger),
      _ => const BsBadge(text: 'Pendiente', variant: BsVariant.secondary),
    };

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: sub.tieneEvidenciaEnRevision && widget.isAdmin
              ? const Color(0xFFEA580C).withValues(alpha: 0.6)
              : AppTheme.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                sub.esValidada
                    ? Icons.check_circle_rounded
                    : sub.tieneEvidenciaEnRevision
                        ? Icons.hourglass_top_rounded
                        : sub.esRechazada
                            ? Icons.error_outline_rounded
                            : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: sub.esValidada
                    ? AppTheme.bsSuccess
                    : sub.tieneEvidenciaEnRevision
                        ? const Color(0xFFEA580C)
                        : sub.esRechazada
                            ? AppTheme.bsDanger
                            : AppTheme.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sub.titulo,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                        decoration:
                            sub.esValidada ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 12.5,
                          color: overdue
                              ? AppTheme.bsDanger
                              : sub.esValidada
                                  ? AppTheme.bsSuccess
                                  : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$countdown · Meta ${fmtDay.format(sub.fechaLimite)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: overdue
                                ? AppTheme.bsDanger
                                : sub.esValidada
                                    ? AppTheme.bsSuccess
                                    : AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              statusBadge,
            ],
          ),

          // Daily progress log / bitácora timeline
          if (sub.bitacora.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'BITÁCORA (${sub.bitacora.length})',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final entry in sub.bitacora.reversed.take(4)) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${entry.autorNombre} · ${fmtFull.format(entry.fecha)}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: entry.isAdmin
                                        ? AppTheme.bsAccent
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                                if (entry.nota.isNotEmpty)
                                  Text(
                                    entry.nota,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (entry.hasPhoto) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => widget.onOpenPhoto(
                                base64: entry.fotoBase64!,
                                title: sub.titulo,
                                author: entry.autorNombre,
                                dateLabel: fmtFull.format(entry.fecha),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.memory(
                                  base64Decode(entry.fotoBase64!),
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            if (sub.evidenciaNota != null && sub.evidenciaNota!.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                'Supervisor: ${sub.evidenciaNota}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
            if (sub.notaAdmin != null && sub.notaAdmin!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Admin: ${sub.notaAdmin}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: sub.esRechazada ? AppTheme.bsDanger : AppTheme.bsAccent,
                ),
              ),
            ],
            if (sub.evidenciaFotoBase64 != null &&
                sub.evidenciaFotoBase64!.isNotEmpty) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => widget.onOpenPhoto(
                  base64: sub.evidenciaFotoBase64!,
                  title: sub.titulo,
                  author: sub.enviadoPor ?? 'Supervisor',
                  dateLabel: fmtFull.format(sub.fechaEvidencia ?? DateTime.now()),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.memory(
                    base64Decode(sub.evidenciaFotoBase64!),
                    height: 110,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ],

          // Role-specific actions
          if (!widget.isAdmin && !sub.esValidada) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 38),
                    ),
                    onPressed: _busy
                        ? null
                        : () => _openSubmitEvidenceSheet(
                              sub,
                              solicitarTerminacion: false,
                            ),
                    icon: const Icon(Icons.note_add_outlined, size: 15),
                    label: const Text('Avance'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 38),
                      backgroundColor: AppTheme.bsAccent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _busy
                        ? null
                        : () => _openSubmitEvidenceSheet(
                              sub,
                              solicitarTerminacion: true,
                            ),
                    icon: const Icon(Icons.task_alt_rounded, size: 15),
                    label: const Text('Terminar'),
                  ),
                ),
              ],
            ),
          ] else if (widget.isAdmin && sub.esValidada) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 36),
                ),
                onPressed: _busy ? null : () => _undoSubtarea(sub),
                icon: const Icon(Icons.undo_rounded, size: 15),
                label: const Text('Deshacer'),
              ),
            ),
          ] else if (widget.isAdmin && !sub.esValidada) ...[
            const SizedBox(height: 8),
            if (!sub.tieneEvidencia)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Esperando evidencia del Supervisor para poder completar.',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Comentar en bitácora',
                  visualDensity: VisualDensity.compact,
                  onPressed: _busy ? null : () => _openAdminCommentDialog(sub),
                  icon: Icon(
                    Icons.add_comment_outlined,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                if (sub.tieneEvidencia) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 38),
                        foregroundColor: AppTheme.bsDanger,
                        side: BorderSide(color: AppTheme.bsDangerBorder),
                      ),
                      onPressed:
                          _busy ? null : () => _resolveSubtarea(sub, false),
                      icon: const Icon(Icons.close_rounded, size: 15),
                      label: const Text('Corregir'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 38),
                      backgroundColor: AppTheme.bsSuccess,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: (_busy || !sub.tieneEvidencia)
                        ? null
                        : () => _resolveSubtarea(sub, true),
                    icon: const Icon(Icons.check_rounded, size: 15),
                    label: const Text('Completar'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens a 100% solid opaque modal sheet containing the live Admin <-> Supervisor
/// chat for [obra], keeping the main Obra screen clean and uncluttered.
Future<void> showObraChatSheet({
  required BuildContext context,
  required ObraModel obra,
  required bool isAdmin,
  required void Function({
    required String base64,
    required String title,
    required String author,
    required String dateLabel,
  }) onOpenPhoto,
}) async {
  final chatCtrl = TextEditingController();
  bool sending = false;
  final fmt = DateFormat('dd MMM · HH:mm');

  // Mark messages from the other role as read immediately upon opening chat
  context.read<AppProvider>().markChatRead(obra.id, forAdmin: isAdmin);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final provider = ctx.watch<AppProvider>();
        final mensajes = provider.mensajesObra
            .where((m) => m.obraId == obra.id)
            .toList();
        if (provider.unreadChatCountForObra(obra.id, forAdmin: isAdmin) > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            provider.markChatRead(obra.id, forAdmin: isAdmin);
          });
        }

        Future<void> sendMessage({
          String? fotoBase64,
          String? overrideText,
        }) async {
          if (sending) return;
          final text = (overrideText ?? chatCtrl.text).trim();
          if (text.isEmpty && (fotoBase64 == null || fotoBase64.isEmpty)) return;
          setModalState(() => sending = true);
          try {
            await provider.enviarMensajeObra(
              obraId: obra.id,
              texto: text,
              fotoBase64: fotoBase64,
              autorRolOverride: isAdmin ? 'ADMIN' : 'SUPERVISOR',
            );
            if (overrideText == null) chatCtrl.clear();
          } finally {
            if (ctx.mounted) setModalState(() => sending = false);
          }
        }

        Future<void> pickPhoto() async {
          FocusManager.instance.primaryFocus?.unfocus();
          final captured = await showModalBottomSheet<String>(
            context: ctx,
            isScrollControlled: true,
            backgroundColor: AppTheme.cardBg,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (_) => const QuickPhotoSheet(
              title: 'Enviar foto a la obra',
              preferBackCamera: true,
            ),
          );
          if (captured == null || captured.isEmpty || !ctx.mounted) return;
          final caption = chatCtrl.text.trim();
          await sendMessage(
            fotoBase64: captured,
            overrideText: caption.isNotEmpty
                ? caption
                : isAdmin
                    ? 'Fotografía enviada por Administrador'
                    : 'Fotografía enviada por Supervisor',
          );
          if (caption.isNotEmpty) chatCtrl.clear();
        }

        return SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.78,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              14 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.forum_outlined, size: 19, color: AppTheme.bsAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAdmin
                                ? 'Chat con Supervisor'
                                : 'Chat con Administrador',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            obra.nombre,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Expanded(
                  child: mensajes.isEmpty
                      ? BsEmptyState(
                          icon: Icons.forum_outlined,
                          title: 'Sin mensajes en ${obra.nombre}',
                          subtitle:
                              'Envía instrucciones, dudas o fotografías; se sincronizan al instante entre Admin y Supervisor.',
                        )
                      : ListView.separated(
                          itemCount: mensajes.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final msg = mensajes[idx];
                            final isMine = isAdmin ? msg.isAdmin : msg.isSupervisor;
                            return _ChatBubble(
                              msg: msg,
                              isMine: isMine,
                              fmt: fmt,
                              onOpenPhoto: onOpenPhoto,
                            );
                          },
                        ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Enviar foto',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.wellBg,
                        foregroundColor: AppTheme.bsAccent,
                      ),
                      onPressed: sending ? null : pickPhoto,
                      icon: const Icon(Icons.camera_alt_outlined, size: 19),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: chatCtrl,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => sendMessage(),
                        decoration: InputDecoration(
                          hintText: isAdmin
                              ? 'Mensaje al Supervisor...'
                              : 'Mensaje al Administrador...',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          filled: true,
                          fillColor: AppTheme.wellBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Enviar',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.bsDark,
                        foregroundColor: AppTheme.inkOnDark,
                      ),
                      onPressed: sending ? null : () => sendMessage(),
                      icon: sending
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.inkOnDark,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  chatCtrl.dispose();
}

class _ChatBubble extends StatelessWidget {
  final MensajeObraModel msg;
  final bool isMine;
  final DateFormat fmt;
  final void Function({
    required String base64,
    required String title,
    required String author,
    required String dateLabel,
  }) onOpenPhoto;

  const _ChatBubble({
    required this.msg,
    required this.isMine,
    required this.fmt,
    required this.onOpenPhoto,
  });

  @override
  Widget build(BuildContext context) {
    final bubbleBg = isMine ? AppTheme.bsDark : AppTheme.wellBg;
    final textColor = isMine ? AppTheme.inkOnDark : AppTheme.textPrimary;
    final metaColor = isMine
        ? AppTheme.inkOnDark.withValues(alpha: 0.72)
        : AppTheme.textSecondary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: bubbleBg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isMine ? 14 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 14),
            ),
            border: isMine ? null : Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                msg.isAdmin ? 'Administrador' : 'Supervisor',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isMine
                      ? AppTheme.inkOnDark.withValues(alpha: 0.8)
                      : AppTheme.bsAccent,
                ),
              ),
              if (msg.hasPhoto) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => onOpenPhoto(
                    base64: msg.fotoBase64!,
                    title: msg.texto.isNotEmpty
                        ? msg.texto
                        : 'Fotografía compartida',
                    author: msg.isAdmin ? 'Administrador' : 'Supervisor',
                    dateLabel: fmt.format(msg.fecha),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      base64Decode(msg.fotoBase64!),
                      width: 220,
                      height: 125,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
              if (msg.texto.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  msg.texto,
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  fmt.format(msg.fecha),
                  style: TextStyle(fontSize: 10, color: metaColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
