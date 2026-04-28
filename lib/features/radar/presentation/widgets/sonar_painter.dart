import 'package:flutter/material.dart';

class SonarPainter extends CustomPainter {
  const SonarPainter({required this.animationValue});

  final double animationValue;

  @override
  void paint(Canvas canvas, Size size) {
    const baseColor = Color(0xFF7C6FFF);
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;
    const phaseOffsets = <double>[0.0, 0.25, 0.5, 0.75];
    const labels = <String>['IMMEDIATE', 'NEAR', 'NEARBY', ''];

    for (var index = 0; index < phaseOffsets.length; index++) {
      final offset = phaseOffsets[index];
      final phase = (animationValue + offset) % 1.0;
      final radius = phase * maxRadius;
      final opacity = 1.0 - phase;

      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = baseColor.withOpacity(opacity);

      canvas.drawCircle(center, radius, ringPaint);

      final label = labels[index];
      if (label.isNotEmpty) {
        final labelPainter = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8,
            ).copyWith(
              color: Colors.white.withOpacity(0.3),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        labelPainter.paint(
          canvas,
          Offset(center.dx + radius - labelPainter.width, center.dy - 12),
        );
      }
    }

    final centerDotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = baseColor;
    canvas.drawCircle(center, 12, centerDotPaint);

    final innerDotPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    canvas.drawCircle(center, 4, innerDotPaint);

    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'YOU',
        style: TextStyle(color: Colors.white, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final textOffset = Offset(
      center.dx - (textPainter.width / 2),
      center.dy + 14,
    );
    textPainter.paint(canvas, textOffset);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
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
      duration: const Duration(seconds: 3),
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
      builder: (context, child) {
        return CustomPaint(
          painter: SonarPainter(animationValue: _controller.value),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
