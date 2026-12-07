import 'package:crytoapp/models/Cryptocurrency.dart';

/// Thống kê thị trường tính trực tiếp từ dữ liệu API (top N coin theo vốn hóa).
/// Không có số liệu nào được tạo ra ngoài dữ liệu này.
class MarketStats {
  final int coinCount;
  final double totalMarketCap;
  final double totalVolume;

  /// Tỷ trọng vốn hóa của BTC trong nhóm coin đang xét (0..100), null nếu
  /// không có BTC hoặc tổng vốn hóa = 0.
  final double? btcDominance;
  final int upCount;
  final int downCount;
  final double avgChange;
  final CryptoCurrency? topGainer;
  final CryptoCurrency? topLoser;

  const MarketStats({
    required this.coinCount,
    required this.totalMarketCap,
    required this.totalVolume,
    required this.btcDominance,
    required this.upCount,
    required this.downCount,
    required this.avgChange,
    required this.topGainer,
    required this.topLoser,
  });

  /// Tỷ lệ coin tăng giá (0..100).
  double get upRatio {
    final int n = upCount + downCount;
    return n == 0 ? 0 : upCount / n * 100;
  }

  static MarketStats from(List<CryptoCurrency> coins) {
    double cap = 0;
    double volume = 0;
    double? btcCap;
    int up = 0;
    int down = 0;
    double changeSum = 0;
    CryptoCurrency? gainer;
    CryptoCurrency? loser;

    for (final c in coins) {
      cap += c.marketCap ?? 0;
      volume += c.totalVolume ?? 0;
      if (c.id == 'bitcoin') btcCap = c.marketCap;
      final double? pct = c.priceChangePercentage24;
      if (pct == null) continue;
      changeSum += pct;
      if (pct >= 0) {
        up++;
      } else {
        down++;
      }
      if (gainer == null || pct > gainer.priceChangePercentage24!) gainer = c;
      if (loser == null || pct < loser.priceChangePercentage24!) loser = c;
    }
    final int counted = up + down;
    return MarketStats(
      coinCount: coins.length,
      totalMarketCap: cap,
      totalVolume: volume,
      btcDominance: (btcCap != null && cap > 0) ? btcCap / cap * 100 : null,
      upCount: up,
      downCount: down,
      avgChange: counted == 0 ? 0 : changeSum / counted,
      topGainer: gainer,
      topLoser: loser,
    );
  }

  /// [n] coin có % thay đổi 24h cao nhất (giảm dần).
  static List<CryptoCurrency> gainers(List<CryptoCurrency> coins, int n) {
    final list = coins.where((c) => c.priceChangePercentage24 != null).toList()
      ..sort((a, b) =>
          b.priceChangePercentage24!.compareTo(a.priceChangePercentage24!));
    return list.take(n).toList();
  }

  /// [n] coin có % thay đổi 24h thấp nhất (giảm sâu nhất trước).
  static List<CryptoCurrency> losers(List<CryptoCurrency> coins, int n) {
    final list = coins.where((c) => c.priceChangePercentage24 != null).toList()
      ..sort((a, b) =>
          a.priceChangePercentage24!.compareTo(b.priceChangePercentage24!));
    return list.take(n).toList();
  }
}
