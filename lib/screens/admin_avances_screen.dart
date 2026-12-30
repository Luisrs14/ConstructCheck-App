import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/avance_obra_model.dart';
import '../models/obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/security_sanitizer.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/geofence_map_picker.dart';
import '../widgets/liquid_glass_pill.dart';
import '../widgets/obra_validation_widgets.dart';
import '../widgets/quick_photo_sheet.dart';

/// Admin → Obra: vista unificada por sitio con selector de Obra, metas de
/// validación Admin ↔ Supervisor con cálculo automático de %, tarjetas
/// colapsadas por default, galería fotográfica, chat en modal dedicado y
/// edición directa de geocerca/horario de Check-In/Out.
class AdminAvancesScreen extends StatefulWidget {
  final String? initialObraId;

  const AdminAvancesScreen({super.key, this.initialObraId});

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

  String? _selectedObraId;
  int _metaTab = 0; // 0 = Todas, 1 = Pendientes, 2 = En curso, 3 = Completadas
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
  void initState() {
    super.initState();
    _selectedObraId = widget.initialObraId;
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
    setState(() => _sendingChat = true);
    try {
      await context.read<AppProvider>().enviarMensajeObra(
            obraId: obra.id,
            texto: 'Fotografía enviada por Administrador',
            fotoBase64: captured,
            autorRolOverride: 'ADMIN',
          );
      HapticFeedback.lightImpact();
    } finally {
      if (mounted) setState(() => _sendingChat = false);
    }
  }

  Future<void> _openNewAvanceSheet(
    BuildContext context,
    ObraModel activeObra,
  ) async {
    final provider = context.read<AppProvider>();
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final draftLines = <({TextEditingController ctrl, DateTime deadline})>[
      (
        ctrl: TextEditingController(),
        deadline: DateTime.now().add(const Duration(days: 3)),
      ),
    ];

    String fase = _fases[1];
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
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nueva tarea · ${activeObra.nombre}',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Inicia en 0% y avanza automáticamente al validar líneas.',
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
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: fase,
                  decoration: const InputDecoration(labelText: 'Fase de obra'),
                  items: _fases
                      .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => fase = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tituloCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la tarea / meta',
                    hintText: 'Ej. Estructura de losa nivel 2',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Instrucciones al Supervisor (opcional)',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'LÍNEAS DE VALIDACIÓN (${draftLines.length})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: saving
                          ? null
                          : () {
                              setModalState(() {
                                draftLines.add((
                                  ctrl: TextEditingController(),
                                  deadline: DateTime.now()
                                      .add(Duration(days: 3 + draftLines.length * 2)),
                                ));
                              });
                            },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Añadir línea'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (int i = 0; i < draftLines.length; i++) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: draftLines[i].ctrl,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  isDense: true,
                                  labelText: 'Línea ${i + 1}',
                                  hintText: 'Ej. Armado de varilla',
                                ),
                              ),
                            ),
                            if (draftLines.length > 1)
                              IconButton(
                                tooltip: 'Quitar línea',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  final removed = draftLines.removeAt(i);
                                  removed.ctrl.dispose();
                                  setModalState(() {});
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppTheme.bsDanger,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: draftLines[i].deadline,
                                firstDate: DateTime.now()
                                    .subtract(const Duration(days: 3)),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 365)),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  draftLines[i] = (
                                    ctrl: draftLines[i].ctrl,
                                    deadline: DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                      18,
                                      0,
                                    ),
                                  );
                                });
                              }
                            },
                            icon: const Icon(Icons.event_outlined, size: 15),
                            label: Text(
                              'Fecha límite: ${DateFormat('dd MMM yyyy').format(draftLines[i].deadline)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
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

                          final nowTs = DateTime.now().millisecondsSinceEpoch;
                          final subtareas = <SubtareaAvanceModel>[];
                          for (int i = 0; i < draftLines.length; i++) {
                            final lineTitle = SecuritySanitizer.sanitizeText(
                              draftLines[i].ctrl.text,
                              maxLength: 140,
                            );
                            if (lineTitle.isNotEmpty) {
                              subtareas.add(
                                SubtareaAvanceModel(
                                  id: 'sub_${nowTs}_$i',
                                  titulo: lineTitle,
                                  fechaLimite: draftLines[i].deadline,
                                  estado: SubtareaAvanceModel.estadoPendiente,
                                ),
                              );
                            }
                          }
                          if (subtareas.isEmpty) {
                            subtareas.add(
                              SubtareaAvanceModel(
                                id: 'sub_${nowTs}_0',
                                titulo: cleanTitle,
                                fechaLimite: draftLines.first.deadline,
                                estado: SubtareaAvanceModel.estadoPendiente,
                              ),
                            );
                          }

                          setModalState(() => saving = true);
                          await provider.crearAvanceObra(
                            AvanceObraModel(
                              id: '',
                              obraId: activeObra.id,
                              titulo: cleanTitle,
                              fasePlaneacion: fase,
                              periodo: 'Semanal',
                              porcentajeReal: 0,
                              porcentajePlaneado: 100,
                              descripcion: SecuritySanitizer.sanitizeText(
                                descCtrl.text,
                                maxLength: 1000,
                              ),
                              reportadoPor: 'Administrador',
                              estado: AvanceObraModel.estadoPendiente,
                              fecha: DateTime.now(),
                              fechaLimite: subtareas
                                  .map((s) => s.fechaLimite)
                                  .reduce((a, b) => a.isAfter(b) ? a : b),
                              subtareas: subtareas,
                            ),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Guardando…' : 'Crear tarea (inicia en 0%)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    tituloCtrl.dispose();
    descCtrl.dispose();
    for (final d in draftLines) {
      d.ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final obras = provider.obras;
    final targetObraId = _selectedObraId ?? provider.activeObra.id;
    final currentObra = obras.firstWhere(
      (o) => o.id == targetObraId,
      orElse: () => obras.isNotEmpty ? obras.first : provider.activeObra,
    );
    _syncDraftWithObra(currentObra);

    final allMetas = provider.avancesObra
        .where((a) => a.obraId == currentObra.id)
        .toList();
    final enCursoMetas =
        allMetas.where((a) => a.estadoCalculado == 'en_curso').toList();
    final pendientesMetas =
        allMetas.where((a) => a.estadoCalculado == 'pendiente').toList();
    final completadasMetas =
        allMetas.where((a) => a.estadoCalculado == 'completado').toList();
    final faltantesCount = enCursoMetas.length + pendientesMetas.length;
    final avgProgress = allMetas.isEmpty
        ? 0.0
        : (allMetas.fold<double>(0, (acc, m) => acc + m.porcentajeCalculado) /
                allMetas.length)
            .clamp(0.0, 100.0);

    final visibleMetas = switch (_metaTab) {
      1 => pendientesMetas,
      2 => enCursoMetas,
      3 => completadasMetas,
      _ => allMetas,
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
      for (final a in allMetas) ...[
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
        for (final s in a.subtareas)
          if (s.evidenciaFotoBase64 != null &&
              s.evidenciaFotoBase64!.isNotEmpty)
            (
              id: 'sub_${a.id}_${s.id}',
              base64: s.evidenciaFotoBase64!,
              title: s.titulo,
              author: s.enviadoPor ?? 'Supervisor',
              isAdmin: false,
              fecha: s.fechaEvidencia ?? a.fecha,
            ),
      ],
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
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.bsDark,
                            foregroundColor: AppTheme.inkOnDark,
                            minimumSize: const Size(0, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () =>
                              _openNewAvanceSheet(context, currentObra),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'Nueva tarea',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            side: BorderSide(color: AppTheme.bsAccent),
                            foregroundColor: AppTheme.bsAccent,
                          ),
                          onPressed: () => showObraChatSheet(
                            context: context,
                            obra: currentObra,
                            isAdmin: true,
                            onOpenPhoto: _openPhotoLightbox,
                          ),
                          icon: const Icon(Icons.forum_outlined, size: 17),
                          label: Text(
                            mensajes.isEmpty
                                ? 'Chat'
                                : 'Chat (${mensajes.length})',
                            style: const TextStyle(
                              fontSize: 13,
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

            const SizedBox(height: 14),

            // 2. TABLERO DE TAREAS (COLAPSADAS POR DEFAULT)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _metaFilterChip(
                    index: 0,
                    label: 'Todas',
                    count: allMetas.length,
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
                    label: 'En curso',
                    count: enCursoMetas.length,
                    accent: AppTheme.bsAccent,
                  ),
                  const SizedBox(width: 8),
                  _metaFilterChip(
                    index: 3,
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
                            ? 'Sin tareas configuradas en ${currentObra.nombre}. Crea una tarea con sus líneas de validación.'
                            : _metaTab == 1
                                ? 'Sin tareas pendientes.'
                                : _metaTab == 2
                                    ? 'Sin tareas en curso.'
                                    : 'Aún no hay tareas completadas.',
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
                          if (i > 0) const SizedBox(height: 8),
                          ObraMetaCollapsibleCard(
                            key: ValueKey(visibleMetas[i].id),
                            meta: visibleMetas[i],
                            isAdmin: true,
                            onDeleteMeta: () =>
                                provider.eliminarAvanceObra(visibleMetas[i].id),
                            onOpenPhoto: _openPhotoLightbox,
                          ),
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

            // 4. GEOCERCA Y HORARIO DE CHECK-IN/OUT (EDITABLE POR ADMIN)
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
              color: selected ? Colors.white : AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: 0.22)
                  : AppTheme.wellBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: AppType.captionStrong.copyWith(
                fontSize: 11,
                color: selected ? Colors.white : AppTheme.textSecondary,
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
}
