import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

/// Hallmark Ink modern pill status indicator (no decorative dot)
class NetworkStatusBadge extends StatelessWidget {
  final bool isOnline;
  final int pendingCount;

  const NetworkStatusBadge({
    super.key,
    required this.isOnline,
    this.pendingCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isOnline ? AppTheme.bsAccentSoft : AppTheme.bsWarningSoft;
    final fgColor = isOnline ? AppTheme.bsAccentSoftInk : AppTheme.bsWarningText;
    final borderColor =
        isOnline ? AppTheme.bsSuccessBorder : AppTheme.bsWarningBorder;
    final label = isOnline ? 'Online' : 'Offline';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            size: 13.5,
            color: fgColor,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (pendingCount > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: fgColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pendingCount',
                style: TextStyle(
                  color: bgColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
