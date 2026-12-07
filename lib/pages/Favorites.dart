import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/pages/SearchPage.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/widgets/coin_list_tile.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class Favorites extends StatelessWidget {
  const Favorites({super.key});

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final List<CryptoCurrency> favorites = market.favorites;

    if (market.isLoading && market.markets.isEmpty) {
      return const LoadingState(itemCount: 5);
    }

    if (favorites.isEmpty) {
      return EmptyState(
        icon: Icons.star_outline_rounded,
        title: 'Danh sách theo dõi đang trống',
        message:
            'Chạm vào biểu tượng ngôi sao cạnh mỗi đồng coin hoặc tìm kiếm để thêm vào danh sách theo dõi.',
        actionLabel: 'Tìm coin để thêm',
        onAction: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SearchPage()),
        ),
      );
    }

    final changes = favorites
        .map((c) => c.priceChangePercentage24)
        .whereType<double>()
        .toList();
    final double? avgChange = changes.isEmpty
        ? null
        : changes.reduce((a, b) => a + b) / changes.length;

    CryptoCurrency? best;
    for (final c in favorites) {
      if (c.priceChangePercentage24 == null) continue;
      if (best == null ||
          c.priceChangePercentage24! > best.priceChangePercentage24!) {
        best = c;
      }
    }

    return RefreshIndicator(
      onRefresh: () => market.fetchData(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.l),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Đang theo dõi',
                            style: AppText.caption(context, size: 12)),
                        const SizedBox(height: 4),
                        Text('${favorites.length} đồng coin',
                            style: AppText.title(context, size: 17)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('TB 24h', style: AppText.caption(context, size: 12)),
                      const SizedBox(height: 4),
                      ChangeBadge(value: avgChange, fontSize: 12.5),
                    ],
                  ),
                  if (best != null) ...[
                    const SizedBox(width: AppSpacing.m),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Mạnh nhất',
                            style: AppText.caption(context, size: 12)),
                        const SizedBox(height: 4),
                        Text(best.symbolUpper,
                            style: AppText.title(context, size: 14)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
            child: SectionHeader(
              title: 'Danh sách của bạn (USD)',
              actionLabel: '+ Thêm coin',
              onAction: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SearchPage()),
              ),
            ),
          ),
          for (final coin in favorites) CoinListTile(coin: coin),
          if (market.favoriteCount > favorites.length)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.l),
              child: Text(
                'Đang đồng bộ thêm ${market.favoriteCount - favorites.length} đồng coin...',
                style: AppText.caption(context),
              ),
            ),
        ],
      ),
    );
  }
}
