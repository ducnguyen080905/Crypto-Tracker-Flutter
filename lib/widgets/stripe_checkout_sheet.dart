import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/providers/portfolio_provider.dart';
import 'package:crytoapp/services/stripe_service.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/widgets/app_inputs.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class StripeCheckoutSheet extends StatefulWidget {
  final CryptoCurrency? initialCoin;
  final double initialAmountUsd;

  const StripeCheckoutSheet({
    super.key,
    this.initialCoin,
    this.initialAmountUsd = 100.0,
  });

  static Future<void> show(
    BuildContext context, {
    CryptoCurrency? coin,
    double initialAmountUsd = 100.0,
  }) async {
    final market = context.read<MarketProvider>();
    if (market.markets.isEmpty && coin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Chưa có danh sách coin. Hãy kéo để tải dữ liệu thị trường trước.'),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StripeCheckoutSheet(
        initialCoin: coin,
        initialAmountUsd: initialAmountUsd,
      ),
    );
  }

  @override
  State<StripeCheckoutSheet> createState() => _StripeCheckoutSheetState();
}

class _StripeCheckoutSheetState extends State<StripeCheckoutSheet> {
  static const List<double> _presetsUsd = [50, 100, 250, 500, 1000];

  late CryptoCurrency _selectedCoin;
  late TextEditingController _amountUsdController;
  late TextEditingController _cardNumberController;
  late TextEditingController _expiryController;
  late TextEditingController _cvcController;
  late TextEditingController _holderController;
  final TextEditingController _coinFilterController = TextEditingController();

  String _testCardPreset = 'VISA_SUCCESS';
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final markets = context.read<MarketProvider>().markets;
    _selectedCoin = widget.initialCoin ?? markets.first;
    _amountUsdController = TextEditingController(
      text: widget.initialAmountUsd.toStringAsFixed(0),
    );
    _cardNumberController =
        TextEditingController(text: '4242 4242 4242 4242');
    _expiryController = TextEditingController(text: '12/28');
    _cvcController = TextEditingController(text: '123');
    _holderController = TextEditingController(text: 'NGUYEN VAN A');
  }

  @override
  void dispose() {
    _amountUsdController.dispose();
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvcController.dispose();
    _holderController.dispose();
    _coinFilterController.dispose();
    super.dispose();
  }

  double get _amountUsd =>
      CurrencyFormatter.parseInput(_amountUsdController.text) ?? 0.0;

  double get _unitPrice => _selectedCoin.currentPrice ?? 0.0;

  double get _estimatedQty =>
      _unitPrice > 0 ? (_amountUsd / _unitPrice) : 0.0;

  void _selectTestCard(String preset) {
    setState(() {
      _testCardPreset = preset;
      _error = null;
      if (preset == 'VISA_SUCCESS') {
        _cardNumberController.text = '4242 4242 4242 4242';
      } else if (preset == 'MASTERCARD_SUCCESS') {
        _cardNumberController.text = '5555 5555 5555 4444';
      } else if (preset == 'DECLINED_TEST') {
        _cardNumberController.text = '4000 0000 0000 0002';
      }
    });
  }

  Future<void> _pickCoin() async {
    final markets = context.read<MarketProvider>().markets;
    if (markets.isEmpty) return;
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
                    hint: 'Chọn đồng coin muốn mua...',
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
                            imageUrl: c.image,
                            fallbackText: c.symbol,
                            size: 32),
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
      });
    }
  }

  Future<void> _submitPayment() async {
    final double usd = _amountUsd;
    final double price = _unitPrice;
    final double qty = _estimatedQty;

    if (usd < 1.0) {
      setState(() => _error = 'Số tiền thanh toán tối thiểu là \$1.00 USD.');
      return;
    }
    if (price <= 0 || qty <= 0) {
      setState(() =>
          _error = 'Chưa có giá USD hợp lệ cho đồng coin này. Vui lòng thử lại.');
      return;
    }

    setState(() {
      _processing = true;
      _error = null;
    });

    final String desc =
        'CryptoTracker: Buy ${CurrencyFormatter.quantity(qty)} ${_selectedCoin.symbolUpper} (${CurrencyFormatter.usd(usd)})';

    final result = await StripeService.processUsdPayment(
      amountUsd: usd,
      description: desc,
      cardNumber: _cardNumberController.text,
      metadata: {
        'coin_id': _selectedCoin.id,
        'coin_symbol': _selectedCoin.symbolUpper,
        'quantity': qty.toStringAsFixed(8),
        'unit_price_usd': price.toStringAsFixed(6),
        'card_holder': _holderController.text.trim(),
      },
    );

    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _processing = false;
        _error = result.message;
      });
      return;
    }

    final String txId = result.paymentIntentId ??
        'pi_${DateTime.now().microsecondsSinceEpoch}';

    final tx = PortfolioTransaction(
      id: txId,
      coinId: _selectedCoin.id,
      symbol: _selectedCoin.symbol,
      name: _selectedCoin.name,
      image: _selectedCoin.image,
      type: TransactionType.buy,
      quantity: qty,
      pricePerUnit: price,
      timestamp: DateTime.now(),
    );

    final err = await context.read<PortfolioProvider>().addTransaction(tx);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _processing = false;
        _error = err;
      });
      return;
    }

    Navigator.pop(context);
    _showReceiptDialog(
      context,
      txId: txId,
      coin: _selectedCoin,
      quantity: qty,
      unitPrice: price,
      totalUsd: usd,
    );
  }

  void _showReceiptDialog(
    BuildContext context, {
    required String txId,
    required CryptoCurrency coin,
    required double quantity,
    required double unitPrice,
    required double totalUsd,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Thanh toán Stripe thành công',
                    style: AppText.title(ctx, size: 16.5)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.m),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ĐÃ CỘNG VÀO DANH MỤC',
                        style: AppText.caption(ctx, size: 11)),
                    const SizedBox(height: 4),
                    Text(
                      '+${CurrencyFormatter.quantity(quantity)} ${coin.symbolUpper}',
                      style: AppText.number(
                        ctx,
                        size: 20,
                        weight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Giá khớp: ${CurrencyFormatter.usd(unitPrice)} · Tổng: ${CurrencyFormatter.usd(totalUsd)}',
                      style: AppText.caption(ctx, size: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Mã Stripe ID:', style: AppText.caption(ctx, size: 12)),
                  Flexible(
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: txId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Đã sao chép mã giao dịch Stripe')),
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              txId,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.number(
                                ctx,
                                size: 12,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.copy_rounded,
                              size: 13, color: AppColors.accent),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Giao dịch đã được ghi nhận trên Stripe Sandbox Dashboard (Transactions) và tự động cập nhật vào Danh mục đầu tư của bạn.',
                style: AppText.caption(ctx, size: 11.5),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hoàn tất'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final held =
        context.watch<PortfolioProvider>().heldQuantity(_selectedCoin.id);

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
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF635BFF).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: const Icon(
                    Icons.credit_card_rounded,
                    color: Color(0xFF635BFF),
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Thanh toán Mua Coin qua Stripe',
                          style: AppText.title(context, size: 16.5)),
                      Text(
                        'Stripe Sandbox (USD) · Tự động cập nhật Danh mục',
                        style: AppText.caption(context, size: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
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
                    size: 32,
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_selectedCoin.name,
                            style: AppText.title(context, size: 14.5)),
                        Text(
                          '${_selectedCoin.symbolUpper} · Giá: ${CurrencyFormatter.usd(_selectedCoin.currentPrice)} · Đang có: ${CurrencyFormatter.quantity(held)}',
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

            // Nhập số tiền USD
            TextField(
              controller: _amountUsdController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(
                labelText: 'Số tiền thanh toán (USD)',
                prefixText: r'$ ',
                hintText: '100',
              ),
            ),
            const SizedBox(height: AppSpacing.s),

            // Các mốc USD chọn nhanh
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presetsUsd.map((preset) {
                final bool active = (_amountUsd - preset).abs() < 0.01;
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: () {
                    setState(() {
                      _amountUsdController.text = preset.toStringAsFixed(0);
                      _error = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.accent.withValues(alpha: 0.14)
                          : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: active ? AppColors.accent : p.border,
                      ),
                    ),
                    child: Text(
                      '\$${preset.toStringAsFixed(0)}',
                      style: AppText.number(
                        context,
                        size: 12,
                        color: active ? AppColors.accent : p.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.m),

            // Ước tính số lượng coin nhận được
            Container(
              padding: const EdgeInsets.all(AppSpacing.m),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Số lượng nhận dự kiến',
                      style: AppText.caption(context, size: 12.5)),
                  Text(
                    '${CurrencyFormatter.quantity(_estimatedQty)} ${_selectedCoin.symbolUpper}',
                    style: AppText.number(
                      context,
                      size: 14.5,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),

            // Chọn thẻ test Stripe
            Text('Thẻ thử nghiệm Stripe Sandbox',
                style: AppText.caption(context, size: 12)),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _testCardChip(
                    context,
                    id: 'VISA_SUCCESS',
                    label: 'Visa Thành công (4242)',
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  _testCardChip(
                    context,
                    id: 'MASTERCARD_SUCCESS',
                    label: 'Mastercard (5555)',
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 8),
                  _testCardChip(
                    context,
                    id: 'DECLINED_TEST',
                    label: 'Test Từ chối (0002)',
                    color: AppColors.danger,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),

            // Thông tin thẻ
            TextField(
              controller: _cardNumberController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Số thẻ (Card Number)',
                prefixIcon: Icon(Icons.credit_card_rounded, size: 19),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expiryController,
                    decoration: const InputDecoration(
                      labelText: 'Hết hạn (MM/YY)',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: TextField(
                    controller: _cvcController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'CVC',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            TextField(
              controller: _holderController,
              decoration: const InputDecoration(
                labelText: 'Tên chủ thẻ',
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: AppSpacing.m),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ],

            const SizedBox(height: AppSpacing.l),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF635BFF),
                ),
                onPressed: _processing ? null : _submitPayment,
                icon: _processing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.lock_outline_rounded, size: 18),
                label: Text(
                  _processing
                      ? 'Đang xử lý với Stripe...'
                      : 'Thanh toán ${CurrencyFormatter.usd(_amountUsd)} qua Stripe',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _testCardChip(
    BuildContext context, {
    required String id,
    required String label,
    required Color color,
  }) {
    final p = context.palette;
    final bool active = _testCardPreset == id;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      onTap: () => _selectTestCard(id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : p.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: active ? color : p.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: active ? color : p.textSecondary,
          ),
        ),
      ),
    );
  }
}
