import 'dart:math' as math;

import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/utils/chart_math.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:flutter/material.dart';

String _two(int v) => v.toString().padLeft(2, '0');

String formatChartDateTime(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Nhãn trục X phụ thuộc độ dài khoảng thời gian đang hiển thị.
String formatAxisTime(DateTime d, Duration span) {
  if (span <= const Duration(days: 2)) return '${_two(d.hour)}:${_two(d.minute)}';
  if (span <= const Duration(days: 120)) return '${_two(d.day)}/${_two(d.month)}';
  return '${_two(d.month)}/${(d.year % 100).toString().padLeft(2, '0')}';
}

/// Biểu đồ đường theo thời gian: trục Y bằng USD, trục X là thời gian, chạm
/// hoặc kéo ngang để xem tooltip (giá USD + thời gian). Tự co giãn theo màn hình.
class TimeSeriesChart extends StatefulWidget {
  final List<GraphPoint> points;
  final Color? color;
  final double height;

  const TimeSeriesChart({
    super.key,
    required this.points,
    this.color,
    this.height = 240,
  });

  @override
  State<TimeSeriesChart> createState() => _TimeSeriesChartState();
}

class _TimeSeriesChartState extends State<TimeSeriesChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant TimeSeriesChart old) {
    super.didUpdateWidget(old);
    if (!identical(old.points, widget.points)) _selected = null;
  }

  void _select(double dx, double plotWidth) {
    final int idx =
        ChartMath.nearestIndex(dx, plotWidth, widget.points.length);
    if (idx != _selected) setState(() => _selected = idx);
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final p = context.palette;
    final Color color = widget.color ??
        AppColors.change(points.length < 2
            ? 0
            : points.last.price - points.first.price);

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(builder: (context, constraints) {
        final layout = _ChartLayout.compute(
          context: context,
          points: points,
          size: Size(constraints.maxWidth, constraints.maxHeight),
          textStyle: TextStyle(fontSize: 10.5, color: p.textSecondary),
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _select(d.localPosition.dx - layout.plot.left, layout.plot.width),
          onHorizontalDragStart: (d) =>
              _select(d.localPosition.dx - layout.plot.left, layout.plot.width),
          onHorizontalDragUpdate: (d) =>
              _select(d.localPosition.dx - layout.plot.left, layout.plot.width),
          onLongPressStart: (d) =>
              _select(d.localPosition.dx - layout.plot.left, layout.plot.width),
          onLongPressMoveUpdate: (d) =>
              _select(d.localPosition.dx - layout.plot.left, layout.plot.width),
          child: Semantics(
            label: 'Biểu đồ giá USD',
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: _ChartPainter(
                  points: points,
                  layout: layout,
                  color: color,
                  gridColor: p.border,
                  labelColor: p.textSecondary,
                  tooltipBg: p.surfaceAlt,
                  tooltipBorder: p.border,
                  tooltipText: p.textPrimary,
                  selected: _selected,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Bố cục & thang đo của biểu đồ (tách riêng để painter và gesture dùng chung).
class _ChartLayout {
  final Rect plot;
  final double yMin;
  final double yMax;
  final List<double> yTicks;
  final List<String> yLabels;
  final bool showAxes;
  final TextStyle textStyle;
  final int xLabelCount;

  _ChartLayout({
    required this.plot,
    required this.yMin,
    required this.yMax,
    required this.yTicks,
    required this.yLabels,
    required this.showAxes,
    required this.textStyle,
    required this.xLabelCount,
  });

  static _ChartLayout compute({
    required BuildContext context,
    required List<GraphPoint> points,
    required Size size,
    required TextStyle textStyle,
  }) {
    double minV = double.infinity;
    double maxV = -double.infinity;
    for (final p in points) {
      if (p.price < minV) minV = p.price;
      if (p.price > maxV) maxV = p.price;
    }
    if (points.isEmpty) {
      minV = 0;
      maxV = 1;
    }
    final double padV = (maxV - minV) == 0
        ? (maxV.abs() * 0.01 == 0 ? 1 : maxV.abs() * 0.01)
        : (maxV - minV) * 0.08;
    final int tickTarget = size.height < 160 ? 3 : 5;
    final ticks = ChartMath.niceTicks(minV - padV, maxV + padV, tickTarget);
    final double step = ticks.length > 1 ? ticks[1] - ticks[0] : 1;
    final labels = ticks.map((t) => CurrencyFormatter.axisUsd(t, step)).toList();

    final bool showAxes = size.width >= 200 && size.height >= 100;
    double labelWidth = 0;
    if (showAxes) {
      for (final l in labels) {
        final tp = TextPainter(
          text: TextSpan(text: l, style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        labelWidth = math.max(labelWidth, tp.width);
      }
    }
    final double rightPad = showAxes ? labelWidth + 8 : 0;
    final double bottomPad = showAxes ? 22 : 0;
    final plot = Rect.fromLTWH(
      4,
      8,
      math.max(10, size.width - rightPad - 4),
      math.max(10, size.height - bottomPad - 8),
    );
    final int xCount = showAxes ? (plot.width / 76).floor().clamp(2, 5) : 0;
    return _ChartLayout(
      plot: plot,
      yMin: ticks.first,
      yMax: ticks.last,
      yTicks: ticks,
      yLabels: labels,
      showAxes: showAxes,
      textStyle: textStyle,
      xLabelCount: xCount,
    );
  }

  double yFor(double value) {
    final double range = (yMax - yMin) == 0 ? 1 : (yMax - yMin);
    return plot.bottom - (value - yMin) / range * plot.height;
  }
}

class _ChartPainter extends CustomPainter {
  final List<GraphPoint> points;
  final _ChartLayout layout;
  final Color color;
  final Color gridColor;
  final Color labelColor;
  final Color tooltipBg;
  final Color tooltipBorder;
  final Color tooltipText;
  final int? selected;

  _ChartPainter({
    required this.points,
    required this.layout,
    required this.color,
    required this.gridColor,
    required this.labelColor,
    required this.tooltipBg,
    required this.tooltipBorder,
    required this.tooltipText,
    required this.selected,
  });

  void _text(Canvas canvas, String text, Offset offset,
      {TextAlign align = TextAlign.left, double? maxWidth, Color? color}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: layout.textStyle.copyWith(color: color ?? labelColor),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    tp.paint(canvas, offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final plot = layout.plot;
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..strokeWidth = 0.7;

    // Lưới ngang + nhãn trục Y (USD).
    for (int i = 0; i < layout.yTicks.length; i++) {
      final double y = layout.yFor(layout.yTicks[i]);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      if (layout.showAxes) {
        _text(canvas, layout.yLabels[i], Offset(plot.right + 6, y - 6));
      }
    }

    final DateTime t0 = points.first.date;
    final DateTime t1 = points.last.date;
    final int spanMs = math.max(1, t1.difference(t0).inMilliseconds);
    final Duration span = t1.difference(t0);

    double xFor(int i) {
      // Trục X theo thời gian thực để khoảng trống dữ liệu không bị méo.
      final int ms = points[i].date.difference(t0).inMilliseconds;
      return plot.left + ms / spanMs * plot.width;
    }

    // Nhãn trục X (thời gian).
    if (layout.showAxes && layout.xLabelCount >= 2) {
      final int n = layout.xLabelCount;
      for (int i = 0; i < n; i++) {
        final double f = i / (n - 1);
        final DateTime t = t0.add(Duration(milliseconds: (spanMs * f).round()));
        final String label = formatAxisTime(t, span);
        final tp = TextPainter(
          text: TextSpan(text: label, style: layout.textStyle.copyWith(color: labelColor)),
          textDirection: TextDirection.ltr,
        )..layout();
        double x = plot.left + f * plot.width - tp.width / 2;
        x = x.clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(x, plot.bottom + 5));
      }
    }

    // Đường giá + vùng tô nhạt (không gradient).
    final Path line = Path();
    for (int i = 0; i < points.length; i++) {
      final double x = xFor(i);
      final double y = layout.yFor(points[i].price);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final Path area = Path.from(line)
      ..lineTo(xFor(points.length - 1), plot.bottom)
      ..lineTo(xFor(0), plot.bottom)
      ..close();
    canvas.save();
    canvas.clipRect(plot.inflate(1));
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.08));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Tooltip.
    final int? sel = selected;
    if (sel != null && sel >= 0 && sel < points.length) {
      final GraphPoint pt = points[sel];
      final double x = xFor(sel);
      final double y = layout.yFor(pt.price);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = labelColor.withValues(alpha: 0.6)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = tooltipBg);
      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = color);

      final priceTp = TextPainter(
        text: TextSpan(
          text: CurrencyFormatter.usd(pt.price),
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: tooltipText,
              fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final timeTp = TextPainter(
        text: TextSpan(
          text: formatChartDateTime(pt.date),
          style: TextStyle(fontSize: 11, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double w = math.max(priceTp.width, timeTp.width) + 16;
      final double h = priceTp.height + timeTp.height + 14;
      double bx = x - w / 2;
      bx = bx.clamp(0.0, math.max(0.0, size.width - w));
      double by = y - h - 12;
      if (by < 0) by = y + 12;
      by = by.clamp(0.0, math.max(0.0, size.height - h));
      final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, by, w, h), const Radius.circular(8));
      canvas.drawRRect(rrect, Paint()..color = tooltipBg);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = tooltipBorder
          ..style = PaintingStyle.stroke,
      );
      priceTp.paint(canvas, Offset(bx + 8, by + 6));
      timeTp.paint(canvas, Offset(bx + 8, by + 8 + priceTp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      !identical(old.points, points) ||
      old.selected != selected ||
      old.color != color ||
      old.gridColor != gridColor ||
      old.labelColor != labelColor ||
      old.layout.plot != layout.plot;
}
