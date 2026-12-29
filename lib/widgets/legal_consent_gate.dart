import 'dart:ui' show ImageFilter;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/legal_texts_mx.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'bootstrap_components.dart';
import 'smooth_segmented_control.dart';

/// Mandatory first-use legal & biometric consent modal (LFPDPPP Mexico).
/// - Both checkboxes start UNCHECKED by default.
/// - Blocks camera / check-in until explicitly accepted.
/// - Persists server UTC timestamp + version in Firestore (`legal_consents`) and local cache.
Future<bool> ensureMandatoryLegalConsent(
  BuildContext context, {
  String? empleadoId,
}) async {
  final provider = context.read<AppProvider>();
  if (provider.hasAcceptedCurrentLegalConsent) return true;

  bool acceptedPrivacyTerms = false;
  bool acceptedBiometric = false;
  bool saving = false;
  String? errorMsg;

  final granted = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    barrierLabel: 'Consentimiento legal y biométrico',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => PopScope(
      canPop: false,
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          final canContinue = acceptedPrivacyTerms && acceptedBiometric && !saving;

          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: const SizedBox.expand(),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Material(
                    color: AppTheme.cardBg,
                    elevation: 20,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: AppTheme.borderSubtle),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 460,
                        maxHeight: 620,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppTheme.bsAccent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.verified_user_outlined,
                                    color: AppTheme.bsAccent,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Privacidad y Consentimiento Biométrico',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'LFPDPPP México · Versión ${LegalTextsMx.currentPolicyVersion}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Antes de habilitar la cámara o registrar tu asistencia, revisa y acepta expresamente el tratamiento de tus datos conforme a la legislación mexicana:',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _showLegalTextSheet(
                                      ctx,
                                      title: LegalTextsMx.privacyNoticeTitle,
                                      body: LegalTextsMx.privacyNoticeBody,
                                    ),
                                    icon: const Icon(
                                      Icons.privacy_tip_outlined,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'Aviso de Privacidad',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _showLegalTextSheet(
                                      ctx,
                                      title: LegalTextsMx.termsTitle,
                                      body: LegalTextsMx.termsBody,
                                    ),
                                    icon: const Icon(
                                      Icons.description_outlined,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'Términos de Uso',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderSubtle),
                              ),
                              child: Column(
                                children: [
                                  CheckboxListTile(
                                    value: acceptedPrivacyTerms,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    onChanged: saving
                                        ? null
                                        : (v) => setModalState(
                                              () => acceptedPrivacyTerms =
                                                  v ?? false,
                                            ),
                                    title: Text(
                                      'He leído y acepto el Aviso de Privacidad Integral y los Términos y Condiciones de Uso.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Divider(
                                    height: 1,
                                    color: AppTheme.borderSubtle,
                                  ),
                                  CheckboxListTile(
                                    value: acceptedBiometric,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    onChanged: saving
                                        ? null
                                        : (v) => setModalState(
                                              () =>
                                                  acceptedBiometric = v ?? false,
                                            ),
                                    title: Text(
                                      'Otorgo mi consentimiento expreso para el tratamiento de mis datos biométricos faciales 3D y geolocalización puntual para validar mi asistencia laboral.',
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
                            if (errorMsg != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                errorMsg!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.bsDanger,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: saving
                                        ? null
                                        : () => Navigator.of(ctx).pop(false),
                                    child: const Text('Cancelar'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.bsAccent,
                                      foregroundColor: AppTheme.bsAccentInk,
                                    ),
                                    onPressed: canContinue
                                        ? () async {
                                            setModalState(() {
                                              saving = true;
                                              errorMsg = null;
                                            });
                                            try {
                                              await provider.recordLegalConsent(
                                                empleadoId: empleadoId,
                                              );
                                              if (ctx.mounted) {
                                                Navigator.of(ctx).pop(true);
                                              }
                                            } catch (e) {
                                              if (ctx.mounted) {
                                                setModalState(() {
                                                  saving = false;
                                                  errorMsg =
                                                      'No se pudo registrar el consentimiento: $e';
                                                });
                                              }
                                            }
                                          }
                                        : null,
                                    child: saving
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text('Aceptar y continuar'),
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
            ],
          );
        },
      ),
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  return granted == true;
}

Future<void> _showLegalTextSheet(
  BuildContext context, {
  required String title,
  required String body,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: SelectableText(
                  body,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Google Play mandatory self-service account & personal data deletion dialog.
Future<void> showDeleteAccountDialog(BuildContext context) async {
  final provider = context.read<AppProvider>();
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final confirmCtrl = TextEditingController();
  bool deleting = false;
  String? err;

  await showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Eliminar cuenta',
    barrierColor: Colors.black.withValues(alpha: 0.58),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final canDelete =
            confirmCtrl.text.trim().toUpperCase() == 'ELIMINAR' && !deleting;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const SizedBox.expand(),
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  24,
                  16,
                  24 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Material(
                  color: AppTheme.cardBg,
                  elevation: 18,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: AppTheme.borderSubtle),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.delete_forever_rounded,
                                color: AppTheme.bsDanger,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Eliminar mi cuenta y datos',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Esta acción eliminará tu cuenta de acceso, anonimizará tus datos personales asociados y borrará las preferencias y consentimientos locales en este dispositivo. No se puede deshacer.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: confirmCtrl,
                            enabled: !deleting,
                            onChanged: (_) => setModalState(() => err = null),
                            decoration: const InputDecoration(
                              labelText: 'Escribe ELIMINAR para confirmar',
                              hintText: 'ELIMINAR',
                            ),
                          ),
                          if (err != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              err!,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.bsDanger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: deleting
                                      ? null
                                      : () => Navigator.of(ctx).pop(),
                                  child: const Text('Cancelar'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.bsDanger,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: canDelete
                                      ? () async {
                                          setModalState(() {
                                            deleting = true;
                                            err = null;
                                          });
                                          final res = await provider
                                              .deleteCurrentAccountAndData();
                                          if (!ctx.mounted) return;
                                          if (res.success) {
                                            Navigator.of(ctx).pop();
                                            messenger.showSnackBar(
                                              SnackBar(
                                                backgroundColor:
                                                    AppTheme.bsSuccess,
                                                content: Text(res.message),
                                              ),
                                            );
                                            router.go('/');
                                          } else {
                                            setModalState(() {
                                              deleting = false;
                                              err = res.message;
                                            });
                                          }
                                        }
                                      : null,
                                  child: deleting
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text('Eliminar'),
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
          ],
        );
      },
    ),
  );
  confirmCtrl.dispose();
}

/// Full-screen Legal, Privacy, License Status & Account Deletion screen (`/legal`).
/// Complies with Google Play Billing (ZERO external purchase links on Android).
class LegalComplianceScreen extends StatefulWidget {
  const LegalComplianceScreen({super.key});

  @override
  State<LegalComplianceScreen> createState() => _LegalComplianceScreenState();
}

class _LegalComplianceScreenState extends State<LegalComplianceScreen> {
  int _tab = 0; // 0 = Privacidad, 1 = Términos, 2 = Licencia y Cuenta

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final license = provider.companyLicense;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        foregroundColor: AppTheme.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text('Privacidad y Legal'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SmoothSegmentedControl(
              selectedIndex: _tab,
              onChanged: (idx) => setState(() => _tab = idx),
              items: const [
                SmoothSegmentItem(label: 'Privacidad'),
                SmoothSegmentItem(label: 'Términos'),
                SmoothSegmentItem(label: 'Cuenta'),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: _tab == 0
                  ? BsCard(
                      body: SelectableText(
                        LegalTextsMx.privacyNoticeBody,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    )
                  : _tab == 1
                      ? BsCard(
                          body: SelectableText(
                            LegalTextsMx.termsBody,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            BsCard(
                              header: Text(
                                'Licencia empresarial asignada',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              body: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        license.planLabel,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      BsBadge(
                                        text: license.isValidForOperations
                                            ? 'Activa'
                                            : 'Inactiva / Vencida',
                                        variant: license.isValidForOperations
                                            ? BsVariant.success
                                            : BsVariant.danger,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Empresa: ${license.nombre} (${license.companyId})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Colaboradores: ${provider.empleados.length} / ${license.maxEmployees}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Vigencia restante: ${license.daysRemaining} días',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'La administración de licencias empresariales se gestiona directamente por tu empresa contratante.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            BsCard(
                              header: Text(
                                'Consentimiento biométrico (LFPDPPP)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              body: Row(
                                children: [
                                  Icon(
                                    provider.hasAcceptedCurrentLegalConsent
                                        ? Icons.check_circle_rounded
                                        : Icons.pending_outlined,
                                    color: provider.hasAcceptedCurrentLegalConsent
                                        ? AppTheme.bsSuccess
                                        : AppTheme.bsWarning,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      provider.hasAcceptedCurrentLegalConsent
                                          ? 'Aceptado (versión ${LegalTextsMx.currentPolicyVersion})'
                                          : 'Pendiente de aceptación expresa',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            BsCard(
                              header: Text(
                                'Derechos ARCO y Eliminación de Cuenta',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.bsDanger,
                                ),
                              ),
                              body: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Puedes eliminar tu cuenta de acceso y anonimizar tus datos personales asociados en cualquier momento conforme a la LFPDPPP y las políticas de Google Play.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.bsDanger,
                                      side: BorderSide(
                                        color: AppTheme.bsDanger
                                            .withValues(alpha: 0.55),
                                      ),
                                    ),
                                    onPressed: () =>
                                        showDeleteAccountDialog(context),
                                    icon: const Icon(
                                      Icons.delete_forever_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Eliminar mi cuenta y datos',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
