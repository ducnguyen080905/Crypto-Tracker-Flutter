import 'package:crytoapp/models/Cryptocurrency.dart';

/// Coin xu hướng từ `/search/trending` (giá và % thay đổi 24h đều theo USD).
class TrendingCoin {
  final String id;
  final String name;
  final String symbol;
  final String image;
  final int? rank;
  final double? price;
  final double? change24;

  const TrendingCoin({
    required this.id,
    required this.name,
    required this.symbol,
    required this.image,
    required this.rank,
    required this.price,
    required this.change24,
  });

  static TrendingCoin? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final dynamic item = raw['item'];
    if (item is! Map) return null;
    final String id = item['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final dynamic data = item['data'];
    double? price;
    double? change;
    if (data is Map) {
      price = CryptoCurrency.parseDouble(data['price']);
      final dynamic pct = data['price_change_percentage_24h'];
      if (pct is Map) change = CryptoCurrency.parseDouble(pct['usd']);
    }
    final dynamic rank = item['market_cap_rank'];
    return TrendingCoin(
      id: id,
      name: item['name']?.toString() ?? id,
      symbol: item['symbol']?.toString() ?? '',
      image: (item['small'] ?? item['thumb'] ?? '').toString(),
      rank: rank is num ? rank.toInt() : null,
      price: price,
      change24: change,
    );
  }
}
