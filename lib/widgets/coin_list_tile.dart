import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/pages/DetailPage.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/widgets/charts/sparkline.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void openCoinDetail(BuildContext context, String id) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => DetailsPage(id: id)),
  );
}

/// Một dòng coin: sao theo dõi, logo, tên/ký hiệu, sparkline, giá USD, % 24h.
class CoinListTile extends StatelessWidget {
  final CryptoCurrency coin;
  final bool showRank;
  final VoidCallback? onTap;

  const CoinListTile(
      {super.key, required this.coin, this.showRank = true, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final market = context.watch<MarketProvider>();
    final bool fav = market.isFavorite(coin.id);

    return InkWell(
      onTap: onTap ?? () => openCoinDetail(context, coin.id),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.l, vertical: AppSpacing.m),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.6))),
        ),
        child: LayoutBuilder(builder: (context, c) {
          final bool compact = c.maxWidth < 340;
          return Row(
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: fav ? 'Bỏ theo dõi' : 'Theo dõi',
                  icon: Icon(
                    fav ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 20,
                    color: fav ? AppColors.warning : p.textSecondary,
                  ),
                  onPressed: () => market.toggleFavorite(coin.id),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              CoinAvatar(imageUrl: coin.image, fallbackText: coin.symbol),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(coin.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title(context, size: 15)),
                    const SizedBox(height: 2),
                    Text(
                      showRank && coin.marketCapRank != null
                          ? '#${coin.marketCapRank} · ${coin.symbolUpper}'
                          : coin.symbolUpper,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption(context),
                    ),
                  ],
                ),
              ),
              if (!compact && coin.sparkline.length > 1) ...[
                const SizedBox(width: AppSpacing.s),
                Sparkline(values: coin.sparkline),
                const SizedBox(width: AppSpacing.m),
              ] else
                const SizedBox(width: AppSpacing.s),
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 84, maxWidth: compact ? 100 : 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(CurrencyFormatter.usd(coin.currentPrice),
                          style: AppText.number(context, size: 15)),
                    ),
                    const SizedBox(height: 4),
                    ChangeBadge(value: coin.priceChangePercentage24),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Thẻ coin nhỏ dùng trong danh sách cuộn ngang (Trending / Gainers / Losers).
class CoinMiniCard extends StatelessWidget {
  final String name;
  final String symbol;
  final String image;
  final double? price;
  final double? change;
  final VoidCallback onTap;

  const CoinMiniCard({
    super.key,
    required this.name,
    required this.symbol,
    required this.image,
    required this.price,
    required this.change,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 142,
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CoinAvatar(imageUrl: image, fallbackText: symbol, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(symbol.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title(context, size: 14)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(CurrencyFormatter.usd(price),
                    style: AppText.number(context, size: 15)),
              ),
              const SizedBox(height: 4),
              ChangeBadge(value: change, filled: false, fontSize: 12.5),
            ],
          ),
        ),
      ),
    );
  }
}
