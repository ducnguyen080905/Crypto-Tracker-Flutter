class CryptoCurrency {
  final String id;
  final String symbol;
  final String name;
  final String image;
  final double? currentPrice;
  final double? marketCap;
  final int? marketCapRank;
  final double? totalVolume;
  final double? high24;
  final double? low24;
  final double? priceChange24;
  final double? priceChangePercentage24;
  final double? circulatingSupply;
  final double? ath;
  final double? atl;

  /// Giá 7 ngày gần nhất (USD) dùng cho mini chart. Rỗng nếu API không trả về.
  final List<double> sparkline;

  /// Cặp giao dịch trực tiếp trên Crypto.com Exchange nếu khớp (vd: `BTC_USD`).
  final String? exchangePair;

  const CryptoCurrency({
    required this.id,
    required this.symbol,
    required this.name,
    required this.image,
    required this.currentPrice,
    required this.marketCap,
    required this.marketCapRank,
    required this.totalVolume,
    required this.high24,
    required this.low24,
    required this.priceChange24,
    required this.priceChangePercentage24,
    required this.circulatingSupply,
    required this.ath,
    required this.atl,
    this.sparkline = const [],
    this.exchangePair,
  });

  /// Chuyển giá trị JSON bất kỳ sang double hợp lệ; null nếu thiếu/không hợp lệ.
  static double? parseDouble(dynamic value) {
    if (value == null) return null;
    double? v;
    if (value is num) {
      v = value.toDouble();
    } else {
      v = double.tryParse(value.toString());
    }
    if (v == null || v.isNaN || v.isInfinite) return null;
    return v;
  }

  factory CryptoCurrency.fromJSON(Map<String, dynamic> map) {
    final dynamic spark = map['sparkline_in_7d'];
    final List<double> sparkValues = [];
    if (spark is Map && spark['price'] is List) {
      for (final dynamic p in spark['price'] as List) {
        final double? v = parseDouble(p);
        if (v != null) sparkValues.add(v);
      }
    }
    final dynamic rank = map['market_cap_rank'];
    return CryptoCurrency(
      id: map['id']?.toString() ?? '',
      symbol: map['symbol']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      image: map['image']?.toString() ?? '',
      currentPrice: parseDouble(map['current_price']),
      marketCap: parseDouble(map['market_cap']),
      marketCapRank: rank is num ? rank.toInt() : null,
      totalVolume: parseDouble(map['total_volume']),
      high24: parseDouble(map['high_24h']),
      low24: parseDouble(map['low_24h']),
      priceChange24: parseDouble(map['price_change_24h']),
      priceChangePercentage24:
          parseDouble(map['price_change_percentage_24h']),
      circulatingSupply: parseDouble(map['circulating_supply']),
      ath: parseDouble(map['ath']),
      atl: parseDouble(map['atl']),
      sparkline: sparkValues,
    );
  }

  CryptoCurrency withLiveTicker({
    required String pair,
    required double price,
    double? high24,
    double? low24,
    double? change24,
    double? changePercent24,
    double? volumeUsd24,
  }) {
    return CryptoCurrency(
      id: id,
      symbol: symbol,
      name: name,
      image: image,
      currentPrice: price,
      marketCap: marketCap,
      marketCapRank: marketCapRank,
      totalVolume: totalVolume ?? volumeUsd24,
      high24: high24 ?? this.high24,
      low24: low24 ?? this.low24,
      priceChange24: change24 ?? this.priceChange24,
      priceChangePercentage24: changePercent24 ?? priceChangePercentage24,
      circulatingSupply: circulatingSupply,
      ath: ath,
      atl: atl,
      sparkline: sparkline,
      exchangePair: pair,
    );
  }

  String get symbolUpper => symbol.toUpperCase();

  /// Vị trí giá hiện tại trong biên độ 24h (0..1); null nếu thiếu dữ liệu.
  double? get rangePosition {
    final double? p = currentPrice;
    final double? lo = low24;
    final double? hi = high24;
    if (p == null || lo == null || hi == null || hi <= lo) return null;
    return ((p - lo) / (hi - lo)).clamp(0.0, 1.0);
  }
}
