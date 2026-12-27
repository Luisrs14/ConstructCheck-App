import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/activo_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';

/// Módulo B: Activos y Maquinaria (camionetas, maquinaria, kilometraje, fallas, refacciones)
class AdminActivosScreen extends StatefulWidget {
  const AdminActivosScreen({super.key});

  @override
  State<AdminActivosScreen> createState() => _AdminActivosScreenState();
}

class _AdminActivosScreenState extends State<AdminActivosScreen> {
  static const _categorias = ['Camioneta', 'Maquinaria', 'Herramienta'];
  static const _estados = ['Operativo', 'En Mantenimiento', 'Con Falla'];

  Future<void> _openActivoEditor(BuildContext context, {ActivoModel? existing}) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;
    final empleados = provider.empleados;

    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final placasCtrl = TextEditingController(text: existing?.placasSerie ?? '');
    final kmCtrl = TextEditingController(
      text: existing != null ? existing.kilometrajeActual.toStringAsFixed(0) : '0',
    );
    final fallasCtrl = TextEditingController(text: existing?.fallasActuales ?? '');
    final refaccionesCtrl = TextEditingController(
      text: existing?.refaccionesPendientes ?? '',
    );

    String categoria = existing?.categoria ?? _categorias.first;
    String estado = existing?.estado ?? _estados.first;
    String obraId = existing?.obraId ??
        (obras.isNotEmpty ? obras.first.id : provider.activeObra.id);
    String? respId = existing?.responsableId;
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
                  existing == null ? 'Nuevo activo / unidad' : 'Editar ${existing.nombre}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre o modelo',
                    hintText: 'Ej. Toyota Hilux 2024 o Retroexcavadora CAT',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: categoria,
                        decoration: const InputDecoration(labelText: 'Categoría'),
                        items: _categorias
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => categoria = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: estado,
                        decoration: const InputDecoration(labelText: 'Estado'),
                        items: _estados
                            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => estado = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: placasCtrl,
                        decoration: const InputDecoration(labelText: 'Placas / Serie'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: kmCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Km / Horas'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: obraId,
                  decoration: const InputDecoration(labelText: 'Obra asignada'),
                  items: obras
                      .map((o) => DropdownMenuItem(value: o.id, child: Text(o.nombre)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => obraId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: empleados.any((e) => e.id == respId) ? respId : null,
                  decoration: const InputDecoration(labelText: 'Responsable asignado'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin asignar'),
                    ),
                    ...empleados.map(
                      (e) => DropdownMenuItem<String?>(
                        value: e.id,
                        child: Text(e.nombre),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => respId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fallasCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Fallas reportadas',
                    hintText: 'Ej. Ruido en balatas delanteras',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refaccionesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Refacciones requeridas',
                    hintText: 'Ej. Filtro hidráulico y juego de balatas',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (nombreCtrl.text.trim().isEmpty) return;
                          setModalState(() => saving = true);
                          final resp = respId == null
                              ? null
                              : provider.getEmpleadoById(respId!);
                          final km = double.tryParse(kmCtrl.text.trim()) ?? 0;
                          final nuevo = ActivoModel(
                            id: existing?.id ?? '',
                            nombre: nombreCtrl.text.trim(),
                            categoria: categoria,
                            placasSerie: placasCtrl.text.trim(),
                            obraId: obraId,
                            responsableId: resp?.id,
                            responsableNombre: resp?.nombre,
                            kilometrajeActual: km,
                            estado: estado,
                            fallasActuales: fallasCtrl.text.trim(),
                            refaccionesPendientes: refaccionesCtrl.text.trim(),
                            historial: existing?.historial ?? const [],
                            actualizadoEn: DateTime.now(),
                          );
                          await provider.guardarActivo(nuevo);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Guardando…' : 'Guardar activo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    nombreCtrl.dispose();
    placasCtrl.dispose();
    kmCtrl.dispose();
    fallasCtrl.dispose();
    refaccionesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final activos = provider.activos;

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
          'Activos y Maquinaria',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Registrar activo',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _openActivoEditor(context),
          ),
        ],
      ),
      body: activos.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      size: 46,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Sin activos registrados aún.',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Registra camionetas, maquinaria y equipo para controlar kilometraje, fallas y refacciones.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => _openActivoEditor(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Registrar primer activo'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: activos.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final a = activos[index];
                final obra = provider.getObraById(a.obraId);
                final statusVariant = a.estado == 'Operativo'
                    ? BsVariant.success
                    : a.estado == 'En Mantenimiento'
                        ? BsVariant.warning
                        : BsVariant.danger;

                return BsCard(
                  bodyPadding: const EdgeInsets.all(14),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.nombre,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${a.categoria}, ${a.placasSerie.isEmpty ? 'Sin serie' : a.placasSerie}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          BsBadge(text: a.estado, variant: statusVariant),
                          IconButton(
                            tooltip: 'Editar activo',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _openActivoEditor(context, existing: a),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          BsBadge(
                            text: '${a.kilometrajeActual.toStringAsFixed(0)} km/hrs',
                            variant: BsVariant.secondary,
                          ),
                          BsBadge(
                            text: obra?.nombre ?? a.obraId,
                            variant: BsVariant.info,
                          ),
                          if ((a.responsableNombre ?? '').isNotEmpty)
                            BsBadge(
                              text: a.responsableNombre!,
                              variant: BsVariant.secondary,
                            ),
                        ],
                      ),
                      if ((a.fallasActuales ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Falla: ${a.fallasActuales}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.bsDangerText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if ((a.refaccionesPendientes ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Refacciones: ${a.refaccionesPendientes}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
}
