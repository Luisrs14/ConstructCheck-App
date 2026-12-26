import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

/// Hallmark-compliant live network status chip (no decorative status dot)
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
    final bgColor = isOnline ? AppTheme.bsSuccessSoft : AppTheme.bsWarningSoft;
    final fgColor = isOnline ? AppTheme.bsSuccessText : AppTheme.bsWarningText;
    final borderColor =
        isOnline ? AppTheme.bsSuccessBorder : AppTheme.bsWarningBorder;
    final label = isOnline ? 'Online' : 'Offline';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: borderColor, width: 1.5),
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
              fontWeight: FontWeight.w800,
            ),
          ),
          if (pendingCount > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              color: fgColor,
              child: Text(
                '$pendingCount',
                style: TextStyle(
                  color: bgColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
