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
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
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
