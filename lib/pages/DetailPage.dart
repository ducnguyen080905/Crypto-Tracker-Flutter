import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:crytoapp/widgets/ai_prediction_card.dart';
import 'package:crytoapp/widgets/chart_panel.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:crytoapp/widgets/signal_basis_card.dart';
import 'package:crytoapp/widgets/stripe_checkout_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class DetailsPage extends StatefulWidget {
  final String id;

  const DetailsPage({super.key, required this.id});

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  ChartTimeframe _timeframe = ChartTimeframe.d1;
  bool _loadingCoin = false;
  String? _coinError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  @override
  void didUpdateWidget(covariant DetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _timeframe = ChartTimeframe.d1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
    }
  }

  Future<void> _initData() async {
    if (!mounted) return;
    final market = context.read<MarketProvider>();
    final graph = context.read<GraphProvider>();

    final existing = market.coinById(widget.id);
    if (existing != null) {
      graph.load(widget.id, _timeframe, exchangePair: existing.exchangePair);
      return;
    }

    setState(() {
      _loadingCoin = true;
      _coinError = null;
    });
    try {
      final fetched = await market.ensureCoin(widget.id);
      if (mounted) {
        graph.load(widget.id, _timeframe, exchangePair: fetched.exchangePair);
      }
    } on ApiException catch (e) {
      if (mounted) _coinError = e.userMessage;
    } catch (_) {
      if (mounted) _coinError = 'Không thể tải thông tin đồng coin.';
    } finally {
      if (mounted) setState(() => _loadingCoin = false);
    }
  }

  void _selectTimeframe(ChartTimeframe tf) {
    setState(() => _timeframe = tf);
    final coin = context.read<MarketProvider>().coinById(widget.id);
    context
        .read<GraphProvider>()
        .load(widget.id, tf, exchangePair: coin?.exchangePair);
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final graph = context.watch<GraphProvider>();
    final CryptoCurrency? coin = market.coinById(widget.id);
    final bool fav = market.isFavorite(widget.id);

    if (coin == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.id.toUpperCase())),
        body: _loadingCoin
            ? const InlineLoading(label: 'Đang tải thông tin coin...')
            : ErrorState(
                message: _coinError ?? 'Không tìm thấy dữ liệu đồng coin này.',
                onRetry: _initData,
              ),
      );
    }

    final chartState = graph.stateFor(widget.id, _timeframe);
    final analysis = SignalAnalyzer.analyze(coin);
    final double? pct = coin.priceChangePercentage24;
    final double? pos = coin.rangePosition;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CoinAvatar(imageUrl: coin.image, fallbackText: coin.symbol, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      coin.name,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title(context, size: 17),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    coin.symbolUpper,
                    style: AppText.caption(context, size: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (coin.marketCapRank != null)
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('#${coin.marketCapRank}',
                    style: AppText.caption(context, size: 12)),
              ),
            ),
          IconButton(
            tooltip: fav ? 'Bỏ theo dõi' : 'Theo dõi',
            onPressed: () => market.toggleFavorite(coin.id),
            icon: Icon(
              fav ? Icons.star_rounded : Icons.star_outline_rounded,
              color: fav ? AppColors.warning : context.palette.textSecondary,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            market.fetchData(force: true),
            graph.load(widget.id, _timeframe,
                exchangePair: coin.exchangePair, force: true),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xl),
          children: [
            // 1. Giá USD hiện tại + biến động 24h
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        coin.exchangePair != null
                            ? '${coin.symbolUpper} / USD · Crypto.com (${coin.exchangePair})'
                            : '${coin.symbolUpper} / USD · CoinGecko',
                        style: AppText.caption(context, size: 12),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          CurrencyFormatter.usd(coin.currentPrice),
                          style: AppText.price(context, size: 30),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ChangeBadge(value: pct, fontSize: 13.5),
                    if (coin.priceChange24 != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${CurrencyFormatter.usd(coin.priceChange24, showSign: true)} (24h)',
                        style: AppText.caption(context, size: 11.5),
                      ),
                    ],
                  ],
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.l),

            // 2. Biểu đồ giá USD theo khung thời gian
            ChartPanel(
              state: chartState,
              frames: ChartTimeframe.values,
              selected: _timeframe,
              onTimeframeChanged: _selectTimeframe,
              onRetry: () => graph.load(widget.id, _timeframe,
                  exchangePair: coin.exchangePair, force: true),
              height: 220,
            ),

            const SizedBox(height: AppSpacing.l),

            // 3. Biên độ giá 24h (Thấp / Cao USD)
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.m),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Thấp 24h', style: AppText.caption(context, size: 11.5)),
                          const SizedBox(height: 2),
                          Text(CurrencyFormatter.usd(coin.low24),
                              style: AppText.number(context, size: 13.5)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Cao 24h', style: AppText.caption(context, size: 11.5)),
                          const SizedBox(height: 2),
                          Text(CurrencyFormatter.usd(coin.high24),
                              style: AppText.number(context, size: 13.5)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: pos ?? 0.5,
                      minHeight: 6,
                      backgroundColor: context.palette.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.change(pct)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.l),

            // 4. Thông số thị trường (USD)
            const SectionHeader(title: 'Thông số thị trường'),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Vốn hóa (USD)',
                    value: CurrencyFormatter.compactUsd(coin.marketCap),
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: StatTile(
                    label: 'Khối lượng 24h',
                    value: CurrencyFormatter.compactUsd(coin.totalVolume),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Cung lưu hành',
                    value:
                        '${CurrencyFormatter.supply(coin.circulatingSupply)} ${coin.symbolUpper}',
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: StatTile(
                    label: 'Thứ hạng vốn hóa',
                    value: coin.marketCapRank != null
                        ? '#${coin.marketCapRank}'
                        : CurrencyFormatter.placeholder,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Đỉnh lịch sử (ATH)',
                    value: CurrencyFormatter.usd(coin.ath),
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: StatTile(
                    label: 'Đáy lịch sử (ATL)',
                    value: CurrencyFormatter.usd(coin.atl),
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.l),

            // 5. Cơ sở đánh giá tín hiệu (tại sao Mua / Quan sát / Thận trọng)
            SignalBasisCard(
              coin: coin,
              analysis: analysis,
              initiallyExpanded: true,
            ),

            const SizedBox(height: AppSpacing.l),

            // 6. Kịch bản AI 24h tới (USD)
            AIPredictionCard(
              key: ValueKey(widget.id),
              coin: coin,
              getPoints: () => graph.stateFor(widget.id, _timeframe).points,
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: Border(top: BorderSide(color: context.palette.border)),
        ),
        child: SafeArea(
          top: false,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF635BFF),
              foregroundColor: Colors.white,
            ),
            onPressed: () => StripeCheckoutSheet.show(context, coin: coin),
            icon: const Icon(Icons.credit_card_rounded, size: 19),
            label: Text('Mua ${coin.symbolUpper} qua Stripe (USD)'),
          ),
        ),
      ),
    );
  }
}
