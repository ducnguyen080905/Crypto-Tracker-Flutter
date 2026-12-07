import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/pages/SearchPage.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/market_stats.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:crytoapp/widgets/app_inputs.dart';
import 'package:crytoapp/widgets/coin_list_tile.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:crytoapp/widgets/signal_basis_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum MarketFilter { all, aiBuy, gainers, losers }

extension on MarketFilter {
  String get label {
    switch (this) {
      case MarketFilter.all:
        return 'Tất cả';
      case MarketFilter.aiBuy:
        return 'Đề xuất mua';
      case MarketFilter.gainers:
        return 'Tăng mạnh';
      case MarketFilter.losers:
        return 'Giảm mạnh';
    }
  }
}

class Markets extends StatefulWidget {
  final VoidCallback? onOpenWatchlist;
  final VoidCallback? onOpenAI;

  const Markets({super.key, this.onOpenWatchlist, this.onOpenAI});

  @override
  State<Markets> createState() => _MarketsState();
}

class _MarketsState extends State<Markets> {
  MarketFilter _filter = MarketFilter.all;

  List<CryptoCurrency> _applyFilter(List<CryptoCurrency> all) {
    switch (_filter) {
      case MarketFilter.all:
        return all;
      case MarketFilter.aiBuy:
        final scored = <(CryptoCurrency, SignalAnalysis)>[];
        for (final c in all) {
          final analysis = SignalAnalyzer.analyze(c);
          if (analysis.verdict == SignalVerdict.buy) {
            scored.add((c, analysis));
          }
        }
        scored.sort((a, b) {
          final cmp = b.$2.score.compareTo(a.$2.score);
          if (cmp != 0) return cmp;
          return (b.$1.priceChangePercentage24 ?? 0)
              .compareTo(a.$1.priceChangePercentage24 ?? 0);
        });
        return scored.map((e) => e.$1).toList();
      case MarketFilter.gainers:
        return MarketStats.gainers(all, all.length);
      case MarketFilter.losers:
        return MarketStats.losers(all, all.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();

    if (market.isLoading && market.markets.isEmpty) {
      return const LoadingState();
    }

    if (market.markets.isEmpty) {
      return ErrorState(
        message: market.errorMessage ?? 'Không có dữ liệu thị trường.',
        onRetry: () => market.fetchData(force: true),
      );
    }

    final all = market.markets;
    final stats = MarketStats.from(all);
    final filtered = _applyFilter(all);
    final favs = market.favorites;

    return RefreshIndicator(
      onRefresh: () => market.fetchData(force: true),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.s),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (market.isStale && market.errorMessage != null) ...[
                  InfoBanner(
                    message:
                        '${market.errorMessage} Đang hiển thị dữ liệu đã lưu.',
                  ),
                  const SizedBox(height: AppSpacing.m),
                ],

                // 1. Ô tìm kiếm mở SearchPage
                AppSearchField(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SearchPage()),
                  ),
                ),
                const SizedBox(height: AppSpacing.m),

                // 2. Tổng quan thị trường (USD thực tế)
                _MarketOverviewCard(
                  stats: stats,
                  isLive: market.isLiveExchangeConnected,
                  onOpenAI: widget.onOpenAI,
                ),
                const SizedBox(height: AppSpacing.l),

                // 3. Xu hướng (Trending từ API)
                if (market.trending.isNotEmpty) ...[
                  const SectionHeader(title: 'Xu hướng 24h'),
                  SizedBox(
                    height: 108,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: market.trending.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.s),
                      itemBuilder: (_, i) {
                        final t = market.trending[i];
                        return CoinMiniCard(
                          name: t.name,
                          symbol: t.symbol,
                          image: t.image,
                          price: t.price,
                          change: t.change24,
                          onTap: () => openCoinDetail(context, t.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.l),
                ],

                // 4. Danh mục theo dõi nhanh
                if (favs.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Theo dõi (${favs.length})',
                    actionLabel: 'Xem tất cả',
                    onAction: widget.onOpenWatchlist,
                  ),
                  SizedBox(
                    height: 108,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: favs.length.clamp(0, 10),
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.s),
                      itemBuilder: (_, i) {
                        final c = favs[i];
                        return CoinMiniCard(
                          name: c.name,
                          symbol: c.symbol,
                          image: c.image,
                          price: c.currentPrice,
                          change: c.priceChangePercentage24,
                          onTap: () => openCoinDetail(context, c.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.l),
                ],

                // 5. Bộ lọc danh sách thị trường
                const SectionHeader(title: 'Thị trường (USD)'),
                FilterChips<MarketFilter>(
                  values: MarketFilter.values,
                  selected: _filter,
                  labelOf: (f) => f.label,
                  onChanged: (f) => setState(() => _filter = f),
                ),

                // Giải thích tiêu chí khi lọc "Đề xuất mua"
                if (_filter == MarketFilter.aiBuy) ...[
                  const SizedBox(height: AppSpacing.m),
                  InfoBanner(
                    color: AppColors.accent,
                    icon: Icons.analytics_outlined,
                    message:
                        'Các đồng đạt điểm định lượng ≥ +${SignalAnalyzer.buyThreshold} '
                        '(từ động lượng 24h, xu hướng 7 ngày, vị trí biên độ 24h, thanh khoản và RSI). '
                        'Chạm "Xem cơ sở" ở từng đồng để kiểm tra số liệu chi tiết.',
                  ),
                ],
                const SizedBox(height: AppSpacing.s),
              ]),
            ),
          ),

          if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.filter_alt_off_outlined,
                title: _filter == MarketFilter.aiBuy
                    ? 'Chưa có đồng nào đạt ngưỡng đề xuất mua'
                    : 'Không có dữ liệu phù hợp',
                message: _filter == MarketFilter.aiBuy
                    ? 'Hiện chưa có đồng nào đạt từ +${SignalAnalyzer.buyThreshold} điểm trở lên trên các chỉ báo kỹ thuật.'
                    : null,
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final coin = filtered[i];
                  if (_filter != MarketFilter.aiBuy) {
                    return CoinListTile(coin: coin);
                  }
                  final analysis = SignalAnalyzer.analyze(coin);
                  return _RecommendedCoinRow(coin: coin, analysis: analysis);
                },
                childCount: filtered.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
        ],
      ),
    );
  }
}

class _RecommendedCoinRow extends StatelessWidget {
  final CryptoCurrency coin;
  final SignalAnalysis analysis;

  const _RecommendedCoinRow({required this.coin, required this.analysis});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final posNames =
        analysis.factors.where((f) => f.score > 0).map((f) => '${f.name} (${f.value})').join(' · ');

    return Column(
      children: [
        CoinListTile(coin: coin),
        InkWell(
          onTap: () => showSignalBasisSheet(context, coin),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.s),
            decoration: BoxDecoration(
              color: p.surfaceAlt.withValues(alpha: 0.55),
              border: Border(
                  bottom: BorderSide(color: p.border.withValues(alpha: 0.7))),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    size: 15, color: AppColors.success),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Cơ sở (+${analysis.score}): $posNames',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(context, size: 11.5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Xem cơ sở',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MarketOverviewCard extends StatelessWidget {
  final MarketStats stats;
  final bool isLive;
  final VoidCallback? onOpenAI;

  const _MarketOverviewCard({
    required this.stats,
    this.isLive = false,
    this.onOpenAI,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final double ratio = (stats.upRatio / 100).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isLive) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  isLive
                      ? 'Live · Crypto.com & CoinGecko (USD)'
                      : 'Tổng quan Top ${stats.coinCount} (USD)',
                  style: AppText.caption(context, size: 12),
                ),
              ),
              if (onOpenAI != null)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onOpenAI,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_outlined,
                            size: 14, color: AppColors.accent),
                        const SizedBox(width: 4),
                        Text(
                          'AI Insight',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: _MetricCell(
                  label: 'Vốn hóa',
                  value: CurrencyFormatter.compactUsd(stats.totalMarketCap),
                ),
              ),
              Expanded(
                child: _MetricCell(
                  label: 'KL 24h',
                  value: CurrencyFormatter.compactUsd(stats.totalVolume),
                ),
              ),
              Expanded(
                child: _MetricCell(
                  label: 'BTC Dom.',
                  value: stats.btcDominance == null
                      ? CurrencyFormatter.placeholder
                      : '${stats.btcDominance!.toStringAsFixed(1)}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${stats.upCount} tăng · ${stats.downCount} giảm',
                style: AppText.caption(context, size: 11.5),
              ),
              Text(
                'TB 24h: ${CurrencyFormatter.percent(stats.avgChange)}',
                style: AppText.number(
                  context,
                  size: 11.5,
                  color: AppColors.change(stats.avgChange),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: AppColors.danger.withValues(alpha: 0.75),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.success),
            ),
          ),
          if (stats.topGainer != null && stats.topLoser != null) ...[
            const SizedBox(height: AppSpacing.s),
            Divider(color: p.border.withValues(alpha: 0.6)),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tăng nhất: ${stats.topGainer!.symbolUpper} (${CurrencyFormatter.percent(stats.topGainer!.priceChangePercentage24)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(context, size: 11.5)
                        .copyWith(color: AppColors.success),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Giảm nhất: ${stats.topLoser!.symbolUpper} (${CurrencyFormatter.percent(stats.topLoser!.priceChangePercentage24)})',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(context, size: 11.5)
                        .copyWith(color: AppColors.danger),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption(context, size: 11.5)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: AppText.number(context, size: 15)),
        ),
      ],
    );
  }
}
