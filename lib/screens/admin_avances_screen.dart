import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/avance_obra_model.dart';
import '../models/mensaje_obra_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/liquid_glass_pill.dart';
import '../widgets/quick_photo_sheet.dart';

/// Admin → Obra: vista unificada por sitio con selector de Obra, metas estilo
/// Sprints, galería fotográfica en carrusel (Admin + Supervisor), chat en vivo
/// con el Supervisor, y edición directa de geocerca/horario de Check-In/Out
/// (que notifica automáticamente al Supervisor con confirmación de lectura).
class AdminAvancesScreen extends StatefulWidget {
  const AdminAvancesScreen({super.key});

  @override
  State<AdminAvancesScreen> createState() => _AdminAvancesScreenState();
}

class _AdminAvancesScreenState extends State<AdminAvancesScreen> {
  static const _fases = [
    'Cimentación',
    'Estructura',
    'Albañilería',
    'Instalaciones',
    'Acabados',
  ];
  static const _periodos = ['Diario', 'Semanal', 'Mensual'];

  String? _selectedObraId;
  int _metaTab = 0; // 0 = En curso, 1 = Pendientes, 2 = Completadas
  final TextEditingController _chatCtrl = TextEditingController();
  bool _sendingChat = false;

  // Draft state for Admin geofence & Check-In/Out schedule editor per selected Obra
  String? _draftObraId;
  double _draftLat = ObraModel.defaultObra.latitud;
  double _draftLng = ObraModel.defaultObra.longitud;
  double _draftRadio = ObraModel.defaultObra.radioMetros;
  String _draftEntrada = ObraModel.defaultObra.horaEntrada;
  String _draftSalida = ObraModel.defaultObra.horaSalida;
  int _draftTolAntes = ObraModel.defaultObra.toleranciaAntesMinutos;
  int _draftTolDespues = ObraModel.defaultObra.toleranciaDespuesMinutos;
  bool _savingObra = false;

  @override
  void dispose() {
    _chatCtrl.dispose();
    super.dispose();
  }

  void _syncDraftWithObra(ObraModel obra, {bool force = false}) {
    if (!force && _draftObraId == obra.id) return;
    _draftObraId = obra.id;
    _draftLat = obra.latitud;
    _draftLng = obra.longitud;
    _draftRadio = obra.radioMetros.clamp(30, 500);
    _draftEntrada = obra.horaEntrada;
    _draftSalida = obra.horaSalida;
    _draftTolAntes = obra.toleranciaAntesMinutos;
    _draftTolDespues = obra.toleranciaDespuesMinutos;
  }

  bool _hasObraDraftChanges(ObraModel obra) {
    return (_draftLat - obra.latitud).abs() > 0.00001 ||
        (_draftLng - obra.longitud).abs() > 0.00001 ||
        _draftRadio.round() != obra.radioMetros.round() ||
        _draftEntrada != obra.horaEntrada ||
        _draftSalida != obra.horaSalida ||
        _draftTolAntes != obra.toleranciaAntesMinutos ||
        _draftTolDespues != obra.toleranciaDespuesMinutos;
  }

  Future<void> _pickTime({required bool isEntrada}) async {
    final current = isEntrada ? _draftEntrada : _draftSalida;
    final parts = current.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '') ??
          (isEntrada ? 8 : 17),
      minute: int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isEntrada) {
        _draftEntrada = formatted;
      } else {
        _draftSalida = formatted;
      }
    });
  }

  Future<void> _confirmAndSaveObraChanges(ObraModel currentObra) async {
    final updated = currentObra.copyWith(
      latitud: double.parse(_draftLat.toStringAsFixed(6)),
      longitud: double.parse(_draftLng.toStringAsFixed(6)),
      radioMetros: _draftRadio.roundToDouble(),
      horaEntrada: _draftEntrada,
      horaSalida: _draftSalida,
      toleranciaAntesMinutos: _draftTolAntes,
      toleranciaDespuesMinutos: _draftTolDespues,
    );
    final diffs = AppProvider.buildObraDiff(currentObra, updated);
    if (diffs.isEmpty) return;

    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cancelar',
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, _) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 8 * curved.value,
            sigmaY: 8 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Material(
                    color: AppTheme.cardBg,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.bsRadiusXl),
                      side: BorderSide(color: AppTheme.borderSubtle, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.edit_location_alt_outlined,
                                    color: AppTheme.bsAccent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Aplicar cambios en ${currentObra.nombre}',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Al guardar, se enviará automáticamente un aviso obligatorio al Supervisor para confirmar que leyó estos cambios:',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.wellBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final d in diffs)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        '• $d',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancelar'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.bsDark,
                                      foregroundColor: AppTheme.inkOnDark,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('Guardar y avisar'),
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
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;
    setState(() => _savingObra = true);
    try {
      await context.read<AppProvider>().guardarObra(updated);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: const Text(
            'Obra actualizada y aviso enviado al Supervisor.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('No se pudo guardar: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingObra = false);
    }
  }

  Future<void> _quickMoveMetaEstado(
    AvanceObraModel meta,
    String nextEstado,
  ) async {
    final provider = context.read<AppProvider>();
    final nextPct = switch (nextEstado) {
      'completado' => 100.0,
      'pendiente' => 0.0,
      _ => meta.porcentajeReal <= 0 || meta.porcentajeReal >= 100
          ? 50.0
          : meta.porcentajeReal,
    };
    try {
      await provider.actualizarAvanceObraProgress(
        avance: meta,
        estado: nextEstado,
        porcentajeReal: nextPct,
      );
      HapticFeedback.lightImpact();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsDanger,
          content: Text('No se pudo actualizar la meta: $e'),
        ),
      );
    }
  }

  Future<void> _openMetaDetailModal(AvanceObraModel meta) async {
    final provider = context.read<AppProvider>();
    String estado = meta.estado;
    double pct = meta.porcentajeReal.clamp(0, 100);
    String? foto = meta.fotoBase64;
    final notesCtrl = TextEditingController(text: meta.descripcion);
    bool saving = false;
    final dateFmt = DateFormat('dd MMM yyyy · HH:mm');

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.48),
      transitionDuration: const Duration(milliseconds: 230),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, _) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 7 * curved.value,
            sigmaY: 7 * curved.value,
          ),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    24,
                    18,
                    MediaQuery.viewInsetsOf(ctx).bottom + 24,
                  ),
                  child: Material(
                    color: AppTheme.cardBg,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.bsRadiusXl),
                      side: BorderSide(color: AppTheme.borderSubtle, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: StatefulBuilder(
                        builder: (modalCtx, setModalState) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            meta.titulo,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${meta.fasePlaneacion} · ${dateFmt.format(meta.fecha)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Eliminar meta',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: saving
                                          ? null
                                          : () async {
                                              await provider
                                                  .eliminarAvanceObra(meta.id);
                                              if (modalCtx.mounted) {
                                                Navigator.of(modalCtx).pop();
                                              }
                                            },
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: AppTheme.bsDanger,
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          Navigator.of(modalCtx).pop(),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                                if (foto != null && foto!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    onTap: () => _openPhotoLightbox(
                                      base64: foto!,
                                      title: meta.titulo,
                                      author: meta.reportadoPor,
                                      dateLabel: dateFmt.format(meta.fecha),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        base64Decode(foto!),
                                        height: 150,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final opt in const [
                                      ('pendiente', 'Pendiente'),
                                      ('en_curso', 'En curso'),
                                      ('completado', 'Completada'),
                                    ])
                                      ChoiceChip(
                                        label: Text(opt.$2),
                                        selected: estado == opt.$1,
                                        onSelected: (_) => setModalState(() {
                                          estado = opt.$1;
                                          if (opt.$1 == 'completado') {
                                            pct = 100;
                                          } else if (opt.$1 == 'pendiente') {
                                            pct = 0;
                                          } else if (pct == 0 || pct == 100) {
                                            pct = 50;
                                          }
                                        }),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      'Avance',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const Spacer(),
                                    BsBadge(
                                      text: '${pct.round()}%',
                                      variant: estado == 'completado'
                                          ? BsVariant.success
                                          : estado == 'en_curso'
                                              ? BsVariant.info
                                              : BsVariant.secondary,
                                    ),
                                  ],
                                ),
                                Slider(
                                  value: pct,
                                  min: 0,
                                  max: 100,
                                  divisions: 20,
                                  activeColor: estado == 'completado'
                                      ? AppTheme.bsSuccess
                                      : AppTheme.bsAccent,
                                  onChanged: (v) => setModalState(() {
                                    pct = v;
                                    estado = v >= 100
                                        ? 'completado'
                                        : v <= 0
                                            ? 'pendiente'
                                            : 'en_curso';
                                  }),
                                ),
                                TextField(
                                  controller: notesCtrl,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Notas o indicaciones',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    final captured =
                                        await showModalBottomSheet<String>(
                                      context: modalCtx,
                                      isScrollControlled: true,
                                      backgroundColor: AppTheme.cardBg,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(20),
                                        ),
                                      ),
                                      builder: (_) => const QuickPhotoSheet(
                                        title: 'Fotografía de la meta',
                                        preferBackCamera: true,
                                      ),
                                    );
                                    if (captured != null &&
                                        captured.isNotEmpty) {
                                      setModalState(() => foto = captured);
                                    }
                                  },
                                  icon: Icon(
                                    foto != null
                                        ? Icons.photo_camera_back_outlined
                                        : Icons.add_a_photo_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    foto != null
                                        ? 'Cambiar fotografía'
                                        : 'Adjuntar fotografía',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.bsDark,
                                    foregroundColor: AppTheme.inkOnDark,
                                    minimumSize: const Size(0, 46),
                                  ),
                                  onPressed: saving
                                      ? null
                                      : () async {
                                          setModalState(() => saving = true);
                                          try {
                                            await provider
                                                .actualizarAvanceObraProgress(
                                              avance: meta,
                                              estado: estado,
                                              porcentajeReal:
                                                  pct.roundToDouble(),
                                              descripcion:
                                                  notesCtrl.text.trim(),
                                              fotoBase64: foto,
                                            );
                                            HapticFeedback.mediumImpact();
                                            if (modalCtx.mounted) {
                                              Navigator.of(modalCtx).pop();
                                            }
                                          } catch (_) {
                                            setModalState(() => saving = false);
                                          }
                                        },
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: Text(
                                    saving ? 'Guardando…' : 'Guardar cambios',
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
        );
      },
    );

    notesCtrl.dispose();
  }

  Future<void> _openPhotoLightbox({
    required String base64,
    required String title,
    required String author,
    required String dateLabel,
  }) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, _) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return BackdropFilter(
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
                  padding: const EdgeInsets.all(18),
                  child: Material(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    elevation: 20,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 380),
                            child: InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 3.5,
                              child: Image.memory(
                                base64Decode(base64),
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Container(
                                  height: 180,
                                  color: AppTheme.wellBg,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$author · $dateLabel',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                          ),
                        ],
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
  }

  Future<void> _sendObraChatMessage(
    ObraModel obra, {
    String? fotoBase64,
    String? overrideText,
  }) async {
    if (_sendingChat) return;
    final text = (overrideText ?? _chatCtrl.text).trim();
    if (text.isEmpty && (fotoBase64 == null || fotoBase64.isEmpty)) return;
    setState(() => _sendingChat = true);
    try {
      await context.read<AppProvider>().enviarMensajeObra(
            obraId: obra.id,
            texto: text,
            fotoBase64: fotoBase64,
            autorRolOverride: 'ADMIN',
          );
      if (overrideText == null) {
        _chatCtrl.clear();
      }
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsDanger,
            content: Text('No se pudo enviar: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingChat = false);
    }
  }

  Future<void> _captureAndSendSitePhoto(ObraModel obra) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final captured = await showModalBottomSheet<String>(
      context: context,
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
    if (captured == null || captured.isEmpty || !mounted) return;
    final caption = _chatCtrl.text.trim();
    await _sendObraChatMessage(
      obra,
      fotoBase64: captured,
      overrideText:
          caption.isNotEmpty ? caption : 'Fotografía enviada por Administrador',
    );
    if (caption.isNotEmpty) {
      _chatCtrl.clear();
    }
  }

  Future<void> _openNewAvanceSheet(
    BuildContext context,
    ObraModel activeObra,
  ) async {
    final provider = context.read<AppProvider>();
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    String fase = _fases[1];
    String periodo = _periodos.first;
    String estado = 'en_curso';
    double pctReal = 25;
    double pctPlaneado = 30;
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
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Nueva meta / avance · ${activeObra.nombre}',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: fase,
                        decoration:
                            const InputDecoration(labelText: 'Fase planeación'),
                        items: _fases
                            .map((f) =>
                                DropdownMenuItem(value: f, child: Text(f)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => fase = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: periodo,
                        decoration: const InputDecoration(labelText: 'Corte'),
                        items: _periodos
                            .map((p) =>
                                DropdownMenuItem(value: p, child: Text(p)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => periodo = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tituloCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título de la meta / avance',
                    hintText: 'Ej. Colado de losa nivel 2',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final opt in const [
                      ('pendiente', 'Pendiente', 0.0),
                      ('en_curso', 'En curso', 25.0),
                      ('completado', 'Completada', 100.0),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: estado == opt.$1,
                        onSelected: (_) => setModalState(() {
                          estado = opt.$1;
                          if (opt.$1 == 'pendiente') {
                            pctReal = 0;
                          } else if (opt.$1 == 'completado') {
                            pctReal = 100;
                          } else if (pctReal == 0 || pctReal == 100) {
                            pctReal = opt.$3;
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Avance físico real: ${pctReal.round()}% (Planeado: ${pctPlaneado.round()}%)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Slider(
                  value: pctReal,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  activeColor: AppTheme.bsAccent,
                  onChanged: (v) => setModalState(() {
                    pctReal = v;
                    estado = v >= 100
                        ? 'completado'
                        : v <= 0
                            ? 'pendiente'
                            : 'en_curso';
                  }),
                ),
                Slider(
                  value: pctPlaneado,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  activeColor: AppTheme.bsDark,
                  onChanged: (v) => setModalState(() => pctPlaneado = v),
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción o instrucciones',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final captured = await showModalBottomSheet<String?>(
                      context: ctx,
                      isScrollControlled: true,
                      builder: (_) => const QuickPhotoSheet(
                        title: 'Captura fotográfica de avance',
                        preferBackCamera: true,
                      ),
                    );
                    if (captured != null) {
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
                        ? 'Adjuntar fotografía'
                        : 'Fotografía lista (cambiar)',
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.bsDark,
                    foregroundColor: AppTheme.inkOnDark,
                    minimumSize: const Size(0, 46),
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          final cleanTitle = SecuritySanitizer.sanitizeText(
                            tituloCtrl.text,
                            maxLength: 140,
                          );
                          if (cleanTitle.isEmpty) return;
                          setModalState(() => saving = true);
                          await provider.crearAvanceObra(
                            AvanceObraModel(
                              id: '',
                              obraId: activeObra.id,
                              titulo: cleanTitle,
                              fasePlaneacion: fase,
                              periodo: periodo,
                              porcentajeReal: pctReal,
                              porcentajePlaneado: pctPlaneado,
                              descripcion: SecuritySanitizer.sanitizeText(
                                descCtrl.text,
                                maxLength: 1000,
                              ),
                              reportadoPor: 'Administrador',
                              fotoBase64: fotoBase64,
                              estado: estado,
                              fecha: DateTime.now(),
                            ),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Guardando…' : 'Guardar meta / avance'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    tituloCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obras = provider.obras;
    final currentObra = obras.firstWhere(
      (o) => o.id == _selectedObraId,
      orElse: () => obras.isNotEmpty ? obras.first : provider.activeObra,
    );
    _syncDraftWithObra(currentObra);

    final allMetas = provider.avancesObra
        .where((a) => a.obraId == currentObra.id)
        .toList();
    final enCursoMetas =
        allMetas.where((a) => a.estado == 'en_curso').toList();
    final pendientesMetas =
        allMetas.where((a) => a.estado == 'pendiente').toList();
    final completadasMetas =
        allMetas.where((a) => a.estado == 'completado').toList();
    final faltantesCount = enCursoMetas.length + pendientesMetas.length;
    final avgProgress = allMetas.isEmpty
        ? 0.0
        : (allMetas.fold<double>(0, (acc, m) => acc + m.porcentajeReal) /
                allMetas.length)
            .clamp(0.0, 100.0);

    final visibleMetas = switch (_metaTab) {
      0 => enCursoMetas,
      1 => pendientesMetas,
      _ => completadasMetas,
    };

    final mensajes = provider.mensajesObra
        .where((m) => m.obraId == currentObra.id)
        .toList();

    final galleryItems = <({
      String id,
      String base64,
      String title,
      String author,
      bool isAdmin,
      DateTime fecha,
    })>[
      for (final a in allMetas)
        if (a.fotoBase64 != null && a.fotoBase64!.isNotEmpty)
          (
            id: 'av_${a.id}',
            base64: a.fotoBase64!,
            title: a.titulo,
            author: a.reportadoPor.toLowerCase().contains('admin')
                ? 'Admin'
                : 'Supervisor',
            isAdmin: a.reportadoPor.toLowerCase().contains('admin'),
            fecha: a.fecha,
          ),
      for (final m in mensajes)
        if (m.hasPhoto)
          (
            id: 'msg_${m.id}',
            base64: m.fotoBase64!,
            title: m.texto.isNotEmpty ? m.texto : 'Evidencia fotográfica',
            author: m.isAdmin ? 'Admin' : 'Supervisor',
            isAdmin: m.isAdmin,
            fecha: m.fecha,
          ),
    ]..sort((a, b) => b.fecha.compareTo(a.fecha));

    final hasObraChanges = _hasObraDraftChanges(currentObra);
    final fmt = DateFormat('dd MMM · HH:mm');

    return Scaffold(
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
          'Obra',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Nueva meta / avance',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openNewAvanceSheet(context, currentObra),
          ),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // SELECTOR DE OBRA (Liquid Glass flotante)
            if (obras.length > 1) ...[
              LiquidGlassContainer(
                borderRadius: AppTheme.bsRadiusLg,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s16,
                  vertical: 4,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: currentObra.id,
                    isExpanded: true,
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.textSecondary,
                    ),
                    items: obras
                        .map(
                          (o) => DropdownMenuItem(
                            value: o.id,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_city_outlined,
                                  size: 18,
                                  color: AppTheme.bsAccent,
                                ),
                                const SizedBox(width: AppSpace.s8),
                                Expanded(
                                  child: Text(
                                    o.nombre,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.bodyStrong,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (nextId) {
                      if (nextId == null) return;
                      final nextObra = obras.firstWhere(
                        (o) => o.id == nextId,
                        orElse: () => currentObra,
                      );
                      setState(() {
                        _selectedObraId = nextId;
                        _syncDraftWithObra(nextObra, force: true);
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
            ],

            // 1. SPRINT-STYLE HERO: METAS Y PROGRESO DE OBRA
            BsCard(
              bodyPadding: const EdgeInsets.all(16),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.bsAccentSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.flag_rounded,
                          color: AppTheme.bsAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentObra.nombre,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Progreso de metas de obra',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: allMetas.isEmpty
                              ? AppTheme.wellBg
                              : faltantesCount == 0
                                  ? AppTheme.bsSuccess.withValues(alpha: 0.14)
                                  : AppTheme.bsWarning.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          allMetas.isEmpty
                              ? 'SIN METAS'
                              : faltantesCount == 0
                                  ? 'AL DÍA'
                                  : 'FALTAN $faltantesCount',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: allMetas.isEmpty
                                ? AppTheme.textSecondary
                                : faltantesCount == 0
                                    ? AppTheme.bsSuccess
                                    : AppTheme.bsWarning,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${avgProgress.round()}%',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '${completadasMetas.length} de ${allMetas.length} completadas',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: avgProgress / 100.0),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder: (_, val, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: val.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: AppTheme.wellBg,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          avgProgress >= 100
                              ? AppTheme.bsSuccess
                              : AppTheme.bsAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _miniSprintStat(
                        'En curso',
                        enCursoMetas.length,
                        AppTheme.bsAccent,
                      ),
                      const SizedBox(width: 8),
                      _miniSprintStat(
                        'Pendientes',
                        pendientesMetas.length,
                        AppTheme.bsWarning,
                      ),
                      const SizedBox(width: 8),
                      _miniSprintStat(
                        'Completadas',
                        completadasMetas.length,
                        AppTheme.bsSuccess,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.bsDark,
                      foregroundColor: AppTheme.inkOnDark,
                      minimumSize: const Size(0, 42),
                    ),
                    onPressed: () => _openNewAvanceSheet(context, currentObra),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Nueva meta / avance',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. TABLERO DE METAS (EN CURSO / PENDIENTES / COMPLETADAS)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _metaFilterChip(
                    index: 0,
                    label: 'En curso',
                    count: enCursoMetas.length,
                    accent: AppTheme.bsAccent,
                  ),
                  const SizedBox(width: 8),
                  _metaFilterChip(
                    index: 1,
                    label: 'Pendientes',
                    count: pendientesMetas.length,
                    accent: AppTheme.bsWarning,
                  ),
                  const SizedBox(width: 8),
                  _metaFilterChip(
                    index: 2,
                    label: 'Completadas',
                    count: completadasMetas.length,
                    accent: AppTheme.bsSuccess,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: visibleMetas.isEmpty
                  ? BsCard(
                      key: ValueKey('admin_empty_${currentObra.id}_$_metaTab'),
                      bodyPadding: const EdgeInsets.all(16),
                      body: Text(
                        _metaTab == 0
                            ? 'No hay metas en curso en ${currentObra.nombre}.'
                            : _metaTab == 1
                                ? 'Sin metas pendientes en cola.'
                                : 'Aún no hay metas completadas en esta obra.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  : Column(
                      key: ValueKey('admin_list_${currentObra.id}_$_metaTab'),
                      children: [
                        for (int i = 0; i < visibleMetas.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildMetaSprintCard(visibleMetas[i], fmt),
                        ],
                      ],
                    ),
            ),

            const SizedBox(height: 18),

            // 3. GALERÍA DE OBRA (CARRUSEL ADMIN + SUPERVISOR)
            Row(
              children: [
                Icon(Icons.photo_library_outlined,
                    size: 17, color: AppTheme.bsAccent),
                const SizedBox(width: 7),
                Text(
                  'Galería de obra',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                BsBadge(
                  text: '${galleryItems.length}',
                  variant: BsVariant.secondary,
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  onPressed: _sendingChat
                      ? null
                      : () => _captureAndSendSitePhoto(currentObra),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: const Text(
                    'Subir foto',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (galleryItems.isEmpty)
              BsCard(
                bodyPadding: const EdgeInsets.all(16),
                body: Text(
                  'Las fotografías compartidas por ti o por el Supervisor en esta obra aparecerán aquí en carrusel.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              )
            else
              SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: galleryItems.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    final item = galleryItems[idx];
                    final dateLabel = fmt.format(item.fecha);
                    return GestureDetector(
                      onTap: () => _openPhotoLightbox(
                        base64: item.base64,
                        title: item.title,
                        author: item.author,
                        dateLabel: dateLabel,
                      ),
                      child: Container(
                        width: 164,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.borderSubtle),
                          color: AppTheme.cardBg,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(
                              base64Decode(item.base64),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: AppTheme.wellBg,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: (item.isAdmin
                                          ? AppTheme.bsAccent
                                          : AppTheme.bsDark)
                                      .withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.author,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding:
                                    const EdgeInsets.fromLTRB(9, 18, 9, 8),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.78),
                                    ],
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      dateLabel,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.white
                                            .withValues(alpha: 0.82),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 18),

            // 4. CONVERSACIÓN EN VIVO CON SUPERVISOR (DIRECTA EN PANTALLA)
            BsCard(
              header: Row(
                children: [
                  Icon(Icons.forum_outlined, size: 16, color: AppTheme.bsAccent),
                  const SizedBox(width: 8),
                  Text(
                    'Chat con Supervisor',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  BsBadge(
                    text: '${mensajes.length}',
                    variant: BsVariant.secondary,
                  ),
                ],
              ),
              bodyPadding: const EdgeInsets.all(12),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mensajes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Sin mensajes aún en ${currentObra.nombre}. Escribe o envía una foto al Supervisor.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 270),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: mensajes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) =>
                            _buildObraChatBubble(mensajes[idx], fmt),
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
                        onPressed: _sendingChat
                            ? null
                            : () => _captureAndSendSitePhoto(currentObra),
                        icon: const Icon(Icons.camera_alt_outlined, size: 19),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _chatCtrl,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendObraChatMessage(currentObra),
                          decoration: InputDecoration(
                            hintText: 'Mensaje al Supervisor...',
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
                        onPressed: _sendingChat
                            ? null
                            : () => _sendObraChatMessage(currentObra),
                        icon: _sendingChat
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

            const SizedBox(height: 18),

            // 5. GEOCERCA Y HORARIO DE CHECK-IN/OUT (EDITABLE POR ADMIN)
            BsCard(
              header: Row(
                children: [
                  Icon(Icons.edit_location_alt_outlined,
                      size: 16, color: AppTheme.bsDanger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Geocerca y horario de Check-In/Out',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  BsBadge(
                    text: '${_draftRadio.round()} m',
                    variant: BsVariant.info,
                  ),
                ],
              ),
              bodyPadding: const EdgeInsets.all(14),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GeofenceMapPicker(
                    key: ValueKey('admin_geo_${currentObra.id}'),
                    latitude: _draftLat,
                    longitude: _draftLng,
                    radiusMeters: _draftRadio,
                    height: 220,
                    onLocationSelected: (lat, lng) {
                      setState(() {
                        _draftLat = lat;
                        _draftLng = lng;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        'Radio permitido',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      BsBadge(
                        text: '${_draftRadio.round()} metros',
                        variant: BsVariant.secondary,
                      ),
                    ],
                  ),
                  Slider(
                    value: _draftRadio.clamp(30, 500),
                    min: 30,
                    max: 500,
                    divisions: 47,
                    activeColor: AppTheme.bsAccent,
                    onChanged: (v) => setState(() => _draftRadio = v),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isEntrada: true),
                          icon: const Icon(Icons.login_rounded, size: 16),
                          label: Text('Entrada $_draftEntrada'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isEntrada: false),
                          icon: const Icon(Icons.logout_rounded, size: 16),
                          label: Text('Salida $_draftSalida'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _toleranceStepper(
                          label: 'Antes (min)',
                          value: _draftTolAntes,
                          onChanged: (v) =>
                              setState(() => _draftTolAntes = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toleranceStepper(
                          label: 'Después (min)',
                          value: _draftTolDespues,
                          onChanged: (v) =>
                              setState(() => _draftTolDespues = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.bsDark,
                      foregroundColor: AppTheme.inkOnDark,
                      minimumSize: const Size(0, 46),
                    ),
                    onPressed: (!hasObraChanges || _savingObra)
                        ? null
                        : () => _confirmAndSaveObraChanges(currentObra),
                    icon: _savingObra
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.inkOnDark,
                            ),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _savingObra
                          ? 'Guardando…'
                          : hasObraChanges
                              ? 'Guardar cambios y avisar al Supervisor'
                              : 'Sin cambios pendientes',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _toleranceStepper({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.wellBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Text(
                  '$value min',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: value >= 5 ? () => onChanged(value - 5) : null,
            icon: const Icon(Icons.remove_rounded, size: 16),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: value <= 175 ? () => onChanged(value + 5) : null,
            icon: const Icon(Icons.add_rounded, size: 16),
          ),
        ],
      ),
    );
  }

  Widget _miniSprintStat(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.wellBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaFilterChip({
    required int index,
    required String label,
    required int count,
    required Color accent,
  }) {
    final selected = _metaTab == index;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppType.captionStrong.copyWith(
              fontSize: 13,
              color: selected ? AppTheme.inkOnDark : AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? AppTheme.inkOnDark.withValues(alpha: 0.16)
                  : AppTheme.wellBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: AppType.captionStrong.copyWith(
                fontSize: 11,
                color: selected ? AppTheme.inkOnDark : AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: () => setState(() => _metaTab = index),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: selected
            ? AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.bsAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: content,
              )
            : LiquidGlassContainer(
                borderRadius: 999,
                child: Center(child: content),
              ),
      ),
    );
  }

  Widget _buildMetaSprintCard(AvanceObraModel meta, DateFormat fmt) {
    final accentColor = meta.estado == 'completado'
        ? AppTheme.bsSuccess
        : meta.estado == 'en_curso'
            ? AppTheme.bsAccent
            : AppTheme.bsWarning;

    return BsCard(
      bodyPadding: EdgeInsets.zero,
      body: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openMetaDetailModal(meta),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meta.fotoBase64 != null &&
                      meta.fotoBase64!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        base64Decode(meta.fotoBase64!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.titulo,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${meta.fasePlaneacion} · ${fmt.format(meta.fecha)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  BsBadge(
                    text: '${meta.porcentajeReal.round()}%',
                    variant: meta.estado == 'completado'
                        ? BsVariant.success
                        : meta.estado == 'en_curso'
                            ? BsVariant.info
                            : BsVariant.warning,
                  ),
                ],
              ),
              if (meta.descripcion.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  meta.descripcion,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (meta.porcentajeReal / 100.0).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppTheme.wellBg,
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Toca para editar',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (meta.estado == 'pendiente')
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () => _quickMoveMetaEstado(meta, 'en_curso'),
                      icon: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: const Text(
                        'Iniciar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else if (meta.estado == 'en_curso')
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppTheme.bsSuccess,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () =>
                          _quickMoveMetaEstado(meta, 'completado'),
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                      ),
                      label: const Text(
                        'Completar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppTheme.textSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      ),
                      onPressed: () => _quickMoveMetaEstado(meta, 'en_curso'),
                      icon: const Icon(Icons.replay_rounded, size: 15),
                      label: const Text(
                        'Reabrir',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildObraChatBubble(MensajeObraModel msg, DateFormat fmt) {
    final isMine = msg.isAdmin;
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
                  onTap: () => _openPhotoLightbox(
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
