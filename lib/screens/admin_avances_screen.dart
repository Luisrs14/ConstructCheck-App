import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/avance_obra_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/quick_photo_sheet.dart';

/// Módulo D: Avances de Obra, Planeación y Capturas Fotográficas (Día / Semana / Mes)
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

  Future<void> _openNewAvanceSheet(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;

    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    String obraId = obras.isNotEmpty ? obras.first.id : provider.activeObra.id;
    String fase = _fases.first;
    String periodo = _periodos.first;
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
                const Text(
                  'Registrar avance y captura de obra',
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
                      .map((o) => DropdownMenuItem(value: o.id, child: Text(o.nombre)))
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
                        decoration: const InputDecoration(labelText: 'Fase planeación'),
                        items: _fases
                            .map((f) => DropdownMenuItem(value: f, child: Text(f)))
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
                            .map((p) => DropdownMenuItem(value: p, child: Text(p)))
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
                    labelText: 'Título del avance',
                    hintText: 'Ej. Colado de losa nivel 2 completado',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Avance físico real: ${pctReal.round()}% (Planeado: ${pctPlaneado.round()}%)',
                  style: const TextStyle(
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
                  onChanged: (v) => setModalState(() => pctReal = v),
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
                              fecha: DateTime.now(),
                            ),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Guardando…' : 'Guardar reporte de avance'),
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
        shape: const Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Avances y Planeación',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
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
                          const Text(
                            'Sin reportes de avance en este periodo.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _openNewAvanceSheet(context),
                            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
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
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Text(
                              a.titulo,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${obra?.nombre ?? a.obraId}, ${dateFmt.format(a.fecha)}',
                              style: const TextStyle(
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
                                  variant:
                                      onTrack ? BsVariant.success : BsVariant.warning,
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
                                  onTrack ? AppTheme.bsAccent : AppTheme.bsWarning,
                                ),
                              ),
                            ),
                            if (a.descripcion.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                a.descripcion,
                                style: const TextStyle(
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
