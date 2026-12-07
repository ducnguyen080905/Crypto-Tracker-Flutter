import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:http/http.dart' as http;

/// Dữ liệu ticker USD theo thời gian thực từ Crypto.com Exchange Public API.
class CryptoTicker {
  final String instrumentName; // vd: BTC_USD
  final String baseSymbol; // vd: BTC
  final double price;
  final double? high24;
  final double? low24;
  final double? changePercent24;
  final double? changeValue24;
  final double? volumeUsd24;
  final DateTime? timestamp;

  const CryptoTicker({
    required this.instrumentName,
    required this.baseSymbol,
    required this.price,
    this.high24,
    this.low24,
    this.changePercent24,
    this.changeValue24,
    this.volumeUsd24,
    this.timestamp,
  });

  static CryptoTicker? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final String inst = raw['i']?.toString() ?? '';
    if (!inst.endsWith('_USD') && !inst.endsWith('_USDT')) return null;
    final int sep = inst.indexOf('_');
    if (sep <= 0) return null;
    final String base = inst.substring(0, sep).toUpperCase();

    final double? price = CryptoCurrency.parseDouble(raw['a']);
    if (price == null || price <= 0) return null;

    final double? ratio = CryptoCurrency.parseDouble(raw['c']);
    final double? pct = ratio == null ? null : ratio * 100;
    final double? changeVal =
        (ratio != null && (1 + ratio) != 0) ? price - price / (1 + ratio) : null;
    final dynamic t = raw['t'];

    return CryptoTicker(
      instrumentName: inst,
      baseSymbol: base,
      price: price,
      high24: CryptoCurrency.parseDouble(raw['h']),
      low24: CryptoCurrency.parseDouble(raw['l']),
      changePercent24: pct,
      changeValue24: changeVal,
      volumeUsd24: CryptoCurrency.parseDouble(raw['vv']),
      timestamp:
          t is num ? DateTime.fromMillisecondsSinceEpoch(t.toInt()) : null,
    );
  }
}

/// Kết nối trực tiếp với Crypto.com Exchange Public API (không cần API key):
/// - `/public/get-tickers`: giá khớp gần nhất, cao/thấp 24h, biến động 24h, KL USD.
/// - `/public/get-candlestick`: dữ liệu nến lịch sử theo các khung thời gian.
class CryptoComService {
  CryptoComService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _base = 'https://api.crypto.com/exchange/v1/public';
  static const Duration _timeout = Duration(seconds: 10);

  Future<dynamic> _getJson(Uri uri) async {
    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
      if (res.statusCode == 200) {
        final dynamic decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['code'] == 0) {
          return decoded['result'];
        }
        throw const ApiException(ApiErrorType.invalidData);
      }
      if (res.statusCode == 429) {
        throw const ApiException(ApiErrorType.rateLimited);
      }
      throw ApiException(ApiErrorType.server, 'HTTP ${res.statusCode}');
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(ApiErrorType.timeout);
    } on SocketException {
      throw const ApiException(ApiErrorType.noConnection);
    } on http.ClientException {
      throw const ApiException(ApiErrorType.noConnection);
    } on FormatException {
      throw const ApiException(ApiErrorType.invalidData);
    }
  }

  /// Lấy toàn bộ ticker theo USD (ưu tiên cặp `*_USD`, dùng `*_USDT` nếu không có `*_USD`).
  Future<Map<String, CryptoTicker>> fetchUsdTickers() async {
    final result = await _getJson(Uri.parse('$_base/get-tickers'));
    final dynamic data = result is Map ? result['data'] : null;
    if (data is! List) throw const ApiException(ApiErrorType.invalidData);

    final Map<String, CryptoTicker> map = {};
    for (final item in data) {
      final ticker = CryptoTicker.tryParse(item);
      if (ticker == null) continue;
      final existing = map[ticker.baseSymbol];
      if (existing == null ||
          (ticker.instrumentName.endsWith('_USD') &&
              !existing.instrumentName.endsWith('_USD'))) {
        map[ticker.baseSymbol] = ticker;
      }
    }
    return map;
  }

  static ({String interval, int count}) _candleParams(ChartTimeframe tf) {
    switch (tf) {
      case ChartTimeframe.h1:
        return (interval: '1m', count: 60);
      case ChartTimeframe.d1:
        return (interval: '15m', count: 96);
      case ChartTimeframe.d7:
        return (interval: '1h', count: 168);
      case ChartTimeframe.m1:
        return (interval: '4h', count: 180);
      case ChartTimeframe.m3:
        return (interval: '1D', count: 90);
      case ChartTimeframe.y1:
        return (interval: '1D', count: 300);
    }
  }

  /// Lấy dữ liệu biểu đồ giá đóng cửa (USD) từ nến của [instrumentName].
  Future<List<GraphPoint>> fetchCandles(
      String instrumentName, ChartTimeframe tf) async {
    final params = _candleParams(tf);
    final uri = Uri.parse('$_base/get-candlestick').replace(queryParameters: {
      'instrument_name': instrumentName,
      'timeframe': params.interval,
      'count': '${params.count}',
    });
    final result = await _getJson(uri);
    final dynamic data = result is Map ? result['data'] : null;
    if (data is! List) throw const ApiException(ApiErrorType.invalidData);

    final List<GraphPoint> points = [];
    for (final candle in data) {
      if (candle is! Map) continue;
      final dynamic t = candle['t'];
      final double? close = CryptoCurrency.parseDouble(candle['c']);
      if (t is! num || close == null || close < 0) continue;
      points.add(GraphPoint(
        date: DateTime.fromMillisecondsSinceEpoch(t.toInt()),
        price: close,
      ));
    }
    points.sort((a, b) => a.date.compareTo(b.date));
    final trimmed = tf.apply(points);
    if (trimmed.length < 2) throw const ApiException(ApiErrorType.invalidData);
    return trimmed;
  }
}
