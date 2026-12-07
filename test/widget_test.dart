import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:crytoapp/widgets/chart_panel.dart';
import 'package:crytoapp/widgets/charts/time_series_chart.dart';
import 'package:crytoapp/widgets/signal_basis_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ChartPanel renders loading, error retry, and USD chart states',
      (tester) async {
    bool retried = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: ChartPanel(
            state: const ChartState(
              status: ChartStatus.error,
              error: ApiException(ApiErrorType.noConnection),
            ),
            frames: ChartTimeframe.values,
            selected: ChartTimeframe.d1,
            onTimeframeChanged: (_) {},
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Không tải được biểu đồ'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(retried, isTrue);

    final pts = [
      GraphPoint(date: DateTime(2026, 1, 1, 10), price: 64000),
      GraphPoint(date: DateTime(2026, 1, 1, 11), price: 65200),
      GraphPoint(date: DateTime(2026, 1, 1, 12), price: 65500),
    ];

    // Also verify small width (<320px) does not overflow.
    await tester.binding.setSurfaceSize(const Size(280, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: ChartPanel(
            state: ChartState(status: ChartStatus.ready, points: pts),
            frames: ChartTimeframe.values,
            selected: ChartTimeframe.d1,
            onTimeframeChanged: (_) {},
            onRetry: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(TimeSeriesChart), findsOneWidget);
  });

  testWidgets('SignalBasisCard shows rationale factors for buy verdict',
      (tester) async {
    final coin = CryptoCurrency(
      id: 'bitcoin',
      symbol: 'btc',
      name: 'Bitcoin',
      image: '',
      currentPrice: 95420.5,
      marketCap: 1.8e12,
      marketCapRank: 1,
      totalVolume: 200e9,
      high24: 96000,
      low24: 90000,
      priceChange24: 4000,
      priceChangePercentage24: 4.38,
      circulatingSupply: 19.8e6,
      ath: 100000,
      atl: 67.81,
      sparkline: List.generate(20, (i) => 85000 + i * 500),
    );
    final analysis = SignalAnalyzer.analyze(coin);

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SignalBasisCard(coin: coin, analysis: analysis),
          ),
        ),
      ),
    );

    expect(find.text('Cơ sở đánh giá tín hiệu'), findsOneWidget);
    expect(find.text('Nghiêng về MUA (+3)'), findsOneWidget);
    expect(find.text('Động lượng 24h'), findsOneWidget);
    expect(find.text('+4.38%'), findsOneWidget);
  });
}
