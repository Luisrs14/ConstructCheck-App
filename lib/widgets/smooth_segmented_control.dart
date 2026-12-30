import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'liquid_glass_pill.dart';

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

/// Fluid Liquid Glass sliding-pill segmented control (Step 6: floating controls only)
/// with concentric radii, hairline refraction, zero drop shadow, and >=44px touch targets.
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
    this.height = 48,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    assert(items.isNotEmpty);
    final int safeIndex = selectedIndex.clamp(0, items.length - 1);

    return LiquidGlassContainer(
      height: height,
      borderRadius: borderRadius,
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double slotWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              // Concentric active pill (radius = outer - padding)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: safeIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(borderRadius - 4),
                    border: Border.all(
                      color: AppTheme.borderSubtle,
                      width: 1,
                    ),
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
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (items[i].icon != null) ...[
                                  Icon(
                                    items[i].icon,
                                    size: 16,
                                    color: i == safeIndex
                                        ? AppTheme.bsAccent
                                        : AppTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      fontFamily: 'Epilogue',
                                      fontSize: 13,
                                      fontWeight: i == safeIndex
                                          ? FontWeight.w600
                                          : FontWeight.w400,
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
                                      color: AppTheme.bsAccent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${items[i].badgeCount}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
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
