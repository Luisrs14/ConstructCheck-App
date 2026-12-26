import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

enum BsVariant { primary, success, warning, danger, info, dark, secondary }

/// Hallmark Formwork cast-edge status badge (high-contrast >= 4.5:1)
class BsBadge extends StatelessWidget {
  final String text;
  final BsVariant variant;
  final bool pill;
  final IconData? icon;

  const BsBadge({
    super.key,
    required this.text,
    this.variant = BsVariant.secondary,
    this.pill = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (variant) {
      BsVariant.primary => (
          AppTheme.bsPrimary,
          AppTheme.bsAccentInk,
          AppTheme.bsDark,
        ),
      BsVariant.success => (
          AppTheme.bsSuccessSoft,
          AppTheme.bsSuccessText,
          AppTheme.bsSuccessBorder,
        ),
      BsVariant.warning => (
          AppTheme.bsWarningSoft,
          AppTheme.bsWarningText,
          AppTheme.bsWarningBorder,
        ),
      BsVariant.danger => (
          AppTheme.bsDangerSoft,
          AppTheme.bsDangerText,
          AppTheme.bsDangerBorder,
        ),
      BsVariant.info => (
          AppTheme.bsInfoSoft,
          AppTheme.bsInfoText,
          AppTheme.bsInfoBorder,
        ),
      BsVariant.dark => (
          AppTheme.bsDark,
          AppTheme.inkOnDark,
          AppTheme.bsDark,
        ),
      BsVariant.secondary => (
          AppTheme.cardHeaderBg,
          AppTheme.textPrimary,
          AppTheme.borderSubtle,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hallmark Formwork cast-edge alert container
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
          AppTheme.bsPrimarySoft,
          AppTheme.bsPrimaryBorder,
          AppTheme.bsPrimaryText,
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
          AppTheme.bsDark,
          AppTheme.textPrimary,
        ),
    };

    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w500,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Hallmark Formwork cast concrete plate with hard offset shadow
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
    this.bodyPadding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        border: Border.all(color: AppTheme.bsDark, width: 2),
        boxShadow: AppTheme.bsShadowSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (topAccentColor != null)
            Container(height: 4, color: topAccentColor),
          if (header != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: AppTheme.cardHeaderBg,
                border: Border(
                  bottom: BorderSide(color: AppTheme.bsDark, width: 1.5),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: AppTheme.cardHeaderBg,
                border: Border(
                  top: BorderSide(color: AppTheme.borderSubtle, width: 1),
                ),
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}
