import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/ai_service.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/market_stats.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:crytoapp/widgets/coin_list_tile.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:crytoapp/widgets/signal_basis_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class _AIMessage {
  final bool isUser;
  final String title;
  final String content;
  final String? sourceTag;

  const _AIMessage({
    required this.isUser,
    required this.title,
    required this.content,
    this.sourceTag,
  });
}

class AIAssistantPage extends StatefulWidget {
  const AIAssistantPage({super.key});

  @override
  State<AIAssistantPage> createState() => _AIAssistantPageState();
}

class _AIAssistantPageState extends State<AIAssistantPage> {
  final TextEditingController _promptController = TextEditingController();
  final List<_AIMessage> _messages = [];
  bool _thinking = false;

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  void _sendPrompt(String rawPrompt, List<CryptoCurrency> markets) {
    final query = rawPrompt.trim();
    if (query.isEmpty || _thinking) return;
    _promptController.clear();

    setState(() {
      _messages.insert(
        0,
        _AIMessage(isUser: true, title: 'Bạn', content: query),
      );
    });

    if (AIService.hasKey) {
      _askGemini(query, markets);
    } else {
      _runLocalAnswer(query, markets);
    }
  }

  Future<void> _askGemini(String query, List<CryptoCurrency> markets) async {
    setState(() => _thinking = true);
    try {
      final answer = await AIService.chat(query, markets);
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.insert(
          0,
          _AIMessage(
            isUser: false,
            title: 'Phân tích AI',
            content: answer,
            sourceTag: 'Gemini AI · USD',
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _thinking = false);
      _runLocalAnswer(query, markets);
    }
  }

  void _runLocalAnswer(String query, List<CryptoCurrency> markets) {
    if (markets.isEmpty) {
      setState(() {
        _messages.insert(
          0,
          const _AIMessage(
            isUser: false,
            title: 'Chưa có dữ liệu',
            content: 'Chưa tải được dữ liệu thị trường USD để phân tích.',
            sourceTag: 'Phân tích cục bộ',
          ),
        );
      });
      return;
    }

    final lower = query.toLowerCase();
    final stats = MarketStats.from(markets);

    CryptoCurrency? matchedCoin;
    for (final c in markets) {
      final sym = c.symbol.toLowerCase();
      final name = c.name.toLowerCase();
      if (lower == sym ||
          lower == name ||
          lower.contains(' $sym ') ||
          lower.endsWith(' $sym') ||
          lower.startsWith('$sym ') ||
          (name.length >= 3 && lower.contains(name))) {
        matchedCoin = c;
        break;
      }
    }

    String title = 'Tổng quan thị trường (USD)';
    String body = '';

    if (lower.contains('so sánh') && markets.length >= 2) {
      final btc = markets[0];
      final eth = markets[1];
      final btcA = SignalAnalyzer.analyze(btc);
      final ethA = SignalAnalyzer.analyze(eth);
      title = 'So sánh ${btc.symbolUpper} vs ${eth.symbolUpper}';
      body =
          '• ${btc.name} (${btc.symbolUpper}): ${CurrencyFormatter.usd(btc.currentPrice)} '
          '(${CurrencyFormatter.percent(btc.priceChangePercentage24)}), '
          'vốn hóa ${CurrencyFormatter.compactUsd(btc.marketCap)} → ${btcA.verdictLabel} (${btcA.summary})\n\n'
          '• ${eth.name} (${eth.symbolUpper}): ${CurrencyFormatter.usd(eth.currentPrice)} '
          '(${CurrencyFormatter.percent(eth.priceChangePercentage24)}), '
          'vốn hóa ${CurrencyFormatter.compactUsd(eth.marketCap)} → ${ethA.verdictLabel} (${ethA.summary})\n\n'
          'Lưu ý: Số liệu trực tiếp từ CoinGecko (USD), chỉ để tham khảo.';
    } else if (matchedCoin != null) {
      final a = SignalAnalyzer.analyze(matchedCoin);
      title = '${matchedCoin.name} (${matchedCoin.symbolUpper}) — ${a.verdictLabel}';
      final lines = a.factors
          .map((f) => '• ${f.name} (${f.value}): ${f.reason}')
          .join('\n');
      body =
          'Giá hiện tại: ${CurrencyFormatter.usd(matchedCoin.currentPrice)} '
          '(${CurrencyFormatter.percent(matchedCoin.priceChangePercentage24)})\n'
          'Kết luận định lượng: ${a.verdictLabel} (điểm ${a.score >= 0 ? "+${a.score}" : a.score})\n'
          'Cơ sở đánh giá:\n$lines\n\n'
          'Lưu ý: Chỉ mang tính tham khảo, không phải lời khuyên đầu tư.';
    } else if (lower.contains('đề xuất') ||
        lower.contains('mua') ||
        lower.contains('cơ sở')) {
      final buys = <(CryptoCurrency, SignalAnalysis)>[];
      for (final c in markets) {
        final a = SignalAnalyzer.analyze(c);
        if (a.verdict == SignalVerdict.buy) buys.add((c, a));
      }
      buys.sort((a, b) => b.$2.score.compareTo(a.$2.score));
      title = 'Đề xuất mua & cơ sở định lượng';
      if (buys.isEmpty) {
        body =
            'Hiện không có đồng nào trong Top ${markets.length} đạt ngưỡng ≥ +${SignalAnalyzer.buyThreshold} điểm trên các chỉ báo kỹ thuật.\n'
            'Độ rộng hiện tại: ${stats.upCount} tăng / ${stats.downCount} giảm.';
      } else {
        final topBuys = buys.take(4).map((e) {
          final c = e.$1;
          final a = e.$2;
          final pos = a.factors
              .where((f) => f.score > 0)
              .map((f) => '${f.name}: ${f.value}')
              .join(', ');
          return '• ${c.name} (${c.symbolUpper}) — ${CurrencyFormatter.usd(c.currentPrice)} '
              '(+${a.score} điểm)\n  Cơ sở: $pos';
        }).join('\n\n');
        body =
            'Tiêu chí: Tổng điểm ≥ +${SignalAnalyzer.buyThreshold} từ 5 chỉ báo (Động lượng 24h, Xu hướng 7D, Vị trí biên độ 24h, Thanh khoản, RSI).\n\n'
            '$topBuys\n\n'
            'Lưu ý: Đây là sàng lọc định lượng tham khảo, không phải lời khuyên đầu tư.';
      }
    } else if (lower.contains('top') || lower.contains('tăng')) {
      final top3 = MarketStats.gainers(markets, 3);
      title = 'Top 3 tăng giá 24h (USD)';
      body = top3
          .map((c) =>
              '• ${c.name} (${c.symbolUpper}): ${CurrencyFormatter.usd(c.currentPrice)} (${CurrencyFormatter.percent(c.priceChangePercentage24)})')
          .join('\n');
    } else {
      title = 'Báo cáo nhanh thị trường (USD)';
      body =
          '• Vốn hóa Top ${stats.coinCount}: ${CurrencyFormatter.compactUsd(stats.totalMarketCap)}\n'
          '• Khối lượng 24h: ${CurrencyFormatter.compactUsd(stats.totalVolume)}\n'
          '• Độ rộng 24h: ${stats.upCount} tăng · ${stats.downCount} giảm (TB ${CurrencyFormatter.percent(stats.avgChange)})\n'
          '${stats.topGainer != null ? "• Tăng mạnh nhất: ${stats.topGainer!.name} (${CurrencyFormatter.percent(stats.topGainer!.priceChangePercentage24)})\n" : ""}'
          '\nBạn có thể nhập tên hoặc mã coin (vd: BTC, ETH, SOL) để xem điểm và cơ sở chi tiết.';
    }

    setState(() {
      _messages.insert(
        0,
        _AIMessage(
          isUser: false,
          title: title,
          content: body,
          sourceTag: 'Phân tích cục bộ · USD',
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    if (market.isLoading && market.markets.isEmpty) {
      return const LoadingState();
    }
    if (market.markets.isEmpty) {
      return ErrorState(
        message: market.errorMessage ?? 'Không có dữ liệu để phân tích.',
        onRetry: () => market.fetchData(force: true),
      );
    }

    final markets = market.markets;
    final stats = MarketStats.from(markets);

    final buyCandidates = <(CryptoCurrency, SignalAnalysis)>[];
    for (final c in markets) {
      final a = SignalAnalyzer.analyze(c);
      if (a.verdict == SignalVerdict.buy) {
        buyCandidates.add((c, a));
      }
    }
    buyCandidates.sort((a, b) {
      final cmp = b.$2.score.compareTo(a.$2.score);
      if (cmp != 0) return cmp;
      return (b.$1.priceChangePercentage24 ?? 0)
          .compareTo(a.$1.priceChangePercentage24 ?? 0);
    });
    final displayedCandidates = buyCandidates.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xl),
      children: [
        // 1. DỮ LIỆU THỊ TRƯỜNG THỰC TẾ
        const SectionHeader(title: 'Dữ liệu thị trường thực tế (USD)'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Badge(label: 'Dữ liệu CoinGecko', color: AppColors.success),
                  const Spacer(),
                  Text(
                    'Top ${stats.coinCount}',
                    style: AppText.caption(context, size: 12),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
              Row(
                children: [
                  Expanded(
                    child: _StatMini(
                      label: 'Vốn hóa',
                      value: CurrencyFormatter.compactUsd(stats.totalMarketCap),
                    ),
                  ),
                  Expanded(
                    child: _StatMini(
                      label: 'KL 24h',
                      value: CurrencyFormatter.compactUsd(stats.totalVolume),
                    ),
                  ),
                  Expanded(
                    child: _StatMini(
                      label: 'Tăng / Giảm',
                      value: '${stats.upCount} / ${stats.downCount}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (stats.upRatio / 100).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppColors.danger.withValues(alpha: 0.75),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.success),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Biến động TB 24h: ${CurrencyFormatter.percent(stats.avgChange)}'
                '${stats.btcDominance != null ? " · BTC Dom ${stats.btcDominance!.toStringAsFixed(1)}%" : ""}',
                style: AppText.caption(context, size: 12),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.xl),

        // 2. ĐỀ XUẤT MUA & CƠ SỞ MINH BẠCH
        const SectionHeader(title: 'Đề xuất mua & cơ sở đánh giá'),
        InfoBanner(
          color: AppColors.accent,
          icon: Icons.rule_rounded,
          message:
              'Cách chọn: chấm 5 chỉ báo kỹ thuật từ dữ liệu USD (+1 ủng hộ, 0 trung tính, -1 cảnh báo). '
              'Đồng đạt tổng điểm ≥ +${SignalAnalyzer.buyThreshold} được đưa vào danh sách theo dõi mua.',
        ),
        const SizedBox(height: AppSpacing.m),

        if (displayedCandidates.isEmpty)
          const AppCard(
            child: Text(
              'Hiện không có đồng coin nào đạt đủ điều kiện ≥ +2 điểm trên các chỉ báo kỹ thuật.',
            ),
          )
        else
          for (final entry in displayedCandidates) ...[
            _BuyBasisCard(coin: entry.$1, analysis: entry.$2),
            const SizedBox(height: AppSpacing.m),
          ],

        const SizedBox(height: AppSpacing.l),

        // 3. TRỢ LÝ AI HỎI - ĐÁP
        Row(
          children: [
            Expanded(
              child: Text('Hỏi đáp AI', style: AppText.title(context)),
            ),
            _Badge(
              label: AIService.hasKey ? 'Gemini AI' : 'Định lượng cục bộ',
              color: AppColors.accent,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _QuickChip(
                  label: 'Đề xuất mua & cơ sở',
                  onTap: () => _sendPrompt('Đề xuất mua hôm nay và cơ sở', markets)),
              _QuickChip(
                  label: 'Phân tích BTC',
                  onTap: () => _sendPrompt('Phân tích BTC', markets)),
              _QuickChip(
                  label: 'So sánh BTC vs ETH',
                  onTap: () => _sendPrompt('So sánh BTC vs ETH', markets)),
              _QuickChip(
                  label: 'Top tăng 24h',
                  onTap: () => _sendPrompt('Top tăng 24h', markets)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _promptController,
                onSubmitted: (v) => _sendPrompt(v, markets),
                decoration: const InputDecoration(
                  hintText: 'Nhập mã coin (BTC, SOL...) hoặc câu hỏi...',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            FilledButton(
              onPressed: _thinking
                  ? null
                  : () => _sendPrompt(_promptController.text, markets),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
              ),
              child: _thinking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
            ),
          ],
        ),

        if (_messages.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          for (final msg in _messages.take(6)) ...[
            if (msg.isUser)
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Text(
                    msg.content,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.m),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(msg.title,
                                style: AppText.title(context, size: 14.5)),
                          ),
                          if (msg.sourceTag != null)
                            _Badge(
                              label: msg.sourceTag!,
                              color: context.palette.textSecondary,
                            ),
                        ],
                      ),
                      const Divider(height: 16),
                      Text(msg.content,
                          style: AppText.body(context, size: 13.5)),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }
}

class _BuyBasisCard extends StatelessWidget {
  final CryptoCurrency coin;
  final SignalAnalysis analysis;

  const _BuyBasisCard({required this.coin, required this.analysis});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final positives = analysis.factors.where((f) => f.score > 0).toList();
    final warnings = analysis.factors.where((f) => f.score < 0).toList();

    return AppCard(
      onTap: () => openCoinDetail(context, coin.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CoinAvatar(imageUrl: coin.image, fallbackText: coin.symbol, size: 34),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${coin.name} (${coin.symbolUpper})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title(context, size: 15)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(CurrencyFormatter.usd(coin.currentPrice),
                            style: AppText.number(context, size: 13.5)),
                        const SizedBox(width: 8),
                        ChangeBadge(
                          value: coin.priceChangePercentage24,
                          filled: false,
                          fontSize: 12.5,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _Badge(
                label: '${analysis.verdictLabel} (+${analysis.score})',
                color: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.m),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cơ sở đề xuất (${analysis.positives}/${analysis.scoredCount} chỉ báo ủng hộ):',
                  style: AppText.title(context, size: 12.5),
                ),
                const SizedBox(height: 6),
                for (final f in positives)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.add_circle_outline_rounded,
                            size: 14, color: AppColors.success),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${f.name} (${f.value}): ${f.reason}',
                            style: AppText.caption(context, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final f in warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            size: 14, color: AppColors.danger),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Lưu ý ${f.name} (${f.value}): ${f.reason}',
                            style: AppText.caption(context, size: 12)
                                .copyWith(color: AppColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => showSignalBasisSheet(context, coin),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text('Đủ ${analysis.factors.length} chỉ báo'),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => openCoinDetail(context, coin.id),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: const Text('Biểu đồ ›'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;

  const _StatMini({required this.label, required this.value});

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
          child: Text(value, style: AppText.number(context, size: 14)),
        ),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.s),
      child: ActionChip(
        label: Text(label, style: AppText.body(context, size: 12.5)),
        onPressed: onTap,
        backgroundColor: context.palette.surface,
        side: BorderSide(color: context.palette.border),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill)),
      ),
    );
  }
}
