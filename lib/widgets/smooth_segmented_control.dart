import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class SmoothSegmentItem {
  final String label;
  final IconData? icon;
  final int? badgeCount;

  const SmoothSegmentItem({
    required this.label,
    this.icon,
    this.badgeCount,
  });
}

/// Fluid sliding-pill segmented control with spring-like cubic easing.
/// The active pill glides smoothly underneath the items when switching tabs/profiles.
class SmoothSegmentedControl extends StatelessWidget {
  final List<SmoothSegmentItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final double borderRadius;

  const SmoothSegmentedControl({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.height = 46,
    this.borderRadius = 13,
  });

  @override
  Widget build(BuildContext context) {
    assert(items.isNotEmpty);
    final int safeIndex = selectedIndex.clamp(0, items.length - 1);

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.wellBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double slotWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              // Sliding active pill
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                left: safeIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(borderRadius - 3),
                    boxShadow: AppTheme.bsShadowSm,
                  ),
                ),
              ),
              // Interactive labels
              Row(
                children: [
                  for (int i = 0; i < items.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != safeIndex) {
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          }
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (items[i].icon != null) ...[
                                  Icon(
                                    items[i].icon,
                                    size: 16,
                                    color: i == safeIndex
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: i == safeIndex
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: i == safeIndex
                                          ? AppTheme.textPrimary
                                          : AppTheme.textSecondary,
                                    ),
                                    child: Text(
                                      items[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                if ((items[i].badgeCount ?? 0) > 0) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.bsWarning,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${items[i].badgeCount}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Smooth animated content transition (subtle directional slide + fade + size morph)
/// used when switching profiles, login methods, or inner workspace sections.
class SmoothContentSwitcher extends StatelessWidget {
  final Widget child;
  final int direction; // +1 slide from right, -1 slide from left, 0 subtle vertical
  final Duration duration;

  const SmoothContentSwitcher({
    super.key,
    required this.child,
    this.direction = 0,
    this.duration = const Duration(milliseconds: 280),
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        reverseDuration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (widget, animation) {
          final beginOffset = direction == 0
              ? const Offset(0, 0.03)
              : Offset(direction > 0 ? 0.05 : -0.05, 0);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(animation),
              child: widget,
            ),
          );
        },
        child: child,
      ),
    );
  }
}
