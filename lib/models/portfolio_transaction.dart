import 'dart:convert';

enum TransactionType { buy, sell }

/// Giao dịch trong danh mục (lưu cục bộ trên thiết bị). Giá tính bằng USD.
class PortfolioTransaction {
  final String id;
  final String coinId;
  final String symbol;
  final String name;
  final String image;
  final TransactionType type;
  final double quantity;
  final double pricePerUnit;
  final DateTime timestamp;

  const PortfolioTransaction({
    required this.id,
    required this.coinId,
    required this.symbol,
    required this.name,
    required this.image,
    required this.type,
    required this.quantity,
    required this.pricePerUnit,
    required this.timestamp,
  });

  double get total => quantity * pricePerUnit;

  Map<String, dynamic> toJson() => {
        'id': id,
        'coinId': coinId,
        'symbol': symbol,
        'name': name,
        'image': image,
        'type': type.name,
        'quantity': quantity,
        'pricePerUnit': pricePerUnit,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  static PortfolioTransaction? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final double q = (raw['quantity'] as num).toDouble();
      final double p = (raw['pricePerUnit'] as num).toDouble();
      if (!q.isFinite || !p.isFinite || q <= 0 || p < 0) return null;
      final String coinId = raw['coinId'].toString();
      if (coinId.isEmpty) return null;
      return PortfolioTransaction(
        id: raw['id'].toString(),
        coinId: coinId,
        symbol: raw['symbol']?.toString() ?? '',
        name: raw['name']?.toString() ?? coinId,
        image: raw['image']?.toString() ?? '',
        type: raw['type'] == 'sell' ? TransactionType.sell : TransactionType.buy,
        quantity: q,
        pricePerUnit: p,
        timestamp:
            DateTime.fromMillisecondsSinceEpoch((raw['timestamp'] as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }

  static String encodeList(List<PortfolioTransaction> list) =>
      jsonEncode(list.map((e) => e.toJson()).toList());

  static List<PortfolioTransaction> decodeList(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final dynamic decoded = jsonDecode(source);
      if (decoded is! List) return [];
      return decoded
          .map(tryFromJson)
          .whereType<PortfolioTransaction>()
          .toList();
    } catch (_) {
      return [];
    }
  }
}
