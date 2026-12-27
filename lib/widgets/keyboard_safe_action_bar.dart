import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A bottom action bar placed inside a Scaffold's `body` (NOT `bottomNavigationBar`)
/// so that it stays automatically ABOVE the soft keyboard when the keyboard is open.
/// Also renders a one-tap keyboard-hide button whenever the keyboard is active.
class KeyboardSafeActionBar extends StatelessWidget {
  final String label;
  final String? compactLabel;
  final IconData icon;
  final VoidCallback onPressed;
  final bool destructive;
  final bool? isKeyboardOpen;

  const KeyboardSafeActionBar({
    super.key,
    required this.label,
    this.compactLabel,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
    this.isKeyboardOpen,
  });

  @override
  Widget build(BuildContext context) {
    final bool keyboardOpen = isKeyboardOpen ??
        (MediaQuery.viewInsetsOf(context).bottom > 0 ||
            View.of(context).viewInsets.bottom > 0);

    final Color fgColor = destructive ? AppTheme.bsDanger : AppTheme.textPrimary;
    final Color bgColor = destructive
        ? AppTheme.bsDangerSoft.withValues(alpha: AppTheme.isDusk ? 0.85 : 0.7)
        : AppTheme.cardBg;
    final Color borderColor =
        destructive ? AppTheme.bsDangerBorder : AppTheme.borderSubtle;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
        boxShadow: keyboardOpen ? AppTheme.bsShadowSm : null,
      ),
      child: SafeArea(
        top: false,
        bottom: !keyboardOpen,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            keyboardOpen ? 6 : 8,
            14,
            keyboardOpen ? 6 : 10,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(0, keyboardOpen ? 42 : 46),
                    foregroundColor: fgColor,
                    backgroundColor: bgColor,
                    side: BorderSide(color: borderColor, width: 1.1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.bsRadius),
                    ),
                  ),
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    onPressed();
                  },
                  icon: Icon(icon, size: 18),
                  label: Text(
                    keyboardOpen ? (compactLabel ?? label) : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (keyboardOpen) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Ocultar teclado',
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      foregroundColor: AppTheme.textPrimary,
                      backgroundColor: AppTheme.wellBg,
                      side: BorderSide(color: AppTheme.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.bsRadius),
                      ),
                    ),
                    onPressed: () =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    child: const Icon(Icons.keyboard_hide_rounded, size: 20),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
