import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:crytoapp/utils/chart_math.dart';

/// Vị thế đang nắm giữ của một coin (phương pháp giá vốn bình quân).
class Holding {
  final String coinId;
  final String symbol;
  final String name;
  final String image;
  final double quantity;

  /// Tổng giá vốn (USD) của số lượng đang nắm giữ.
  final double costBasis;

  /// Lãi/lỗ đã chốt (USD) từ các lệnh bán.
  final double realizedPnl;

  const Holding({
    required this.coinId,
    required this.symbol,
    required this.name,
    required this.image,
    required this.quantity,
    required this.costBasis,
    required this.realizedPnl,
  });

  double get averageCost => quantity > 0 ? costBasis / quantity : 0;
}

class HoldingValue {
  final Holding holding;

  /// null nếu chưa có giá hiện tại của coin này.
  final double? price;
  final double? value;
  final double? change24Value;

  const HoldingValue({
    required this.holding,
    required this.price,
    required this.value,
    required this.change24Value,
  });

  double? get unrealizedPnl =>
      value == null ? null : value! - holding.costBasis;

  double? get unrealizedPct => (value == null || holding.costBasis <= 0)
      ? null
      : (value! - holding.costBasis) / holding.costBasis * 100;
}

class AllocationSlice {
  final String coinId;
  final String label;
  final double value;
  final double share; // 0..100

  const AllocationSlice({
    required this.coinId,
    required this.label,
    required this.value,
    required this.share,
  });
}

class PortfolioSummary {
  final List<HoldingValue> holdings;

  /// Tổng giá trị (USD) của các vị thế có giá.
  final double totalValue;

  /// Giá vốn (USD) của các vị thế có giá.
  final double totalCost;
  final double unrealizedPnl;
  final double realizedPnl;

  /// Thay đổi giá trị 24h (USD) và % so với giá trị cách đây 24h.
  final double change24Value;
  final double change24Pct;
  final List<AllocationSlice> allocation;

  /// Các coin chưa có giá hiện tại (không được tính vào tổng).
  final List<String> unpriced;

  const PortfolioSummary({
    required this.holdings,
    required this.totalValue,
    required this.totalCost,
    required this.unrealizedPnl,
    required this.realizedPnl,
    required this.change24Value,
    required this.change24Pct,
    required this.allocation,
    required this.unpriced,
  });

  double get unrealizedPct => totalCost > 0 ? unrealizedPnl / totalCost * 100 : 0;

  /// Tổng lãi/lỗ = chưa chốt + đã chốt.
  double get totalPnl => unrealizedPnl + realizedPnl;

  bool get isEmpty => holdings.isEmpty;
}

class PortfolioCalculator {
  PortfolioCalculator._();

  static const double _epsilon = 1e-12;

  /// Số lượng đang nắm giữ của [coinId] sau khi áp dụng [transactions].
  static double heldQuantity(
      List<PortfolioTransaction> transactions, String coinId) {
    final holdings = computeHoldings(
        transactions.where((t) => t.coinId == coinId).toList());
    return holdings.isEmpty ? 0 : holdings.first.quantity;
  }

  /// true nếu không có lệnh bán nào vượt quá số lượng đang nắm giữ tại thời
  /// điểm của lệnh đó.
  static bool isConsistent(List<PortfolioTransaction> transactions) {
    final sorted = List<PortfolioTransaction>.from(transactions)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final Map<String, double> qty = {};
    for (final t in sorted) {
      final double current = qty[t.coinId] ?? 0;
      if (t.type == TransactionType.buy) {
        qty[t.coinId] = current + t.quantity;
      } else {
        if (t.quantity > current + 1e-9) return false;
        qty[t.coinId] = current - t.quantity;
      }
    }
    return true;
  }

  /// Tính vị thế từ danh sách giao dịch (sắp xếp theo thời gian). Lệnh bán lớn
  /// hơn số lượng đang có sẽ bị giới hạn bằng số lượng đang có.
  static List<Holding> computeHoldings(List<PortfolioTransaction> transactions) {
    final sorted = List<PortfolioTransaction>.from(transactions)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final Map<String, _Acc> acc = {};
    for (final t in sorted) {
      final a = acc.putIfAbsent(t.coinId, () => _Acc(t));
      if (t.type == TransactionType.buy) {
        a.quantity += t.quantity;
        a.cost += t.quantity * t.pricePerUnit;
      } else {
        final double sellQty = t.quantity > a.quantity ? a.quantity : t.quantity;
        if (sellQty <= 0) continue;
        final double avg = a.quantity > 0 ? a.cost / a.quantity : 0;
        a.realized += sellQty * (t.pricePerUnit - avg);
        a.cost -= sellQty * avg;
        a.quantity -= sellQty;
        if (a.quantity < _epsilon) {
          a.quantity = 0;
          a.cost = 0;
        }
      }
    }
    return acc.values
        .where((a) => a.quantity > _epsilon || a.realized != 0)
        .map((a) => Holding(
              coinId: a.coinId,
              symbol: a.symbol,
              name: a.name,
              image: a.image,
              quantity: a.quantity,
              costBasis: a.cost,
              realizedPnl: a.realized,
            ))
        .toList();
  }

  /// Định giá danh mục theo giá USD hiện tại ([prices]: coinId -> coin).
  static PortfolioSummary summarize(
    List<PortfolioTransaction> transactions,
    Map<String, CryptoCurrency> prices,
  ) {
    final all = computeHoldings(transactions);
    final List<HoldingValue> rows = [];
    final List<String> unpriced = [];
    double totalValue = 0;
    double totalCost = 0;
    double previousValue = 0;
    double realized = 0;

    for (final h in all) {
      realized += h.realizedPnl;
      if (h.quantity <= _epsilon) continue;
      final coin = prices[h.coinId];
      final double? price = coin?.currentPrice;
      if (price == null) {
        unpriced.add(h.name);
        rows.add(HoldingValue(
            holding: h, price: null, value: null, change24Value: null));
        continue;
      }
      final double value = h.quantity * price;
      // price_change_24h (USD) -> giá cách đây 24h = price - change.
      final double? delta = coin!.priceChange24;
      final double change = delta == null ? 0 : h.quantity * delta;
      totalValue += value;
      totalCost += h.costBasis;
      previousValue += value - change;
      rows.add(HoldingValue(
          holding: h, price: price, value: value, change24Value: change));
    }

    rows.sort((a, b) => (b.value ?? -1).compareTo(a.value ?? -1));

    final double change24 = totalValue - previousValue;
    final double change24Pct =
        previousValue > 0 ? change24 / previousValue * 100 : 0;

    final allocation = totalValue > 0
        ? rows
            .where((r) => r.value != null && r.value! > 0)
            .map((r) => AllocationSlice(
                  coinId: r.holding.coinId,
                  label: r.holding.symbol.toUpperCase(),
                  value: r.value!,
                  share: r.value! / totalValue * 100,
                ))
            .toList()
        : <AllocationSlice>[];

    return PortfolioSummary(
      holdings: rows,
      totalValue: totalValue,
      totalCost: totalCost,
      unrealizedPnl: totalValue - totalCost,
      realizedPnl: realized,
      change24Value: change24,
      change24Pct: change24Pct,
      allocation: allocation,
      unpriced: unpriced,
    );
  }

  /// Gộp [maxSlices] lát lớn nhất, phần còn lại thành "Khác".
  static List<AllocationSlice> groupAllocation(
      List<AllocationSlice> slices, int maxSlices) {
    if (slices.length <= maxSlices) return slices;
    final head = slices.take(maxSlices - 1).toList();
    final tail = slices.skip(maxSlices - 1);
    final double value = tail.fold(0.0, (s, e) => s + e.value);
    final double share = tail.fold(0.0, (s, e) => s + e.share);
    return [
      ...head,
      AllocationSlice(coinId: '_other', label: 'Khác', value: value, share: share),
    ];
  }

  /// Dựng chuỗi giá trị danh mục theo thời gian bằng cách nhân số lượng nắm
  /// giữ HIỆN TẠI với lịch sử giá USD từng coin. Trả về null nếu thiếu dữ liệu
  /// của bất kỳ coin nào (để không hiển thị biểu đồ sai lệch).
  static List<GraphPoint>? buildValueSeries(
    Map<String, double> quantities,
    Map<String, List<GraphPoint>> series,
  ) {
    if (quantities.isEmpty) return null;
    for (final id in quantities.keys) {
      final s = series[id];
      if (s == null || s.length < 2) return null;
    }
    // Trục thời gian: chuỗi dày nhất.
    String baseId = quantities.keys.first;
    for (final id in quantities.keys) {
      if (series[id]!.length > series[baseId]!.length) baseId = id;
    }
    final base = series[baseId]!;
    final List<GraphPoint> out = [];
    for (final p in base) {
      double total = 0;
      for (final e in quantities.entries) {
        final double? price = ChartMath.valueAt(series[e.key]!, p.date);
        if (price == null) return null;
        total += e.value * price;
      }
      out.add(GraphPoint(date: p.date, price: total));
    }
    return out;
  }
}

class _Acc {
  final String coinId;
  final String symbol;
  final String name;
  final String image;
  double quantity = 0;
  double cost = 0;
  double realized = 0;

  _Acc(PortfolioTransaction t)
      : coinId = t.coinId,
        symbol = t.symbol,
        name = t.name,
        image = t.image;
}
