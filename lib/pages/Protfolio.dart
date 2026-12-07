import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/providers/portfolio_provider.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/portfolio_calculator.dart';
import 'package:crytoapp/widgets/app_inputs.dart';
import 'package:crytoapp/widgets/chart_panel.dart';
import 'package:crytoapp/widgets/charts/allocation_donut.dart';
import 'package:crytoapp/widgets/charts/time_series_chart.dart';
import 'package:crytoapp/widgets/coin_list_tile.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:crytoapp/widgets/stripe_checkout_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  ChartTimeframe _timeframe = ChartTimeframe.d7;
  String _lastChartSignature = '';

  Map<String, String?> _pairMapFor(
      Iterable<String> ids, MarketProvider market) {
    return {for (final id in ids) id: market.coinById(id)?.exchangePair};
  }

  void _ensureChartsLoaded(
      Map<String, double> quantities, GraphProvider graph) {
    if (quantities.isEmpty) return;
    final ids = quantities.keys.toList()..sort();
    final sig = '${ids.join(",")}|${_timeframe.name}';
    if (sig == _lastChartSignature) return;
    _lastChartSignature = sig;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final market = context.read<MarketProvider>();
      market.trackCoins(ids);
      graph.loadMany(ids, _timeframe, exchangePairs: _pairMapFor(ids, market));
    });
  }

  void _reloadCharts(Map<String, double> quantities) {
    if (quantities.isEmpty) return;
    final ids = quantities.keys.toList();
    final market = context.read<MarketProvider>();
    context.read<GraphProvider>().loadMany(
          ids,
          _timeframe,
          exchangePairs: _pairMapFor(ids, market),
          force: true,
        );
  }

  ChartState _buildPortfolioChartState(
      Map<String, double> quantities, GraphProvider graph) {
    if (quantities.isEmpty) {
      return const ChartState(status: ChartStatus.ready);
    }
    bool anyLoading = false;
    final Map<String, List<GraphPoint>> series = {};

    for (final id in quantities.keys) {
      final st = graph.stateFor(id, _timeframe);
      if (st.status == ChartStatus.loading && !st.hasData) {
        anyLoading = true;
      }
      if (st.hasData) {
        series[id] = st.points;
      }
    }

    final combined = PortfolioCalculator.buildValueSeries(quantities, series);
    if (combined != null && combined.length >= 2) {
      return ChartState(
        status: anyLoading ? ChartStatus.loading : ChartStatus.ready,
        points: combined,
      );
    }
    if (anyLoading) {
      return const ChartState(status: ChartStatus.loading);
    }
    return const ChartState(status: ChartStatus.error);
  }

  Future<void> _openAddTransaction() async {
    final market = context.read<MarketProvider>();
    if (market.markets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa có danh sách coin. Hãy kéo để tải dữ liệu thị trường trước.'),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _AddTransactionSheet(),
    );
  }

  Future<void> _confirmDeleteTx(PortfolioTransaction tx) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá giao dịch'),
        content: Text(
          'Xoá lệnh ${tx.type == TransactionType.buy ? "Mua" : "Bán"} '
          '${CurrencyFormatter.quantity(tx.quantity)} ${tx.symbol.toUpperCase()} '
          'với giá ${CurrencyFormatter.usd(tx.pricePerUnit)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(80, 40),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await context.read<PortfolioProvider>().removeTransaction(tx.id);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final portfolio = context.watch<PortfolioProvider>();
    final market = context.watch<MarketProvider>();
    final graph = context.watch<GraphProvider>();

    if (!portfolio.isLoaded) {
      return const InlineLoading(label: 'Đang tải danh mục...');
    }

    final txs = portfolio.transactions;
    if (txs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 48,
                color: context.palette.textSecondary,
              ),
              const SizedBox(height: AppSpacing.m),
              Text('Danh mục đang trống',
                  style: AppText.title(context, size: 17)),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Mua coin trực tiếp qua cổng thanh toán Stripe (USD) hoặc ghi nhận giao dịch mua/bán để theo dõi tổng tài sản và lãi/lỗ.',
                textAlign: TextAlign.center,
                style: AppText.caption(context, size: 13.5),
              ),
              const SizedBox(height: AppSpacing.l),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF635BFF),
                    ),
                    onPressed: () => StripeCheckoutSheet.show(context),
                    icon: const Icon(Icons.credit_card_rounded, size: 18),
                    label: const Text('Mua qua Stripe'),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  OutlinedButton.icon(
                    onPressed: _openAddTransaction,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Thêm giao dịch'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final summary = PortfolioCalculator.summarize(txs, market.priceMap);
    final quantities = portfolio.currentQuantities;
    _ensureChartsLoaded(quantities, graph);

    final chartState = _buildPortfolioChartState(quantities, graph);
    String? chartCustomError;
    if (quantities.isNotEmpty &&
        chartState.status == ChartStatus.error &&
        !chartState.hasData) {
      chartCustomError =
          'Chưa tải đủ lịch sử giá của toàn bộ tài sản trong danh mục.';
    }

    return Scaffold(
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'fab_stripe_buy',
            onPressed: () => StripeCheckoutSheet.show(context),
            backgroundColor: const Color(0xFF635BFF),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.credit_card_rounded, size: 19),
            label: const Text('Mua Stripe'),
          ),
          const SizedBox(width: AppSpacing.s),
          FloatingActionButton.extended(
            heroTag: 'fab_add_tx',
            onPressed: _openAddTransaction,
            backgroundColor: AppColors.accent,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Giao dịch'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await market.fetchData(force: true);
          _reloadCharts(quantities);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.l, AppSpacing.m, AppSpacing.l, 96),
          children: [
            if (summary.unpriced.isNotEmpty) ...[
              InfoBanner(
                message:
                    'Đang thiếu giá USD cho: ${summary.unpriced.join(", ")}. Tổng giá trị chưa bao gồm các tài sản này.',
              ),
              const SizedBox(height: AppSpacing.m),
            ],

            // 1. Tổng quan tài sản USD
            _PortfolioSummaryCard(summary: summary),
            const SizedBox(height: AppSpacing.l),

            // 2. Biểu đồ giá trị danh mục theo thời gian (USD)
            if (quantities.isNotEmpty) ...[
              const SectionHeader(title: 'Biến động tài sản (USD)'),
              ChartPanel(
                state: chartState,
                frames: ChartTimeframe.portfolioFrames,
                selected: _timeframe,
                onTimeframeChanged: (tf) {
                  setState(() {
                    _timeframe = tf;
                    _lastChartSignature = '';
                  });
                },
                onRetry: () => _reloadCharts(quantities),
                height: 200,
                customError: chartCustomError,
                footnote:
                    'Ước tính từ số lượng nắm giữ hiện tại × lịch sử giá USD.',
              ),
              const SizedBox(height: AppSpacing.l),
            ],

            // 3. Phân bổ tài sản
            if (summary.allocation.isNotEmpty) ...[
              const SectionHeader(title: 'Phân bổ tài sản'),
              AppCard(
                child: AllocationDonut(
                  slices: summary.allocation,
                  totalValue: summary.totalValue,
                ),
              ),
              const SizedBox(height: AppSpacing.l),
            ],

            // 4. Tài sản đang nắm giữ
            if (summary.holdings.isNotEmpty) ...[
              SectionHeader(
                  title: 'Tài sản nắm giữ (${summary.holdings.length})'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (int i = 0; i < summary.holdings.length; i++) ...[
                      _HoldingRow(row: summary.holdings[i]),
                      if (i < summary.holdings.length - 1)
                        const Divider(height: 1),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.l),
            ],

            // 5. Lịch sử giao dịch
            SectionHeader(title: 'Lịch sử giao dịch (${txs.length})'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (int i = 0; i < txs.length; i++) ...[
                    _TransactionRow(
                      tx: txs[i],
                      onDelete: () => _confirmDeleteTx(txs[i]),
                    ),
                    if (i < txs.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PortfolioSummaryCard extends StatelessWidget {
  final PortfolioSummary summary;

  const _PortfolioSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Color totalPnlColor = AppColors.change(summary.totalPnl);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tổng giá trị tài sản (USD)',
              style: AppText.caption(context, size: 12.5)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              CurrencyFormatter.usd(summary.totalValue),
              style: AppText.price(context, size: 30),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Text('24h: ', style: AppText.caption(context, size: 12.5)),
              Text(
                CurrencyFormatter.usd(summary.change24Value, showSign: true),
                style: AppText.number(
                  context,
                  size: 13,
                  color: AppColors.change(summary.change24Value),
                ),
              ),
              const SizedBox(width: 8),
              ChangeBadge(value: summary.change24Pct, fontSize: 12),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Divider(color: p.border),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: _SummaryCol(
                  label: 'Tổng vốn hiện tại',
                  value: CurrencyFormatter.usd(summary.totalCost),
                ),
              ),
              Expanded(
                child: _SummaryCol(
                  label: 'Lãi/Lỗ tạm tính',
                  value:
                      '${CurrencyFormatter.usd(summary.unrealizedPnl, showSign: true)} (${CurrencyFormatter.percent(summary.unrealizedPct)})',
                  valueColor: AppColors.change(summary.unrealizedPnl),
                ),
              ),
            ],
          ),
          if (summary.realizedPnl != 0) ...[
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: _SummaryCol(
                    label: 'Lãi/Lỗ đã chốt',
                    value: CurrencyFormatter.usd(summary.realizedPnl,
                        showSign: true),
                    valueColor: AppColors.change(summary.realizedPnl),
                  ),
                ),
                Expanded(
                  child: _SummaryCol(
                    label: 'Tổng Lãi/Lỗ',
                    value: CurrencyFormatter.usd(summary.totalPnl,
                        showSign: true),
                    valueColor: totalPnlColor,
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

class _SummaryCol extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _SummaryCol(
      {required this.label, required this.value, this.valueColor});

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
          child: Text(
            value,
            style: AppText.number(context, size: 13.5, color: valueColor),
          ),
        ),
      ],
    );
  }
}

class _HoldingRow extends StatelessWidget {
  final HoldingValue row;

  const _HoldingRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final h = row.holding;
    final pnl = row.unrealizedPnl;
    return InkWell(
      onTap: () => openCoinDetail(context, h.coinId),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.l, vertical: AppSpacing.m),
        child: Row(
          children: [
            CoinAvatar(imageUrl: h.image, fallbackText: h.symbol, size: 34),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(h.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title(context, size: 14.5)),
                  const SizedBox(height: 2),
                  Text(
                    '${CurrencyFormatter.quantity(h.quantity)} ${h.symbol.toUpperCase()} · TB ${CurrencyFormatter.usd(h.averageCost)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(context, size: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(CurrencyFormatter.usd(row.value),
                    style: AppText.number(context, size: 14.5)),
                const SizedBox(height: 2),
                Text(
                  pnl == null
                      ? CurrencyFormatter.placeholder
                      : '${CurrencyFormatter.usd(pnl, showSign: true)} (${CurrencyFormatter.percent(row.unrealizedPct)})',
                  style: AppText.number(
                    context,
                    size: 11.5,
                    color: pnl == null
                        ? context.palette.textSecondary
                        : AppColors.change(pnl),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  final PortfolioTransaction tx;
  final VoidCallback onDelete;

  const _TransactionRow({required this.tx, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final bool isBuy = tx.type == TransactionType.buy;
    final bool isStripe = tx.id.startsWith('pi_');
    final Color c = isBuy ? AppColors.success : AppColors.danger;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.l, vertical: AppSpacing.m),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isBuy ? 'MUA' : 'BÁN',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: c),
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${CurrencyFormatter.quantity(tx.quantity)} ${tx.symbol.toUpperCase()} @ ${CurrencyFormatter.usd(tx.pricePerUnit)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(context, size: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  isStripe
                      ? '${formatChartDateTime(tx.timestamp)} · Stripe (${tx.id})'
                      : formatChartDateTime(tx.timestamp),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption(context, size: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Text(CurrencyFormatter.usd(tx.total),
              style: AppText.number(context, size: 13.5)),
          IconButton(
            tooltip: 'Xoá giao dịch',
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline_rounded,
                size: 19, color: context.palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AddTransactionSheet extends StatefulWidget {
  const _AddTransactionSheet();

  @override
  State<_AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<_AddTransactionSheet> {
  final _qtyController = TextEditingController();
  final _priceController = TextEditingController();
  final _coinFilterController = TextEditingController();

  late CryptoCurrency _selectedCoin;
  TransactionType _type = TransactionType.buy;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final markets = context.read<MarketProvider>().markets;
    _selectedCoin = markets.first;
    _fillCurrentPrice();
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _priceController.dispose();
    _coinFilterController.dispose();
    super.dispose();
  }

  void _fillCurrentPrice() {
    final p = _selectedCoin.currentPrice;
    if (p != null && p > 0) {
      _priceController.text =
          p >= 1 ? p.toStringAsFixed(2) : p.toStringAsFixed(6);
    } else {
      _priceController.clear();
    }
  }

  Future<void> _pickCoin() async {
    final markets = context.read<MarketProvider>().markets;
    _coinFilterController.clear();
    final CryptoCurrency? picked = await showModalBottomSheet<CryptoCurrency>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = _coinFilterController.text.trim().toLowerCase();
          final list = q.isEmpty
              ? markets
              : markets
                  .where((c) =>
                      c.name.toLowerCase().contains(q) ||
                      c.symbol.toLowerCase().contains(q))
                  .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            minChildSize: 0.5,
            maxChildSize: 0.92,
            builder: (_, scroll) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.l),
                  child: AppSearchField(
                    controller: _coinFilterController,
                    hint: 'Chọn đồng coin...',
                    onChanged: (_) => setModalState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final c = list[i];
                      return ListTile(
                        leading: CoinAvatar(
                            imageUrl: c.image, fallbackText: c.symbol, size: 32),
                        title: Text(c.name),
                        subtitle: Text(c.symbolUpper),
                        trailing: Text(CurrencyFormatter.usd(c.currentPrice),
                            style: AppText.number(context, size: 13.5)),
                        onTap: () => Navigator.pop(ctx, c),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCoin = picked;
        _error = null;
        _fillCurrentPrice();
      });
    }
  }

  Future<void> _submit() async {
    final qty = CurrencyFormatter.parseInput(_qtyController.text);
    final price = CurrencyFormatter.parseInput(_priceController.text);
    if (qty == null || qty <= 0) {
      setState(() => _error = 'Vui lòng nhập số lượng hợp lệ (> 0).');
      return;
    }
    if (price == null || price < 0) {
      setState(() => _error = 'Vui lòng nhập giá USD hợp lệ.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final tx = PortfolioTransaction(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      coinId: _selectedCoin.id,
      symbol: _selectedCoin.symbol,
      name: _selectedCoin.name,
      image: _selectedCoin.image,
      type: _type,
      quantity: qty,
      pricePerUnit: price,
      timestamp: DateTime.now(),
    );

    final err = await context.read<PortfolioProvider>().addTransaction(tx);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final held = context.read<PortfolioProvider>().heldQuantity(_selectedCoin.id);
    final qty = CurrencyFormatter.parseInput(_qtyController.text);
    final price = CurrencyFormatter.parseInput(_priceController.text);
    final double? total =
        (qty != null && price != null && qty > 0 && price >= 0)
            ? qty * price
            : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.l,
        AppSpacing.l,
        AppSpacing.l,
        AppSpacing.l + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text('Thêm giao dịch (USD)',
                        style: AppText.title(context, size: 17))),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),

            // Chọn loại lệnh Mua / Bán
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                    value: TransactionType.buy, label: Text('Mua (Buy)')),
                ButtonSegment(
                    value: TransactionType.sell, label: Text('Bán (Sell)')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _error = null;
              }),
            ),
            const SizedBox(height: AppSpacing.m),

            // Chọn đồng coin
            AppCard(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.m, vertical: AppSpacing.m),
              onTap: _pickCoin,
              child: Row(
                children: [
                  CoinAvatar(
                      imageUrl: _selectedCoin.image,
                      fallbackText: _selectedCoin.symbol,
                      size: 32),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_selectedCoin.name,
                            style: AppText.title(context, size: 14.5)),
                        Text(
                          '${_selectedCoin.symbolUpper} · Đang có: ${CurrencyFormatter.quantity(held)}',
                          style: AppText.caption(context, size: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),

            // Số lượng
            TextField(
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: 'Số lượng (${_selectedCoin.symbolUpper})',
                hintText: '0.00',
                suffixIcon: (_type == TransactionType.sell && held > 0)
                    ? TextButton(
                        onPressed: () {
                          _qtyController.text = CurrencyFormatter.quantity(held);
                          setState(() => _error = null);
                        },
                        child: const Text('Tối đa'),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.m),

            // Giá USD / coin
            TextField(
              controller: _priceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: 'Giá mỗi coin (USD)',
                prefixText: r'$ ',
                suffixIcon: TextButton(
                  onPressed: () {
                    setState(_fillCurrentPrice);
                  },
                  child: const Text('Giá hiện tại'),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.m),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.m),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Tổng giá trị (USD)',
                      style: AppText.caption(context, size: 13)),
                  Text(CurrencyFormatter.usd(total),
                      style: AppText.number(context, size: 15)),
                ],
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: AppSpacing.s),
              Text(
                _error!,
                style: TextStyle(color: AppColors.danger, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: AppSpacing.l),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Đang lưu...' : 'Lưu giao dịch'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
