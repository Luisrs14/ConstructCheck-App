import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/gasto_ticket_model.dart';
import '../models/user_role.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/bootstrap_components.dart';
import '../widgets/quick_photo_sheet.dart';

/// Módulo C: Gastos y Tickets de Compra (facturación y reembolsos)
/// - `isAdminView == false`: flujo rápido para personal autorizado (comisión/supervisor)
/// - `isAdminView == true`: bandeja del Admin para aprobar, reembolsar o rechazar
class GastosTicketsScreen extends StatefulWidget {
  final bool isAdminView;

  const GastosTicketsScreen({super.key, required this.isAdminView});

  @override
  State<GastosTicketsScreen> createState() => _GastosTicketsScreenState();
}

class _GastosTicketsScreenState extends State<GastosTicketsScreen> {
  static const _categorias = [
    'Material',
    'Combustible',
    'Refacción',
    'Herramienta',
    'Viáticos',
    'Seguridad EPP',
  ];

  bool _seeding = false;

  bool _canSubmitGasto(AppProvider provider) {
    if (widget.isAdminView) return true;
    if (provider.currentRole == UserRole.admin ||
        provider.currentRole == UserRole.supervisor) {
      return true;
    }
    return provider.empleadosAutorizadosGastos.isNotEmpty;
  }

  Future<void> _cargarDemo() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      final count = await context.read<AppProvider>().cargarGastosDemo();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.bsSuccess,
          content: Text(
            count > 0
                ? 'Se cargaron $count tickets de prueba con ilustraciones.'
                : 'Los 7 tickets de prueba ya estaban cargados.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.bsDanger,
            content: Text('No se pudieron cargar los tickets: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _openNewTicketSheet(BuildContext context) async {
    final provider = context.read<AppProvider>();
    if (!_canSubmitGasto(provider)) return;

    final authorized = provider.empleadosAutorizadosGastos;
    final obras = provider.obras;
    final bool includeSupervisorOption =
        provider.currentRole == UserRole.supervisor || widget.isAdminView;

    final List<({String id, String label})> submitterOpts = [
      if (widget.isAdminView) (id: 'admin', label: 'Administración'),
      if (includeSupervisorOption) (id: 'supervisor', label: 'Supervisor de Obra'),
      ...authorized.map((e) => (id: e.id, label: '${e.nombre} (Comisión)')),
    ];

    if (submitterOpts.isEmpty) return;

    final conceptoCtrl = TextEditingController();
    final montoCtrl = TextEditingController();
    final rfcCtrl = TextEditingController();

    String selectedSubmitterId = submitterOpts.first.id;
    String selectedObraId =
        obras.isNotEmpty ? obras.first.id : provider.activeObra.id;
    String categoria = _categorias.first;
    bool requiereFactura = false;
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
                  'Subir ticket de compra / gasto',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedSubmitterId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Personal autorizado',
                  ),
                  items: submitterOpts
                      .map(
                        (opt) => DropdownMenuItem(
                          value: opt.id,
                          child: Text(opt.label, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() => selectedSubmitterId = v);
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedObraId,
                  decoration: const InputDecoration(labelText: 'Obra'),
                  items: obras
                      .map((o) => DropdownMenuItem(value: o.id, child: Text(o.nombre)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedObraId = v);
                  },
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
                      child: TextField(
                        controller: montoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Monto (MXN)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: conceptoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Concepto de compra',
                    hintText: 'Ej. 20 bultos de cemento o gasolina Hilux',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Requiere facturación',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  value: requiereFactura,
                  activeTrackColor: AppTheme.bsAccent,
                  onChanged: (v) => setModalState(() => requiereFactura = v),
                ),
                if (requiereFactura) ...[
                  TextField(
                    controller: rfcCtrl,
                    decoration: const InputDecoration(
                      labelText: 'RFC / Datos fiscales (opcional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    final captured = await showModalBottomSheet<String?>(
                      context: ctx,
                      isScrollControlled: true,
                      builder: (_) => const QuickPhotoSheet(
                        title: 'Foto del ticket de compra',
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
                        ? 'Tomar foto del ticket'
                        : 'Foto capturada (toca para cambiar)',
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final monto = double.tryParse(montoCtrl.text.trim()) ?? 0;
                          if (conceptoCtrl.text.trim().isEmpty || monto <= 0) return;
                          setModalState(() => saving = true);
                          final emp = provider.getEmpleadoById(selectedSubmitterId);
                          final nombre = emp?.nombre ??
                              (selectedSubmitterId == 'supervisor'
                                  ? 'Supervisor de Obra'
                                  : 'Administración');
                          await provider.crearGastoTicket(
                            GastoTicketModel(
                              id: '',
                              empleadoId: selectedSubmitterId,
                              empleadoNombre: nombre,
                              obraId: selectedObraId,
                              concepto: conceptoCtrl.text.trim(),
                              categoria: categoria,
                              monto: monto,
                              requiereFactura: requiereFactura,
                              rfcFactura: rfcCtrl.text.trim().isEmpty
                                  ? null
                                  : rfcCtrl.text.trim(),
                              fotoTicketBase64: fotoBase64,
                              fecha: DateTime.now(),
                            ),
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                  child: Text(saving ? 'Enviando…' : 'Enviar ticket a Administración'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    conceptoCtrl.dispose();
    montoCtrl.dispose();
    rfcCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final tickets = provider.gastosTickets;
    final dateFmt = DateFormat('dd/MM/yy HH:mm');
    final canAdd = _canSubmitGasto(provider);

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
          widget.isAdminView ? 'Gastos y Tickets' : 'Subir Ticket de Gasto',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          if (widget.isAdminView && tickets.length < 7)
            IconButton(
              tooltip: 'Cargar 7 tickets de prueba',
              icon: _seeding
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              onPressed: _seeding ? null : _cargarDemo,
            ),
          if (canAdd)
            IconButton(
              tooltip: 'Nuevo ticket de gasto',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _openNewTicketSheet(context),
            ),
        ],
      ),
      body: tickets.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      canAdd
                          ? 'No hay tickets de compra registrados aún.'
                          : 'Solo personal autorizado de comisión o Supervisor puede registrar gastos.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    if (widget.isAdminView) ...[
                      ElevatedButton.icon(
                        onPressed: _seeding ? null : _cargarDemo,
                        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: Text(
                          _seeding
                              ? 'Cargando tickets…'
                              : 'Cargar 7 tickets de prueba',
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (canAdd)
                      OutlinedButton.icon(
                        onPressed: () => _openNewTicketSheet(context),
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: const Text('Nuevo ticket'),
                      ),
                  ],
                ),
              ),
            )
          : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: tickets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final g = tickets[index];
                      final obra = provider.getObraById(g.obraId);
                      final badgeVar = switch (g.estado) {
                        'Reembolsado' || 'Aprobado' => BsVariant.success,
                        'Rechazado' => BsVariant.danger,
                        _ => BsVariant.warning,
                      };

                      return BsCard(
                        bodyPadding: const EdgeInsets.all(14),
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (g.fotoTicketBase64 != null &&
                                    g.fotoTicketBase64!.isNotEmpty) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.memory(
                                      base64Decode(g.fotoTicketBase64!),
                                      width: 52,
                                      height: 52,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.concepto,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${g.empleadoNombre}, ${obra?.nombre ?? g.obraId}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        dateFmt.format(g.fecha),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '\$${g.monto.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                BsBadge(text: g.estado, variant: badgeVar),
                                BsBadge(
                                  text: g.categoria,
                                  variant: BsVariant.secondary,
                                ),
                                if (g.requiereFactura)
                                  const BsBadge(
                                    text: 'Requiere factura',
                                    variant: BsVariant.info,
                                  ),
                              ],
                            ),
                            if (widget.isAdminView && g.estado == 'Pendiente') ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => provider.resolverGastoTicket(
                                        ticketId: g.id,
                                        estado: 'Rechazado',
                                      ),
                                      child: const Text('Rechazar'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => provider.resolverGastoTicket(
                                        ticketId: g.id,
                                        estado: 'Reembolsado',
                                      ),
                                      child: const Text('Aprobar'),
                                    ),
                                  ),
                                ],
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
