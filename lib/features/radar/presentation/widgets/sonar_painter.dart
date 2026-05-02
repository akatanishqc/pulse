import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';

class SonarPainter extends CustomPainter {
  const SonarPainter({required this.animationValue});

  final double animationValue;

  static const List<_RingConfig> _rings = [
    _RingConfig(fraction: 0.25, label: 'IMMEDIATE'),
    _RingConfig(fraction: 0.50, label: 'NEAR'),
    _RingConfig(fraction: 0.75, label: 'NEARBY'),
    _RingConfig(fraction: 1.00, label: ''),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2;

    _drawCrosshairs(canvas, size, center);
    _drawStaticRings(canvas, center, maxRadius);
    _drawSweepWave(canvas, center, maxRadius);
    _drawCenterDot(canvas, center);
  }

  void _drawCrosshairs(Canvas canvas, Size size, Offset center) {
    final paint = Paint()
      ..color = AppColors.primary.withOpacity(0.08)
      ..strokeWidth = 0.6;

    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), paint);

    final diagPaint = Paint()
      ..color = AppColors.primary.withOpacity(0.04)
      ..strokeWidth = 0.5;

    final d = math.max(size.width, size.height);
    canvas.drawLine(
      Offset(center.dx - d, center.dy - d),
      Offset(center.dx + d, center.dy + d),
      diagPaint,
    );
    canvas.drawLine(
      Offset(center.dx + d, center.dy - d),
      Offset(center.dx - d, center.dy + d),
      diagPaint,
    );
  }

  void _drawStaticRings(Canvas canvas, Offset center, double maxRadius) {
    for (final ring in _rings) {
      final radius = ring.fraction * maxRadius;

      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = AppColors.primary.withOpacity(0.18);

      canvas.drawCircle(center, radius, ringPaint);

      if (ring.label.isNotEmpty) {
        final labelPainter = TextPainter(
          text: TextSpan(
            text: ring.label,
            style: TextStyle(
              color: AppColors.primary.withOpacity(0.35),
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        labelPainter.paint(
          canvas,
          Offset(center.dx + 6, center.dy - radius - 14),
        );
      }
    }
  }

  void _drawSweepWave(Canvas canvas, Offset center, double maxRadius) {
    const phaseOffsets = <double>[0.0, 0.33, 0.66];

    for (final offset in phaseOffsets) {
      final phase = (animationValue + offset) % 1.0;
      final radius = phase * maxRadius;
      final opacity = (1.0 - phase) * 0.7;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = AppColors.primary.withOpacity(opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, phase * 3);

      canvas.drawCircle(center, radius, paint);
    }

    // Rotating sweep line
    final sweepAngle = animationValue * 2 * math.pi;
    final sweepPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primary.withOpacity(0.6),
          AppColors.primary.withOpacity(0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: maxRadius),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawLine(
      center,
      Offset(
        center.dx + maxRadius * math.cos(sweepAngle),
        center.dy + maxRadius * math.sin(sweepAngle),
      ),
      sweepPaint,
    );

    // Sweep arc (trailing glow)
    final arcPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: sweepAngle - 0.4,
        endAngle: sweepAngle,
        colors: [
          Colors.transparent,
          AppColors.primary.withOpacity(0.07),
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: maxRadius),
      );

    canvas.drawCircle(center, maxRadius, arcPaint);
  }

  void _drawCenterDot(Canvas canvas, Offset center) {
    final glowPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = AppColors.primary.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(center, 16, glowPaint);

    final outerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = AppColors.primary;
    canvas.drawCircle(center, 12, outerPaint);

    final innerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    canvas.drawCircle(center, 5, innerPaint);

    final labelPainter = TextPainter(
      text: TextSpan(
        text: 'YOU',
        style: TextStyle(
          color: Colors.white.withOpacity(0.9),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    labelPainter.paint(
      canvas,
      Offset(center.dx - labelPainter.width / 2, center.dy + 15),
    );
  }

  @override
  bool shouldRepaint(covariant SonarPainter oldDelegate) =>
      oldDelegate.animationValue != animationValue;
}

class _RingConfig {
  const _RingConfig({required this.fraction, required this.label});
  final double fraction;
  final String label;
}

class SonarBackground extends StatefulWidget {
  const SonarBackground({super.key});

  @override
  State<SonarBackground> createState() => _SonarBackgroundState();
}

class _SonarBackgroundState extends State<SonarBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: SonarPainter(animationValue: _controller.value),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
