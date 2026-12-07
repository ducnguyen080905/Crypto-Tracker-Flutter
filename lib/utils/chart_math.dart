import 'dart:math' as math;

import 'package:crytoapp/models/GraphPoint.dart';

/// Phép toán thuần cho biểu đồ (dễ kiểm thử, không phụ thuộc Flutter UI).
class ChartMath {
  ChartMath._();

  /// Tạo các vạch chia "đẹp" bao phủ [min]..[max]. Luôn trả về >= 2 giá trị
  /// tăng dần. Xử lý trường hợp min == max.
  static List<double> niceTicks(double min, double max, int targetCount) {
    if (min.isNaN || max.isNaN || min.isInfinite || max.isInfinite) {
      return const [0, 1];
    }
    if (max < min) {
      final double t = min;
      min = max;
      max = t;
    }
    if (max == min) {
      final double pad = min == 0 ? 1 : min.abs() * 0.01;
      min -= pad;
      max += pad;
    }
    final int count = math.max(2, targetCount);
    final double rawStep = (max - min) / (count - 1);
    final double mag =
        math.pow(10, (math.log(rawStep) / math.ln10).floor()).toDouble();
    final double norm = rawStep / mag;
    final double niceNorm =
        norm <= 1 ? 1 : (norm <= 2 ? 2 : (norm <= 2.5 ? 2.5 : (norm <= 5 ? 5 : 10)));
    final double step = niceNorm * mag;
    final double first = (min / step).floor() * step;
    final List<double> ticks = [];
    double v = first;
    int guard = 0;
    while (v <= max + step * 0.5 && guard < 50) {
      ticks.add(double.parse(v.toStringAsPrecision(12)));
      v += step;
      guard++;
    }
    if (ticks.length < 2) ticks.add(first + step);
    return ticks;
  }

  /// Chỉ số điểm dữ liệu gần nhất với toạ độ x trong vùng vẽ [0, width].
  static int nearestIndex(double dx, double width, int pointCount) {
    if (pointCount <= 1 || width <= 0) return 0;
    final double t = (dx / width).clamp(0.0, 1.0);
    return (t * (pointCount - 1)).round().clamp(0, pointCount - 1);
  }

  /// Giá trị tại thời điểm [t] theo kiểu "giữ giá trị gần nhất phía trước".
  /// [points] phải được sắp xếp tăng dần theo thời gian.
  static double? valueAt(List<GraphPoint> points, DateTime t) {
    if (points.isEmpty) return null;
    if (t.isBefore(points.first.date)) return points.first.price;
    int lo = 0;
    int hi = points.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) ~/ 2;
      if (points[mid].date.isAfter(t)) {
        hi = mid - 1;
      } else {
        lo = mid;
      }
    }
    return points[lo].price;
  }
}
