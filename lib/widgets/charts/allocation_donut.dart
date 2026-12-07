import 'dart:math' as math;

import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/portfolio_calculator.dart';
import 'package:flutter/material.dart';

/// Bảng màu phân bổ tiết chế (tông xanh/xám), tránh nhiều màu sặc sỡ.
const List<Color> allocationColors = [
  Color(0xFF1677FF),
  Color(0xFF4C9AFF),
  Color(0xFF8CBBFF),
  Color(0xFF2F5FA8),
  Color(0xFFA6B4C8),
  Color(0xFF66778F),
];

/// Biểu đồ vành khuyên phân bổ tài sản + chú giải.
class AllocationDonut extends StatelessWidget {
  final List<AllocationSlice> slices;
  final double totalValue;

  const AllocationDonut(
      {super.key, required this.slices, required this.totalValue});

  @override
  Widget build(BuildContext context) {
    final grouped = PortfolioCalculator.groupAllocation(slices, 6);
    return LayoutBuilder(builder: (context, c) {
      final bool narrow = c.maxWidth < 320;
      final double size = narrow ? 120 : 140;
      final donut = SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _DonutPainter(
                grouped,
                context.palette.surface,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(28),
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Tổng', style: AppText.caption(context, size: 11)),
                    Text(CurrencyFormatter.compactUsd(totalValue),
                        style: AppText.number(context, size: 14)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      final legend = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < grouped.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: allocationColors[i % allocationColors.length],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(grouped[i].label,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(context, size: 13)),
                  ),
                  Text('${grouped[i].share.toStringAsFixed(1)}%',
                      style: AppText.number(context, size: 13)),
                ],
              ),
            ),
        ],
      );
      if (narrow) {
        return Column(children: [donut, const SizedBox(height: 12), legend]);
      }
      return Row(
        children: [
          donut,
          const SizedBox(width: AppSpacing.l),
          Expanded(child: legend),
        ],
      );
    });
  }
}

class _DonutPainter extends CustomPainter {
  final List<AllocationSlice> slices;
  final Color gapColor;

  _DonutPainter(this.slices, this.gapColor);

  @override
  void paint(Canvas canvas, Size size) {
    final double total = slices.fold(0.0, (s, e) => s + e.value);
    if (total <= 0) return;
    const double stroke = 20;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke,
        size.height - stroke);
    double start = -math.pi / 2;
    for (int i = 0; i < slices.length; i++) {
      final double sweep = slices[i].value / total * 2 * math.pi;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = allocationColors[i % allocationColors.length];
      final double gap = slices.length > 1 ? 0.03 : 0;
      canvas.drawArc(rect, start + gap / 2, math.max(0.001, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}
