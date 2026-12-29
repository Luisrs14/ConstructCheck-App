import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/asistencia_model.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

/// Minimalist, animated check-in / check-out confirmation screen (CC-17).
/// Shows only a smooth animated check icon, large "Registro Correcto", and the
/// exact registration time before smoothly transitioning back to the Kiosco
/// carousel. All audit metadata remains persisted in Firestore.
class ComprobanteScreen extends StatefulWidget {
  final AsistenciaModel? asistencia;

  const ComprobanteScreen({
    super.key,
    this.asistencia,
  });

  @override
  State<ComprobanteScreen> createState() => _ComprobanteScreenState();
}

class _ComprobanteScreenState extends State<ComprobanteScreen>
    with TickerProviderStateMixin {
  static const Duration _autoReturnDuration = Duration(milliseconds: 2800);

  late final AnimationController _enterController;
  late final AnimationController _progressController;
  late final AnimationController _exitController;

  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _circleScale;
  late final Animation<double> _checkProgress;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _timeFade;
  late final Animation<Offset> _timeSlide;

  bool _navigatingAway = false;
  Timer? _autoReturnTimer;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();

    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: _autoReturnDuration,
    );

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );

    _circleScale = CurvedAnimation(
      parent: _enterController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
    );

    _ringScale = Tween<double>(begin: 0.75, end: 1.55).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.1, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _ringOpacity = Tween<double>(begin: 0.45, end: 0.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.15, 0.9, curve: Curves.easeOut),
      ),
    );

    _checkProgress = CurvedAnimation(
      parent: _enterController,
      curve: const Interval(0.28, 0.72, curve: Curves.easeOutCubic),
    );

    _titleFade = CurvedAnimation(
      parent: _enterController,
      curve: const Interval(0.38, 0.78, curve: Curves.easeOut),
    );

    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.38, 0.82, curve: Curves.easeOutCubic),
      ),
    );

    _timeFade = CurvedAnimation(
      parent: _enterController,
      curve: const Interval(0.55, 0.95, curve: Curves.easeOut),
    );

    _timeSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.55, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _enterController.forward();
    _progressController.forward();

    _autoReturnTimer = Timer(_autoReturnDuration, _returnToKiosco);
  }

  Future<void> _returnToKiosco() async {
    if (_navigatingAway || !mounted) return;
    _navigatingAway = true;
    _autoReturnTimer?.cancel();
    try {
      await _exitController.forward();
    } catch (_) {
      // Ignore if disposed mid-transition
    }
    if (mounted) {
      context.go('/kiosco');
    }
  }

  @override
  void dispose() {
    _autoReturnTimer?.cancel();
    _enterController.dispose();
    _progressController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.asistencia ??
        Provider.of<AppProvider?>(context, listen: false)?.lastComprobante;
    final timestamp = record?.timestamp ?? DateTime.now();
    final formattedTime = DateFormat('HH:mm').format(timestamp);
    final successColor = AppTheme.bsSuccess;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _returnToKiosco,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _exitController,
            builder: (context, child) {
              final exitCurve = Curves.easeInCubic.transform(_exitController.value);
              return Opacity(
                opacity: (1.0 - exitCurve).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 1.0 - (0.04 * exitCurve),
                  child: child,
                ),
              );
            },
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Expanding halo + animated drawn checkmark
                          SizedBox(
                            width: 148,
                            height: 148,
                            child: AnimatedBuilder(
                              animation: _enterController,
                              builder: (context, _) {
                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Transform.scale(
                                      scale: _ringScale.value,
                                      child: Container(
                                        width: 108,
                                        height: 108,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: successColor.withValues(
                                              alpha: _ringOpacity.value,
                                            ),
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Transform.scale(
                                      scale: _circleScale.value,
                                      child: Container(
                                        width: 104,
                                        height: 104,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: successColor.withValues(alpha: 0.14),
                                          border: Border.all(
                                            color: successColor.withValues(alpha: 0.45),
                                            width: 2.5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: successColor.withValues(alpha: 0.22),
                                              blurRadius: 28,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                        child: CustomPaint(
                                          painter: _AnimatedCheckPainter(
                                            progress: _checkProgress.value,
                                            color: successColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 28),

                          // Large "Registro Correcto"
                          FadeTransition(
                            opacity: _titleFade,
                            child: SlideTransition(
                              position: _titleSlide,
                              child: Text(
                                'Registro Correcto',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  height: 1.12,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Clean large timestamp
                          FadeTransition(
                            opacity: _timeFade,
                            child: SlideTransition(
                              position: _timeSlide,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.cardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: AppTheme.borderSubtle),
                                  boxShadow: AppTheme.bsShadowSm,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 22,
                                      color: successColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formattedTime,
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                        color: AppTheme.textPrimary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Subtle smooth auto-return progress bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 0, 48, 28),
                  child: AnimatedBuilder(
                    animation: _progressController,
                    builder: (context, _) {
                      final remaining = (1.0 - _progressController.value).clamp(0.0, 1.0);
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: remaining,
                          minHeight: 4,
                          backgroundColor: AppTheme.borderSubtle.withValues(alpha: 0.5),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            successColor.withValues(alpha: 0.7),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedCheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _AnimatedCheckPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p1 = Offset(size.width * 0.28, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.67);
    final p3 = Offset(size.width * 0.74, size.height * 0.35);

    final seg1Len = (p2 - p1).distance;
    final seg2Len = (p3 - p2).distance;
    final totalLen = seg1Len + seg2Len;
    final drawLen = totalLen * progress.clamp(0.0, 1.0);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (drawLen <= seg1Len) {
      final t = drawLen / math.max(seg1Len, 0.001);
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = (drawLen - seg1Len) / math.max(seg2Len, 0.001);
      path.lineTo(
        p2.dx + (p3.dx - p2.dx) * t,
        p2.dy + (p3.dy - p2.dy) * t,
      );
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
