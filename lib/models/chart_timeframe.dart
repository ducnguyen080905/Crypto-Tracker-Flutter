import 'package:crytoapp/models/GraphPoint.dart';

/// Khung thời gian của biểu đồ. CoinGecko `market_chart` chỉ nhận số ngày,
/// nên 1H được cắt từ dữ liệu 1 ngày (độ phân giải ~5 phút).
enum ChartTimeframe {
  h1('1H', 1, Duration(hours: 1)),
  d1('24H', 1, null),
  d7('7D', 7, null),
  m1('1M', 30, null),
  m3('3M', 90, null),
  y1('1Y', 365, null);

  final String label;
  final int days;

  /// Nếu khác null: chỉ giữ các điểm trong khoảng này tính từ điểm mới nhất.
  final Duration? window;

  const ChartTimeframe(this.label, this.days, this.window);

  /// Các khung dùng cho biểu đồ danh mục (bỏ 1H vì quá ít điểm).
  static const List<ChartTimeframe> portfolioFrames = [
    d1,
    d7,
    m1,
    m3,
    y1,
  ];

  List<GraphPoint> apply(List<GraphPoint> points) {
    final Duration? w = window;
    if (w == null || points.isEmpty) return points;
    final DateTime cutoff = points.last.date.subtract(w);
    return points.where((p) => !p.date.isBefore(cutoff)).toList();
  }
}
