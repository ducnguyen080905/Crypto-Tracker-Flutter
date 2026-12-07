import 'dart:async';
import 'dart:convert';

import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/LocalStorage.dart';
import 'package:crytoapp/models/trending_coin.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/services/crypto_com_service.dart';
import 'package:flutter/foundation.dart';

class MarketProvider with ChangeNotifier {
  MarketProvider({
    CoinGeckoService? service,
    CryptoComService? exchangeService,
    bool autoLoad = true,
  })  : _service = service ?? CoinGeckoService(),
        _exchangeService = exchangeService ?? CryptoComService() {
    if (autoLoad) {
      _loadInitialData();
      _tickerTimer = Timer.periodic(liveTickerInterval, (_) {
        refreshLiveTickers();
      });
    }
  }

  final CoinGeckoService _service;
  final CryptoComService _exchangeService;

  /// Nếu dữ liệu mới hơn khoảng này thì `fetchData()` thường không gọi lại CoinGecko.
  static const Duration minRefreshInterval = Duration(seconds: 30);

  /// Chu kỳ cập nhật giá trực tiếp từ Crypto.com Exchange API.
  static const Duration liveTickerInterval = Duration(seconds: 15);

  List<CryptoCurrency> markets = [];
  List<TrendingCoin> trending = [];

  /// Coin ngoài top 100 (từ tìm kiếm / danh mục / theo dõi).
  final Map<String, CryptoCurrency> _extra = {};
  final Map<String, CryptoTicker> _liveTickers = {};
  final Set<String> _favoriteIds = <String>{};
  final Set<String> _trackedIds = <String>{};

  /// true cho tới khi có dữ liệu đầu tiên (từ cache hoặc API).
  bool isLoading = true;
  bool isRefreshing = false;
  bool isLiveExchangeConnected = false;
  String? errorMessage;

  /// true khi đang hiển thị dữ liệu cũ (cache) vì lần gọi API gần nhất lỗi.
  bool isStale = false;
  DateTime? lastUpdated;

  DateTime? _lastFetch;
  Timer? _tickerTimer;
  bool _fetching = false;
  bool _fetchingTickers = false;
  bool _disposed = false;

  int get livePairsCount => _liveTickers.length;

  @override
  void dispose() {
    _disposed = true;
    _tickerTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------- loading

  List<CryptoCurrency> _parse(List<dynamic> raw) {
    final List<CryptoCurrency> out = [];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        try {
          final c = CryptoCurrency.fromJSON(item);
          if (c.id.isNotEmpty) out.add(c);
        } catch (_) {}
      }
    }
    return out;
  }

  CryptoCurrency _applyLiveTicker(CryptoCurrency coin) {
    final ticker = _liveTickers[coin.symbolUpper];
    if (ticker == null) return coin;
    return coin.withLiveTicker(
      pair: ticker.instrumentName,
      price: ticker.price,
      high24: ticker.high24,
      low24: ticker.low24,
      change24: ticker.changeValue24,
      changePercent24: ticker.changePercent24,
      volumeUsd24: ticker.volumeUsd24,
    );
  }

  void _applyTickersToLoaded() {
    if (_liveTickers.isEmpty) return;
    markets = markets.map(_applyLiveTicker).toList();
    for (final key in _extra.keys.toList()) {
      _extra[key] = _applyLiveTicker(_extra[key]!);
    }
  }

  /// Nếu CoinGecko gặp lỗi khi chưa có cache, dùng top ticker từ Crypto.com.
  List<CryptoCurrency> _fallbackCoinsFromExchange() {
    if (_liveTickers.isEmpty) return [];
    final sorted = _liveTickers.values.toList()
      ..sort((a, b) => (b.volumeUsd24 ?? 0).compareTo(a.volumeUsd24 ?? 0));
    return sorted.take(60).toList().asMap().entries.map((e) {
      final t = e.value;
      return CryptoCurrency(
        id: t.baseSymbol.toLowerCase(),
        symbol: t.baseSymbol.toLowerCase(),
        name: t.baseSymbol,
        image: '',
        currentPrice: t.price,
        marketCap: null,
        marketCapRank: e.key + 1,
        totalVolume: t.volumeUsd24,
        high24: t.high24,
        low24: t.low24,
        priceChange24: t.changeValue24,
        priceChangePercentage24: t.changePercent24,
        circulatingSupply: null,
        ath: null,
        atl: null,
        exchangePair: t.instrumentName,
      );
    }).toList();
  }

  Future<void> _loadInitialData() async {
    try {
      final favs = await LocalStorage.fetchFavorites();
      _favoriteIds.addAll(favs);
      final cached = await LocalStorage.loadMarketsCache();
      if (cached != null && markets.isEmpty) {
        final decoded = jsonDecode(cached.raw);
        if (decoded is List) {
          final parsed = _parse(decoded);
          if (parsed.isNotEmpty) {
            markets = parsed;
            lastUpdated = cached.savedAt;
            isStale = true;
            isLoading = false;
            _notify();
          }
        }
      }
    } catch (_) {}
    await fetchData(force: true);
  }

  /// Cập nhật nhẹ giá trực tiếp từ Crypto.com Exchange API (không qua cache).
  Future<void> refreshLiveTickers() async {
    if (_fetchingTickers || _disposed) return;
    _fetchingTickers = true;
    try {
      final map = await _exchangeService.fetchUsdTickers();
      if (_disposed || map.isEmpty) return;
      _liveTickers
        ..clear()
        ..addAll(map);
      isLiveExchangeConnected = true;
      if (markets.isNotEmpty) {
        _applyTickersToLoaded();
        lastUpdated = DateTime.now();
        _notify();
      }
    } catch (_) {
      // Giữ trạng thái hiện tại nếu lỗi mạng tạm thời.
    } finally {
      _fetchingTickers = false;
    }
  }

  /// Tải danh sách thị trường USD từ CoinGecko kết hợp giá trực tiếp Crypto.com Exchange.
  Future<void> fetchData({bool force = false}) async {
    if (_fetching || _disposed) return;
    final last = _lastFetch;
    if (!force &&
        last != null &&
        errorMessage == null &&
        markets.isNotEmpty &&
        DateTime.now().difference(last) < minRefreshInterval) {
      await refreshLiveTickers();
      return;
    }
    _fetching = true;
    isRefreshing = markets.isNotEmpty;
    _notify();

    List<Map<String, dynamic>>? rawMarkets;
    ApiException? geckoError;

    await Future.wait([
      _service.fetchMarkets().then((v) {
        rawMarkets = v;
      }).catchError((e) {
        geckoError = e is ApiException
            ? e
            : const ApiException(ApiErrorType.invalidData);
      }),
      _exchangeService.fetchUsdTickers().then((map) {
        if (map.isNotEmpty) {
          _liveTickers
            ..clear()
            ..addAll(map);
          isLiveExchangeConnected = true;
        }
      }).catchError((_) {}),
    ]);

    try {
      if (rawMarkets != null && rawMarkets!.isNotEmpty) {
        final parsed = _parse(rawMarkets!).map(_applyLiveTicker).toList();
        if (parsed.isNotEmpty) {
          markets = parsed;
          errorMessage = null;
          isStale = false;
          lastUpdated = DateTime.now();
          _lastFetch = lastUpdated;
          unawaited(LocalStorage.saveMarketsCache(jsonEncode(rawMarkets)));
        }
      } else {
        if (markets.isEmpty) {
          final fallback = _fallbackCoinsFromExchange();
          if (fallback.isNotEmpty) {
            markets = fallback;
            errorMessage = null;
            isStale = false;
            lastUpdated = DateTime.now();
          } else {
            errorMessage = geckoError?.userMessage ??
                'Đã xảy ra lỗi không xác định khi tải dữ liệu.';
            isStale = false;
          }
        } else {
          _applyTickersToLoaded();
          if (isLiveExchangeConnected) {
            errorMessage = null;
            isStale = false;
            lastUpdated = DateTime.now();
          } else {
            errorMessage = geckoError?.userMessage;
            isStale = true;
          }
        }
      }
    } finally {
      _fetching = false;
      isLoading = false;
      isRefreshing = false;
      _notify();
    }

    if (rawMarkets != null) {
      await _loadSecondary();
    }
  }

  /// Dữ liệu phụ: xu hướng + coin ngoài top 100 đang được theo dõi.
  Future<void> _loadSecondary() async {
    if (_disposed) return;
    try {
      trending = await _service.fetchTrending();
      _notify();
    } catch (_) {}
    await _refreshExtras();
  }

  Future<void> _refreshExtras() async {
    if (_disposed) return;
    final missing = <String>{..._favoriteIds, ..._trackedIds}
        .where((id) => !markets.any((c) => c.id == id))
        .toList();
    if (missing.isEmpty) return;
    try {
      final raw = await _service.fetchMarkets(ids: missing, perPage: 250);
      for (final c in _parse(raw)) {
        _extra[c.id] = _applyLiveTicker(c);
      }
      _notify();
    } catch (_) {}
  }

  // ----------------------------------------------------------------- lookup

  CryptoCurrency? coinById(String id) {
    for (final c in markets) {
      if (c.id == id) return c;
    }
    return _extra[id];
  }

  /// Bản đồ coinId -> coin để định giá danh mục.
  Map<String, CryptoCurrency> get priceMap =>
      {..._extra, for (final c in markets) c.id: c};

  /// Lấy coin theo id; nếu chưa có thì gọi API. Ném [ApiException] khi lỗi.
  Future<CryptoCurrency> ensureCoin(String id) async {
    final existing = coinById(id);
    if (existing != null) return existing;
    final raw = await _service.fetchMarkets(ids: [id], perPage: 1);
    final parsed = _parse(raw);
    if (parsed.isEmpty) throw const ApiException(ApiErrorType.invalidData);
    final enriched = _applyLiveTicker(parsed.first);
    _extra[enriched.id] = enriched;
    _notify();
    return enriched;
  }

  /// Lưu kết quả tìm kiếm để màn hình chi tiết dùng lại, không gọi API thêm.
  void registerCoins(List<CryptoCurrency> coins) {
    bool changed = false;
    for (final c in coins) {
      if (!markets.any((m) => m.id == c.id)) {
        _extra[c.id] = _applyLiveTicker(c);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  /// Đăng ký các coin cần luôn có giá (vị thế trong danh mục) và tải nếu thiếu.
  Future<void> trackCoins(Iterable<String> ids) async {
    final before = _trackedIds.length;
    _trackedIds
      ..clear()
      ..addAll(ids);
    final needFetch = _trackedIds.any((id) => coinById(id) == null);
    if (needFetch || _trackedIds.length != before) {
      await _refreshExtras();
    }
  }

  // -------------------------------------------------------------- favorites

  bool isFavorite(String id) => _favoriteIds.contains(id);

  int get favoriteCount => _favoriteIds.length;

  /// Các coin theo dõi đã có dữ liệu, giữ thứ tự thêm vào.
  List<CryptoCurrency> get favorites => _favoriteIds
      .map(coinById)
      .whereType<CryptoCurrency>()
      .toList(growable: false);

  Future<void> toggleFavorite(String id) async {
    if (_favoriteIds.contains(id)) {
      _favoriteIds.remove(id);
      _notify();
      await LocalStorage.removeFavorite(id);
    } else {
      _favoriteIds.add(id);
      _notify();
      await LocalStorage.addFavorite(id);
      if (coinById(id) == null) await _refreshExtras();
    }
  }

  Future<void> addFavorite(CryptoCurrency crypto) async {
    if (!_favoriteIds.contains(crypto.id)) await toggleFavorite(crypto.id);
  }

  Future<void> removeFavorite(CryptoCurrency crypto) async {
    if (_favoriteIds.contains(crypto.id)) await toggleFavorite(crypto.id);
  }

  Future<void> clearCache() async {
    await LocalStorage.clearMarketsCache();
  }
}
