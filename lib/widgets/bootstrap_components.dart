import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

enum BsVariant { primary, success, warning, danger, info, dark, secondary }

/// Bootstrap 5 `.badge` component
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
    final (bg, fg) = switch (variant) {
      BsVariant.primary => (AppTheme.bsPrimary, Colors.white),
      BsVariant.success => (AppTheme.bsSuccess, Colors.white),
      BsVariant.warning => (const Color(0xFFFFC107), AppTheme.bsDark),
      BsVariant.danger => (AppTheme.bsDanger, Colors.white),
      BsVariant.info => (AppTheme.bsInfo, AppTheme.bsDark),
      BsVariant.dark => (AppTheme.bsDark, Colors.white),
      BsVariant.secondary => (const Color(0xFF6C757D), Colors.white),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: pill ? 10 : 8,
        vertical: 3.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(pill ? 50 : 4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bootstrap 5 `.alert` component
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
          const Color(0xFFE9ECEF),
          AppTheme.borderSubtle,
          AppTheme.textPrimary,
        ),
    };

    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
                      fontWeight: FontWeight.w700,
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

/// Bootstrap 5 `.card` component with structured `.card-header`, `.card-body`, `.card-footer`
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
        borderRadius: BorderRadius.circular(AppTheme.bsRadiusLg),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
        boxShadow: AppTheme.bsShadowSm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (topAccentColor != null)
            Container(height: 3.5, color: topAccentColor),
          if (header != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: AppTheme.cardHeaderBg,
                border: Border(
                  bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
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
