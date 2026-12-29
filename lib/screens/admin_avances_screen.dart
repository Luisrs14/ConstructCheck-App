import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/avance_obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/quick_photo_sheet.dart';

/// Módulo D: Avances de Obra, Metas estilo Sprint y Chat/Fotos con Supervisor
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

  String _periodoFiltro = 'Todos';

  Future<void> _openObraChatSheet(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;
    String selectedObraId =
        obras.isNotEmpty ? obras.first.id : provider.activeObra.id;
    final msgCtrl = TextEditingController();
    bool sending = false;
    final fmt = DateFormat('dd MMM · HH:mm');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final liveProvider = ctx.watch<AppProvider>();
          final mensajes = liveProvider.mensajesObra
              .where((m) => m.obraId == selectedObraId)
              .toList();
          final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;

          Future<void> sendMsg({String? fotoBase64}) async {
            if (sending) return;
            final text = msgCtrl.text.trim();
            if (text.isEmpty && (fotoBase64 == null || fotoBase64.isEmpty)) {
              return;
            }
            setSheetState(() => sending = true);
            try {
              await liveProvider.enviarMensajeObra(
                obraId: selectedObraId,
                texto: text.isNotEmpty
                    ? text
                    : (fotoBase64 != null ? 'Fotografía enviada por Admin' : ''),
                fotoBase64: fotoBase64,
                autorRolOverride: 'ADMIN',
              );
              msgCtrl.clear();
              HapticFeedback.lightImpact();
            } catch (e) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    backgroundColor: AppTheme.bsDanger,
                    content: Text('No se pudo enviar: $e'),
                  ),
                );
              }
            } finally {
              if (ctx.mounted) setSheetState(() => sending = false);
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, bottomInset + 16),
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.forum_outlined,
                          size: 20, color: AppTheme.bsAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chat y fotos con Supervisor',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  if (obras.length > 1) ...[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedObraId,
                      decoration: const InputDecoration(
                        labelText: 'Obra',
                        isDense: true,
                      ),
                      items: obras
                          .map((o) => DropdownMenuItem(
                                value: o.id,
                                child: Text(o.nombre),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => selectedObraId = v);
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: mensajes.isEmpty
                        ? Center(
                            child: Text(
                              'Sin mensajes aún en esta obra. Envía una instrucción o foto al Supervisor.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: mensajes.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final m = mensajes[idx];
                              final isMine = m.isAdmin;
                              return Align(
                                alignment: isMine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 280),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMine
                                          ? AppTheme.bsDark
                                          : AppTheme.wellBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: isMine
                                          ? null
                                          : Border.all(
                                              color: AppTheme.borderSubtle,
                                            ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isMine
                                              ? 'Administrador'
                                              : 'Supervisor',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: isMine
                                                ? AppTheme.inkOnDark
                                                    .withValues(alpha: 0.78)
                                                : AppTheme.bsAccent,
                                          ),
                                        ),
                                        if (m.hasPhoto) ...[
                                          const SizedBox(height: 6),
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            child: Image.memory(
                                              base64Decode(m.fotoBase64!),
                                              width: 220,
                                              height: 125,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  const SizedBox.shrink(),
                                            ),
                                          ),
                                        ],
                                        if (m.texto.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            m.texto,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: isMine
                                                  ? AppTheme.inkOnDark
                                                  : AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            fmt.format(m.fecha),
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isMine
                                                  ? AppTheme.inkOnDark
                                                      .withValues(alpha: 0.68)
                                                  : AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Enviar fotografía',
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.wellBg,
                          foregroundColor: AppTheme.bsAccent,
                        ),
                        onPressed: sending
                            ? null
                            : () async {
                                FocusManager.instance.primaryFocus?.unfocus();
                                final photo =
                                    await showModalBottomSheet<String?>(
                                  context: ctx,
                                  isScrollControlled: true,
                                  builder: (_) => const QuickPhotoSheet(
                                    title: 'Enviar foto al Supervisor',
                                    preferBackCamera: true,
                                  ),
                                );
                                if (photo != null && photo.isNotEmpty) {
                                  await sendMsg(fotoBase64: photo);
                                }
                              },
                        icon: const Icon(Icons.camera_alt_outlined, size: 19),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => sendMsg(),
                          decoration: InputDecoration(
                            hintText: 'Escribir al Supervisor...',
                            isDense: true,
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
                        onPressed: sending ? null : () => sendMsg(),
                        icon: const Icon(Icons.send_rounded, size: 18),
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

    msgCtrl.dispose();
  }

  Future<void> _openNewAvanceSheet(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;

    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    String obraId = obras.isNotEmpty ? obras.first.id : provider.activeObra.id;
    String fase = _fases.first;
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
                  'Registrar meta / avance de obra',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: obraId,
                  decoration: const InputDecoration(labelText: 'Obra'),
                  items: obras
                      .map((o) =>
                          DropdownMenuItem(value: o.id, child: Text(o.nombre)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => obraId = v);
                  },
                ),
                const SizedBox(height: 10),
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
                  decoration: const InputDecoration(
                    labelText: 'Título de la meta / avance',
                    hintText: 'Ej. Colado de losa nivel 2 completado',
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
                    labelText: 'Descripción de lo trabajado',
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
                        ? 'Subir captura fotográfica'
                        : 'Captura lista (toca para cambiar)',
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (tituloCtrl.text.trim().isEmpty) return;
                          setModalState(() => saving = true);
                          await provider.crearAvanceObra(
                            AvanceObraModel(
                              id: '',
                              obraId: obraId,
                              titulo: tituloCtrl.text.trim(),
                              fasePlaneacion: fase,
                              periodo: periodo,
                              porcentajeReal: pctReal,
                              porcentajePlaneado: pctPlaneado,
                              descripcion: descCtrl.text.trim(),
                              reportadoPor: provider.currentIdentity,
                              fotoBase64: fotoBase64,
                              estado: estado,
                              fecha: DateTime.now(),
                            ),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child:
                      Text(saving ? 'Guardando…' : 'Guardar reporte de avance'),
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
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
    final list = _periodoFiltro == 'Todos'
        ? provider.avancesObra
        : provider.avancesObra
            .where((a) => a.periodo == _periodoFiltro)
            .toList();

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
          'Avances y Planeación',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Chat y fotos con Supervisor',
            icon: const Icon(Icons.forum_outlined),
            onPressed: () => _openObraChatSheet(context),
          ),
          IconButton(
            tooltip: 'Registrar avance',
            icon: const Icon(Icons.add_a_photo_outlined),
            onPressed: () => _openNewAvanceSheet(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Todos', ..._periodos].map((p) {
                  final selected = _periodoFiltro == p;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(p),
                      selected: selected,
                      onSelected: (_) => setState(() => _periodoFiltro = p),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sin reportes de avance en este periodo.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _openNewAvanceSheet(context),
                            icon:
                                const Icon(Icons.add_a_photo_outlined, size: 18),
                            label: const Text('Subir primera captura de avance'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final a = list[index];
                      final obra = provider.getObraById(a.obraId);
                      final onTrack = a.porcentajeReal >= a.porcentajePlaneado;
                      final estadoLabel = a.estado == 'completado'
                          ? 'Completada'
                          : a.estado == 'en_curso'
                              ? 'En curso'
                              : 'Pendiente';

                      return BsCard(
                        bodyPadding: const EdgeInsets.all(14),
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (a.fotoBase64 != null &&
                                a.fotoBase64!.isNotEmpty) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.memory(
                                  base64Decode(a.fotoBase64!),
                                  width: double.infinity,
                                  height: 165,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Text(
                              a.titulo,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${obra?.nombre ?? a.obraId}, ${dateFmt.format(a.fecha)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                BsBadge(
                                  text: estadoLabel,
                                  variant: a.estado == 'completado'
                                      ? BsVariant.success
                                      : a.estado == 'en_curso'
                                          ? BsVariant.info
                                          : BsVariant.warning,
                                ),
                                BsBadge(
                                  text: a.fasePlaneacion,
                                  variant: BsVariant.info,
                                ),
                                BsBadge(
                                  text: a.periodo,
                                  variant: BsVariant.secondary,
                                ),
                                BsBadge(
                                  text:
                                      'Real ${a.porcentajeReal.round()}% vs Plan ${a.porcentajePlaneado.round()}%',
                                  variant: onTrack
                                      ? BsVariant.success
                                      : BsVariant.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (a.porcentajeReal / 100).clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: AppTheme.wellBg,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  onTrack
                                      ? AppTheme.bsAccent
                                      : AppTheme.bsWarning,
                                ),
                              ),
                            ),
                            if (a.descripcion.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                a.descripcion,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
