import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

enum BsVariant { primary, success, warning, danger, info, dark, secondary }

/// Tactile press micro-interaction wrapper (inspired by Micro_Interacciones)
class TactileScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius? borderRadius;

  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.975,
    this.borderRadius,
  });

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null
          ? (_) {
              _setPressed(false);
              HapticFeedback.selectionClick();
              widget.onTap?.call();
            }
          : null,
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Refined 60-30-10 pill badge: muted neutral background with crisp status dot
/// so secondary badges never visually compete with the solid primary CTA.
class BsBadge extends StatelessWidget {
  final String text;
  final BsVariant variant;
  final bool pill;
  final IconData? icon;

  const BsBadge({
    super.key,
    required this.text,
    this.variant = BsVariant.secondary,
    this.pill = true,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, dotColor) = switch (variant) {
      BsVariant.primary => (
          AppTheme.bsAccentSoft,
          AppTheme.bsAccentSoftInk,
          AppTheme.bsInfoBorder,
          AppTheme.bsAccent,
        ),
      BsVariant.success => (
          AppTheme.bsSuccessSoft,
          AppTheme.bsSuccessText,
          AppTheme.bsSuccessBorder,
          AppTheme.bsSuccess,
        ),
      BsVariant.warning => (
          AppTheme.bsWarningSoft,
          AppTheme.bsWarningText,
          AppTheme.bsWarningBorder,
          AppTheme.bsWarning,
        ),
      BsVariant.danger => (
          AppTheme.bsDangerSoft,
          AppTheme.bsDangerText,
          AppTheme.bsDangerBorder,
          AppTheme.bsDanger,
        ),
      BsVariant.info => (
          AppTheme.bsInfoSoft,
          AppTheme.bsInfoText,
          AppTheme.bsInfoBorder,
          AppTheme.bsInfo,
        ),
      BsVariant.dark => (
          AppTheme.bsAccent,
          AppTheme.inkOnDark,
          AppTheme.bsAccent,
          null,
        ),
      BsVariant.secondary => (
          AppTheme.wellBg,
          AppTheme.textSecondary,
          AppTheme.borderSubtle,
          null,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: pill ? 10 : 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(pill ? 999 : 8),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ] else if (dotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean hairline alert banner on strict 8-point grid
class BsAlert extends StatelessWidget {
  final BsVariant variant;
  final String? title;
  final String message;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry? margin;

  const BsAlert({
    super.key,
    required this.variant,
    this.title,
    required this.message,
    this.icon,
    this.trailing,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (variant) {
      BsVariant.primary => (
          AppTheme.bsAccentSoft,
          AppTheme.bsInfoBorder,
          AppTheme.bsAccentSoftInk,
        ),
      BsVariant.success => (
          AppTheme.bsSuccessSoft,
          AppTheme.bsSuccessBorder,
          AppTheme.bsSuccessText,
        ),
      BsVariant.warning => (
          AppTheme.bsWarningSoft,
          AppTheme.bsWarningBorder,
          AppTheme.bsWarningText,
        ),
      BsVariant.danger => (
          AppTheme.bsDangerSoft,
          AppTheme.bsDangerBorder,
          AppTheme.bsDangerText,
        ),
      BsVariant.info => (
          AppTheme.bsInfoSoft,
          AppTheme.bsInfoBorder,
          AppTheme.bsInfoText,
        ),
      BsVariant.dark || BsVariant.secondary => (
          AppTheme.cardBg,
          AppTheme.borderSubtle,
          AppTheme.textPrimary,
        ),
    };

    return Container(
      margin: margin,
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.bsRadius),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: AppSpace.s8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: AppType.bodyStrong.copyWith(color: fg),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  message,
                  style: AppType.caption.copyWith(color: fg),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.s8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Crisp opaque card with 1px hairline border, 8pt padding rhythm, and zero drop shadow
class BsCard extends StatelessWidget {
  final Widget? header;
  final Widget body;
  final Widget? footer;
  final Color? topAccentColor;
  final EdgeInsetsGeometry bodyPadding;

  const BsCard({
    super.key,
    this.header,
    required this.body,
    this.footer,
    this.topAccentColor,
    this.bodyPadding = const EdgeInsets.all(AppSpace.s16),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
        side: BorderSide(color: AppTheme.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: AppTheme.cardHeaderBg,
                border: Border(
                  bottom: BorderSide(color: AppTheme.ruleHair, width: 1),
                ),
              ),
              child: header,
            ),
          Padding(
            padding: bodyPadding,
            child: body,
          ),
          if (footer != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: AppTheme.cardHeaderBg,
                border: Border(
                  top: BorderSide(color: AppTheme.ruleHair, width: 1),
                ),
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// Compact pill switcher between "Cosmic Light" and Hallmark "Dusk"
class ThemeTogglePill extends StatelessWidget {
  final bool isDusk;
  final VoidCallback onToggle;

  const ThemeTogglePill({
    super.key,
    required this.isDusk,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onToggle,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.glassSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.glassOuterBorder, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDusk ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
              size: 16,
              color: AppTheme.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              isDusk ? 'Dusk' : 'Cosmic Light',
              style: AppType.captionStrong,
            ),
          ],
        ),
      ),
    );
  }
}

/// Video 2 State #1 & #6: Actionable empty / no-search-results state
/// Always explains why it's empty and provides 1 clear next step (plus optional suggestion chips).
class BsEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final List<String> suggestions;
  final ValueChanged<String>? onSuggestionTap;

  const BsEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.suggestions = const [],
    this.onSuggestionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppTheme.wellBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Icon(icon, size: 26, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
            if (suggestions.isNotEmpty && onSuggestionTap != null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: suggestions
                    .map(
                      (chip) => ActionChip(
                        label: Text(
                          chip,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        backgroundColor: AppTheme.cardBg,
                        side: BorderSide(color: AppTheme.borderSubtle),
                        onPressed: () => onSuggestionTap!(chip),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Video 2 State #4: Non-blocking Offline Banner that keeps cached data visible
class BsOfflineBanner extends StatelessWidget {
  final int pendingCount;
  final VoidCallback? onRetry;

  const BsOfflineBanner({
    super.key,
    this.pendingCount = 0,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = pendingCount > 0
        ? 'Mostrando datos guardados · $pendingCount pendiente(s) de sincronizar'
        : 'Mostrando datos guardados localmente · Se sincronizará al volver la red';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: BsAlert(
        variant: BsVariant.warning,
        icon: Icons.wifi_off_rounded,
        title: 'Sin conexión a internet',
        message: subtitle,
        trailing: onRetry == null
            ? null
            : TextButton(
                onPressed: onRetry,
                child: const Text('Reintentar'),
              ),
      ),
    );
  }
}
