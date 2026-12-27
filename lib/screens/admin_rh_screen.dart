import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/empleado_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/quick_photo_sheet.dart';

/// Módulo A: Recursos Humanos (RH) — Expediente integral vinculado a `empleados`
class AdminRhScreen extends StatefulWidget {
  const AdminRhScreen({super.key});

  @override
  State<AdminRhScreen> createState() => _AdminRhScreenState();
}

class _AdminRhScreenState extends State<AdminRhScreen> {
  String _query = '';

  Future<void> _openRhEditor(BuildContext context, {EmpleadoModel? existing}) async {
    final provider = context.read<AppProvider>();
    final obras = provider.obras;

    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    final puestoCtrl = TextEditingController(text: existing?.puesto ?? '');
    final cuadrillaCtrl = TextEditingController(text: existing?.cuadrilla ?? '');
    final direccionCtrl = TextEditingController(text: existing?.direccion ?? '');
    final telefonoCtrl = TextEditingController(text: existing?.telefono ?? '');
    final jornadaCtrl = TextEditingController(
      text: existing?.jornada ?? 'Lunes a Sábado 08:00 a 17:00',
    );
    final imssCtrl = TextEditingController(text: existing?.numeroImss ?? '');
    final vacCtrl = TextEditingController(
      text: '${existing?.vacacionesDisponibles ?? 12}',
    );
    final permisosCtrl = TextEditingController(
      text: existing?.permisosResumen ?? '',
    );
    final emergNombreCtrl = TextEditingController(
      text: existing?.contactoEmergenciaNombre ?? '',
    );
    final emergTelCtrl = TextEditingController(
      text: existing?.contactoEmergenciaTelefono ?? '',
    );

    String selectedObraId = existing?.obraId ??
        (obras.isNotEmpty ? obras.first.id : provider.activeObra.id);
    String? fotoBase64 = existing?.fotoBase64;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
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
                      existing == null
                          ? 'Nuevo expediente RH'
                          : 'Expediente RH: ${existing.nombre}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Photo preview + capture
                    Row(
                      children: [
                        if (fotoBase64 != null && fotoBase64!.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              base64Decode(fotoBase64!),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.wellBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.person_outline_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final captured =
                                  await showModalBottomSheet<String?>(
                                context: ctx,
                                isScrollControlled: true,
                                builder: (_) => const QuickPhotoSheet(
                                  title: 'Foto de expediente RH',
                                  preferBackCamera: false,
                                ),
                              );
                              if (captured != null) {
                                setModalState(() => fotoBase64 = captured);
                              }
                            },
                            icon: const Icon(Icons.camera_alt_outlined, size: 18),
                            label: Text(
                              fotoBase64 == null ? 'Tomar foto' : 'Cambiar foto',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: nombreCtrl,
                      decoration: const InputDecoration(labelText: 'Nombre completo'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: puestoCtrl,
                            decoration: const InputDecoration(labelText: 'Puesto'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: cuadrillaCtrl,
                            decoration: const InputDecoration(labelText: 'Cuadrilla'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedObraId,
                      decoration: const InputDecoration(labelText: 'Obra asignada'),
                      items: obras
                          .map(
                            (o) => DropdownMenuItem(
                              value: o.id,
                              child: Text(o.nombre),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedObraId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: direccionCtrl,
                      decoration: const InputDecoration(labelText: 'Dirección completa'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: telefonoCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(labelText: 'Teléfono'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: imssCtrl,
                            decoration: const InputDecoration(labelText: 'Número IMSS'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: jornadaCtrl,
                            decoration: const InputDecoration(labelText: 'Jornada laboral'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: vacCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Vacaciones (días)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: permisosCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Permisos / incidencias RH',
                        hintText: 'Ej. Permiso médico 12/dic',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: emergNombreCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Contacto emergencia',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: emergTelCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Tel. emergencia',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (nombreCtrl.text.trim().isEmpty) return;
                              setModalState(() => saving = true);
                              final vac = int.tryParse(vacCtrl.text.trim()) ?? 12;
                              try {
                                if (existing == null) {
                                  final created = await provider.crearEmpleado(
                                    nombre: nombreCtrl.text.trim(),
                                    puesto: puestoCtrl.text.trim().isEmpty
                                        ? 'Operario'
                                        : puestoCtrl.text.trim(),
                                    cuadrilla: cuadrillaCtrl.text.trim().isEmpty
                                        ? 'General'
                                        : cuadrillaCtrl.text.trim(),
                                    obraId: selectedObraId,
                                    fotoBase64: fotoBase64,
                                  );
                                  await provider.actualizarEmpleado(
                                    created.copyWith(
                                      direccion: direccionCtrl.text.trim(),
                                      telefono: telefonoCtrl.text.trim(),
                                      jornada: jornadaCtrl.text.trim(),
                                      numeroImss: imssCtrl.text.trim(),
                                      vacacionesDisponibles: vac,
                                      permisosResumen: permisosCtrl.text.trim(),
                                      contactoEmergenciaNombre:
                                          emergNombreCtrl.text.trim(),
                                      contactoEmergenciaTelefono:
                                          emergTelCtrl.text.trim(),
                                    ),
                                  );
                                } else {
                                  await provider.actualizarEmpleado(
                                    existing.copyWith(
                                      nombre: nombreCtrl.text.trim(),
                                      puesto: puestoCtrl.text.trim(),
                                      cuadrilla: cuadrillaCtrl.text.trim(),
                                      obraId: selectedObraId,
                                      fotoBase64: fotoBase64,
                                      direccion: direccionCtrl.text.trim(),
                                      telefono: telefonoCtrl.text.trim(),
                                      jornada: jornadaCtrl.text.trim(),
                                      numeroImss: imssCtrl.text.trim(),
                                      vacacionesDisponibles: vac,
                                      permisosResumen: permisosCtrl.text.trim(),
                                      contactoEmergenciaNombre:
                                          emergNombreCtrl.text.trim(),
                                      contactoEmergenciaTelefono:
                                          emergTelCtrl.text.trim(),
                                    ),
                                  );
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              } finally {
                                if (ctx.mounted) setModalState(() => saving = false);
                              }
                            },
                      child: Text(saving ? 'Guardando…' : 'Guardar expediente RH'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nombreCtrl.dispose();
    puestoCtrl.dispose();
    cuadrillaCtrl.dispose();
    direccionCtrl.dispose();
    telefonoCtrl.dispose();
    jornadaCtrl.dispose();
    imssCtrl.dispose();
    vacCtrl.dispose();
    permisosCtrl.dispose();
    emergNombreCtrl.dispose();
    emergTelCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? provider.empleados
        : provider.empleados.where((e) {
            return e.nombre.toLowerCase().contains(q) ||
                e.puesto.toLowerCase().contains(q) ||
                (e.numeroImss ?? '').toLowerCase().contains(q);
          }).toList();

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
          'Recursos Humanos (RH)',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Agregar empleado RH',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => _openRhEditor(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre, puesto o IMSS…',
                prefixIcon: Icon(Icons.search_rounded, size: 19),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final emp = list[index];
                final obra = provider.getObraById(emp.obraId);
                return BsCard(
                  bodyPadding: const EdgeInsets.all(14),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (emp.fotoBase64 != null &&
                              emp.fotoBase64!.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                base64Decode(emp.fotoBase64!),
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                              ),
                            )
                          else
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.wellBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                emp.iniciales,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  emp.nombre,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${emp.puesto}, ${obra?.nombre ?? emp.obraId}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Editar expediente RH',
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            onPressed: () =>
                                _openRhEditor(context, existing: emp),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          BsBadge(
                            text: 'IMSS: ${(emp.numeroImss ?? '').isEmpty ? 'Pendiente' : emp.numeroImss}',
                            variant: (emp.numeroImss ?? '').isEmpty
                                ? BsVariant.warning
                                : BsVariant.success,
                          ),
                          BsBadge(
                            text: 'Vacaciones: ${emp.vacacionesDisponibles} d',
                            variant: BsVariant.info,
                          ),
                          if ((emp.jornada ?? '').isNotEmpty)
                            BsBadge(
                              text: emp.jornada!,
                              variant: BsVariant.secondary,
                            ),
                        ],
                      ),
                      if ((emp.direccion ?? '').isNotEmpty ||
                          (emp.contactoEmergenciaNombre ?? '').isNotEmpty ||
                          (emp.permisosResumen ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Divider(),
                        const SizedBox(height: 8),
                        if ((emp.direccion ?? '').isNotEmpty)
                          Text(
                            'Dirección: ${emp.direccion}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        if ((emp.contactoEmergenciaNombre ?? '').isNotEmpty)
                          Text(
                            'Emergencia: ${emp.contactoEmergenciaNombre} (${emp.contactoEmergenciaTelefono ?? ''})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        if ((emp.permisosResumen ?? '').isNotEmpty)
                          Text(
                            'Permisos: ${emp.permisosResumen}',
                            style: const TextStyle(
                              fontSize: 12,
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
