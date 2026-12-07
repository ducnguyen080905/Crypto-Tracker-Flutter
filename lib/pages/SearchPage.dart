import 'dart:async';

import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/widgets/app_inputs.dart';
import 'package:crytoapp/widgets/coin_list_tile.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final CoinGeckoService _service = CoinGeckoService();

  Timer? _debounce;
  String _query = '';
  bool _searchingApi = false;
  String? _apiError;
  List<CryptoCurrency> _apiResults = [];
  int _requestToken = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    final trimmed = value.trim();
    setState(() {
      _query = trimmed;
      _apiError = null;
      if (trimmed.isEmpty) {
        _apiResults = [];
        _searchingApi = false;
      }
    });

    _debounce?.cancel();
    if (trimmed.length < 2) return;

    _debounce = Timer(const Duration(milliseconds: 450), () {
      _searchRemote(trimmed);
    });
  }

  Future<void> _searchRemote(String query) async {
    final int token = ++_requestToken;
    setState(() {
      _searchingApi = true;
      _apiError = null;
    });
    try {
      final raw = await _service.searchMarkets(query, limit: 15);
      if (!mounted || token != _requestToken) return;
      final parsed = raw
          .map((m) {
            try {
              return CryptoCurrency.fromJSON(m);
            } catch (_) {
              return null;
            }
          })
          .whereType<CryptoCurrency>()
          .where((c) => c.id.isNotEmpty)
          .toList();
      context.read<MarketProvider>().registerCoins(parsed);
      setState(() {
        _apiResults = parsed;
        _searchingApi = false;
      });
    } on ApiException catch (e) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _apiError = e.userMessage;
        _searchingApi = false;
      });
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _apiError = 'Không thể tìm kiếm lúc này.';
        _searchingApi = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final String qLower = _query.toLowerCase();

    final List<CryptoCurrency> localMatches = _query.isEmpty
        ? market.markets.take(20).toList()
        : market.markets.where((c) {
            return c.name.toLowerCase().contains(qLower) ||
                c.symbol.toLowerCase().contains(qLower);
          }).toList();

    // Gộp kết quả cục bộ và API (không trùng id), ưu tiên kết quả khớp chính xác trước.
    final Map<String, CryptoCurrency> mergedMap = {};
    for (final c in localMatches) {
      mergedMap[c.id] = c;
    }
    for (final c in _apiResults) {
      mergedMap.putIfAbsent(c.id, () => c);
    }
    final List<CryptoCurrency> results = mergedMap.values.toList();
    if (_query.isNotEmpty) {
      results.sort((a, b) {
        final int aExact =
            (a.symbol.toLowerCase() == qLower || a.name.toLowerCase() == qLower)
                ? 0
                : 1;
        final int bExact =
            (b.symbol.toLowerCase() == qLower || b.name.toLowerCase() == qLower)
                ? 0
                : 1;
        if (aExact != bExact) return aExact.compareTo(bExact);
        return (a.marketCapRank ?? 999999)
            .compareTo(b.marketCapRank ?? 999999);
      });
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.l),
          child: AppSearchField(
            controller: _controller,
            autofocus: true,
            onChanged: _onChanged,
          ),
        ),
      ),
      body: Column(
        children: [
          if (_searchingApi)
            const LinearProgressIndicator(minHeight: 2),
          if (_apiError != null && results.isEmpty)
            Expanded(
              child: ErrorState(
                message: _apiError!,
                onRetry: () => _searchRemote(_query),
              ),
            )
          else if (_query.isNotEmpty && results.isEmpty && !_searchingApi)
            Expanded(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Không tìm thấy "$_query"',
                message:
                    'Hãy thử tìm bằng tên đầy đủ hoặc mã ký hiệu như BTC, ETH, SOL.',
              ),
            )
          else ...[
            if (_apiError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.l, AppSpacing.s, AppSpacing.l, 0),
                child: InfoBanner(
                  message:
                      'Tìm kiếm mở rộng tạm gián đoạn. Đang hiển thị kết quả trong top 100.',
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xs),
              child: Row(
                children: [
                  Text(
                    _query.isEmpty
                        ? 'Phổ biến theo vốn hóa (USD)'
                        : 'Kết quả (${results.length})',
                    style: AppText.caption(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: results.length,
                itemBuilder: (_, i) => CoinListTile(coin: results[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
