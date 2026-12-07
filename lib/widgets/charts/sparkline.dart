import 'package:crytoapp/constants/Themes.dart';
import 'package:flutter/material.dart';

/// Mini chart (sparkline) không trục. Xanh nếu giá cuối >= giá đầu, đỏ nếu giảm.
class Sparkline extends StatelessWidget {
  final List<double> values;
  final double width;
  final double height;

  const Sparkline({
    super.key,
    required this.values,
    this.width = 64,
    this.height = 28,
  });

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(width: width, height: height);
    final Color color = AppColors.change(values.last - values.first);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: _SparklinePainter(values, color),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  _SparklinePainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    double min = values.first;
    double max = values.first;
    for (final v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    final double range = (max - min) == 0 ? 1 : (max - min);
    final Path path = Path();
    for (int i = 0; i < values.length; i++) {
      final double x = i / (values.length - 1) * size.width;
      final double y =
          size.height - ((values[i] - min) / range) * (size.height - 2) - 1;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values || old.color != color;
}
