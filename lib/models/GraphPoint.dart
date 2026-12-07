/// Một điểm giá (thời gian, giá USD) của biểu đồ.
class GraphPoint {
  final DateTime date;
  final double price;

  const GraphPoint({required this.date, required this.price});

  /// Phân tích `[timestampMs, price]` từ API. Trả về null nếu dữ liệu không
  /// hợp lệ (null, không phải số, NaN/Infinity, giá âm).
  static GraphPoint? tryParse(dynamic raw) {
    if (raw is! List || raw.length < 2) return null;
    final dynamic t = raw[0];
    final dynamic p = raw[1];
    if (t is! num || p is! num) return null;
    final double price = p.toDouble();
    if (price.isNaN || price.isInfinite || price < 0) return null;
    if (t.isNaN || t.isInfinite) return null;
    return GraphPoint(
      date: DateTime.fromMillisecondsSinceEpoch(t.toInt()),
      price: price,
    );
  }
}
