import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:crytoapp/utils/portfolio_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

CryptoCurrency _coin(String id, String symbol, double price, double change24) {
  return CryptoCurrency(
    id: id,
    symbol: symbol,
    name: id,
    image: '',
    currentPrice: price,
    marketCap: 1e9,
    marketCapRank: 1,
    totalVolume: 1e8,
    high24: price * 1.05,
    low24: price * 0.95,
    priceChange24: change24,
    priceChangePercentage24: 5.0,
    circulatingSupply: 1e6,
    ath: price * 2,
    atl: price * 0.1,
  );
}

void main() {
  final t0 = DateTime(2026, 1, 1);
  final t1 = DateTime(2026, 1, 2);
  final t2 = DateTime(2026, 1, 3);

  group('PortfolioCalculator', () {
    test('computes average cost, realized PnL, unrealized PnL, and 24h change in USD',
        () {
      final txs = [
        PortfolioTransaction(
          id: '1',
          coinId: 'bitcoin',
          symbol: 'btc',
          name: 'Bitcoin',
          image: '',
          type: TransactionType.buy,
          quantity: 1.0,
          pricePerUnit: 60000,
          timestamp: t0,
        ),
        PortfolioTransaction(
          id: '2',
          coinId: 'bitcoin',
          symbol: 'btc',
          name: 'Bitcoin',
          image: '',
          type: TransactionType.buy,
          quantity: 1.0,
          pricePerUnit: 80000,
          timestamp: t1,
        ),
        PortfolioTransaction(
          id: '3',
          coinId: 'bitcoin',
          symbol: 'btc',
          name: 'Bitcoin',
          image: '',
          type: TransactionType.sell,
          quantity: 0.5,
          pricePerUnit: 90000,
          timestamp: t2,
        ),
      ];

      final prices = {
        'bitcoin': _coin('bitcoin', 'btc', 100000, 2000),
      };

      final summary = PortfolioCalculator.summarize(txs, prices);
      // Average cost = (60k + 80k)/2 = 70k. Sold 0.5 @ 90k -> realized = +10,000
      // Remaining = 1.5 BTC, cost basis = 105,000, current value = 150,000
      expect(summary.totalValue, closeTo(150000, 1e-6));
      expect(summary.totalCost, closeTo(105000, 1e-6));
      expect(summary.unrealizedPnl, closeTo(45000, 1e-6));
      expect(summary.realizedPnl, closeTo(10000, 1e-6));
      expect(summary.totalPnl, closeTo(55000, 1e-6));
      expect(summary.change24Value, closeTo(3000, 1e-6));
      expect(summary.allocation.first.share, closeTo(100.0, 1e-6));
    });

    test('validates sell consistency against chronological holdings', () {
      final valid = [
        PortfolioTransaction(
          id: '1',
          coinId: 'ethereum',
          symbol: 'eth',
          name: 'Ethereum',
          image: '',
          type: TransactionType.buy,
          quantity: 2,
          pricePerUnit: 3000,
          timestamp: t0,
        ),
        PortfolioTransaction(
          id: '2',
          coinId: 'ethereum',
          symbol: 'eth',
          name: 'Ethereum',
          image: '',
          type: TransactionType.sell,
          quantity: 1.5,
          pricePerUnit: 3200,
          timestamp: t1,
        ),
      ];
      expect(PortfolioCalculator.isConsistent(valid), isTrue);

      final oversell = [
        ...valid,
        PortfolioTransaction(
          id: '3',
          coinId: 'ethereum',
          symbol: 'eth',
          name: 'Ethereum',
          image: '',
          type: TransactionType.sell,
          quantity: 1.0,
          pricePerUnit: 3300,
          timestamp: t2,
        ),
      ];
      expect(PortfolioCalculator.isConsistent(oversell), isFalse);
    });

    test('builds combined portfolio value series in USD and returns null when missing coin series',
        () {
      final qty = {'bitcoin': 0.5, 'ethereum': 2.0};
      final series = {
        'bitcoin': [
          GraphPoint(date: t0, price: 60000),
          GraphPoint(date: t1, price: 62000),
        ],
        'ethereum': [
          GraphPoint(date: t0, price: 3000),
          GraphPoint(date: t1, price: 3100),
        ],
      };

      final result = PortfolioCalculator.buildValueSeries(qty, series);
      expect(result, isNotNull);
      expect(result!.length, 2);
      expect(result[0].price, closeTo(36000, 1e-6));
      expect(result[1].price, closeTo(37200, 1e-6));

      final missing = {'bitcoin': series['bitcoin']!};
      expect(PortfolioCalculator.buildValueSeries(qty, missing), isNull);
    });
  });
}
