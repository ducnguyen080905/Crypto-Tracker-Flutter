import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/ai_service.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/services/crypto_com_service.dart';
import 'package:crytoapp/utils/chart_math.dart';
import 'package:crytoapp/utils/market_stats.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChartMath & GraphPoint', () {
    test('niceTicks handles normal and flat ranges', () {
      final ticks = ChartMath.niceTicks(63000, 65500, 5);
      expect(ticks.length, greaterThanOrEqualTo(2));
      expect(ticks.first, lessThanOrEqualTo(63000));
      expect(ticks.last, greaterThanOrEqualTo(65500));

      final flat = ChartMath.niceTicks(100, 100, 4);
      expect(flat.length, greaterThanOrEqualTo(2));
      expect(flat.last, greaterThan(flat.first));
    });

    test('GraphPoint.tryParse rejects null, NaN, and negative prices', () {
      expect(GraphPoint.tryParse([1700000000000, 64000]), isNotNull);
      expect(GraphPoint.tryParse([1700000000000, -1]), isNull);
      expect(GraphPoint.tryParse([1700000000000, double.nan]), isNull);
      expect(GraphPoint.tryParse([1700000000000, null]), isNull);
      expect(GraphPoint.tryParse('invalid'), isNull);
    });

    test('ChartTimeframe.h1 keeps only last hour of points', () {
      final base = DateTime(2026, 1, 1, 10, 0);
      final pts = [
        GraphPoint(date: base, price: 100),
        GraphPoint(date: base.add(const Duration(hours: 2)), price: 102),
        GraphPoint(
            date: base.add(const Duration(hours: 2, minutes: 30)), price: 104),
      ];
      final trimmed = ChartTimeframe.h1.apply(pts);
      expect(trimmed.length, 2);
      expect(trimmed.first.price, 102);
    });
  });

  group('SignalAnalyzer & MarketStats', () {
    test('recommends buy only with transparent positive indicators', () {
      final bullish = CryptoCurrency(
        id: 'solana',
        symbol: 'sol',
        name: 'Solana',
        image: '',
        currentPrice: 180,
        marketCap: 80e9,
        marketCapRank: 5,
        totalVolume: 10e9, // 12.5% -> +1 liquidity
        high24: 182,
        low24: 165, // pos ~0.88 -> +1 range
        priceChange24: 8,
        priceChangePercentage24: 4.6, // +1 momentum 24h
        circulatingSupply: 440e6,
        ath: 260,
        atl: 0.5,
        sparkline: List.generate(20, (i) => 150 + i * 1.2), // +1 7d trend
      );
      final analysis = SignalAnalyzer.analyze(bullish);
      expect(analysis.verdict, SignalVerdict.buy);
      expect(analysis.score, greaterThanOrEqualTo(SignalAnalyzer.buyThreshold));
      expect(analysis.summary, contains('chỉ báo ủng hộ'));
      expect(analysis.factors, isNotEmpty);
    });

    test('handles insufficient market data safely', () {
      const empty = CryptoCurrency(
        id: 'x',
        symbol: 'x',
        name: 'X',
        image: '',
        currentPrice: null,
        marketCap: null,
        marketCapRank: null,
        totalVolume: null,
        high24: null,
        low24: null,
        priceChange24: null,
        priceChangePercentage24: null,
        circulatingSupply: null,
        ath: null,
        atl: null,
      );
      final analysis = SignalAnalyzer.analyze(empty);
      expect(analysis.hasEnoughData, isFalse);
      expect(analysis.verdict, SignalVerdict.watch);
    });

    test('MarketStats computes total cap, volume, and BTC dominance', () {
      final btc = CryptoCurrency(
        id: 'bitcoin',
        symbol: 'btc',
        name: 'Bitcoin',
        image: '',
        currentPrice: 60000,
        marketCap: 1200e9,
        marketCapRank: 1,
        totalVolume: 30e9,
        high24: 61000,
        low24: 59000,
        priceChange24: 600,
        priceChangePercentage24: 1.0,
        circulatingSupply: 19.7e6,
        ath: 100000,
        atl: 67,
      );
      final eth = CryptoCurrency(
        id: 'ethereum',
        symbol: 'eth',
        name: 'Ethereum',
        image: '',
        currentPrice: 3000,
        marketCap: 400e9,
        marketCapRank: 2,
        totalVolume: 15e9,
        high24: 3100,
        low24: 2950,
        priceChange24: -30,
        priceChangePercentage24: -1.0,
        circulatingSupply: 120e6,
        ath: 4800,
        atl: 0.4,
      );
      final stats = MarketStats.from([btc, eth]);
      expect(stats.totalMarketCap, closeTo(1600e9, 1));
      expect(stats.totalVolume, closeTo(45e9, 1));
      expect(stats.btcDominance, closeTo(75.0, 1e-6));
      expect(stats.upCount, 1);
      expect(stats.downCount, 1);
    });

    test('AIService.predict returns USD forecast and non-empty basis', () async {
      final coin = CryptoCurrency(
        id: 'bitcoin',
        symbol: 'btc',
        name: 'Bitcoin',
        image: '',
        currentPrice: 65000,
        marketCap: 1.2e12,
        marketCapRank: 1,
        totalVolume: 30e9,
        high24: 66000,
        low24: 64000,
        priceChange24: 1000,
        priceChangePercentage24: 1.56,
        circulatingSupply: 19.8e6,
        ath: 100000,
        atl: 67.8,
        sparkline: List.generate(20, (i) => 61000 + i * 200),
      );
      final pts = List.generate(
        20,
        (i) => GraphPoint(
          date: DateTime(2026, 1, 1).add(Duration(hours: i)),
          price: 63000 + i * 100,
        ),
      );
      final pred = await AIService.predict(coin, pts);
      expect(pred.upProb + pred.downProb + pred.sidewaysProb, closeTo(100, 0.1));
      expect(pred.targetPrice, greaterThan(0));
      expect(pred.rangeHigh, greaterThanOrEqualTo(pred.rangeLow));
      expect(pred.basis, isNotEmpty);
    });

    test('CryptoTicker.tryParse parses USD/USDT pairs and ignores BTC pairs', () {
      final sol = CryptoTicker.tryParse({
        'i': 'SOL_USD',
        'a': '72.92',
        'h': '73.24',
        'l': '69.87',
        'c': '0.0244',
        'vv': '19104657.35',
        't': 1794900525648,
      });
      expect(sol, isNotNull);
      expect(sol!.baseSymbol, 'SOL');
      expect(sol.instrumentName, 'SOL_USD');
      expect(sol.price, 72.92);
      expect(sol.changePercent24, closeTo(2.44, 1e-6));
      expect(sol.high24, 73.24);
      expect(sol.low24, 69.87);

      expect(
        CryptoTicker.tryParse({'i': 'ETH_BTC', 'a': '0.028'}),
        isNull,
      );
    });
  });
}
