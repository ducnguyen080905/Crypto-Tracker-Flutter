import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/models/news_item.dart';
import 'package:crytoapp/models/trending_coin.dart';
import 'package:http/http.dart' as http;

enum ApiErrorType { noConnection, timeout, rateLimited, server, invalidData }

class ApiException implements Exception {
  final ApiErrorType type;
  final String? detail;

  const ApiException(this.type, [this.detail]);

  /// Thông điệp thân thiện hiển thị cho người dùng.
  String get userMessage {
    switch (type) {
      case ApiErrorType.noConnection:
        return 'Không có kết nối Internet. Vui lòng kiểm tra mạng và thử lại.';
      case ApiErrorType.timeout:
        return 'Máy chủ phản hồi quá chậm. Vui lòng thử lại.';
      case ApiErrorType.rateLimited:
        return 'Đã vượt giới hạn yêu cầu của CoinGecko. Hãy thử lại sau ít phút.';
      case ApiErrorType.server:
        return 'Máy chủ dữ liệu đang gặp sự cố${detail == null ? '' : ' ($detail)'}.';
      case ApiErrorType.invalidData:
        return 'Dữ liệu nhận được không hợp lệ hoặc trống.';
    }
  }

  @override
  String toString() => 'ApiException(${type.name}${detail == null ? '' : ', $detail'})';
}

/// Lớp truy cập CoinGecko. Mọi giá trị tiền đều yêu cầu `vs_currency=usd`
/// trực tiếp từ API nên không cần quy đổi tỷ giá.
class CoinGeckoService {
  CoinGeckoService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String vsCurrency = 'usd';
  static const String _base = 'https://api.coingecko.com/api/v3';
  static const Duration _timeout = Duration(seconds: 12);

  Future<dynamic> _getJson(Uri uri) async {
    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
      if (res.statusCode == 200) {
        try {
          return jsonDecode(res.body);
        } on FormatException {
          throw const ApiException(ApiErrorType.invalidData);
        }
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
    } on HandshakeException {
      throw const ApiException(ApiErrorType.noConnection);
    }
  }

  /// Danh sách thị trường (USD) theo vốn hóa, hoặc theo [ids] nếu có.
  Future<List<Map<String, dynamic>>> fetchMarkets(
      {List<String>? ids, int perPage = 100}) async {
    final params = <String, String>{
      'vs_currency': vsCurrency,
      'order': 'market_cap_desc',
      'per_page': '$perPage',
      'page': '1',
      'sparkline': 'true',
      'price_change_percentage': '24h',
      if (ids != null) 'ids': ids.join(','),
    };
    final json = await _getJson(
        Uri.parse('$_base/coins/markets').replace(queryParameters: params));
    if (json is! List) throw const ApiException(ApiErrorType.invalidData);
    return json.whereType<Map<String, dynamic>>().toList();
  }

  /// Lịch sử giá USD, đã lọc điểm không hợp lệ, sắp xếp tăng dần theo thời gian
  /// và áp dụng cửa sổ của [timeframe]. Ném [ApiException] nếu < 2 điểm hợp lệ.
  Future<List<GraphPoint>> fetchChart(
      String id, ChartTimeframe timeframe) async {
    final uri = Uri.parse('$_base/coins/${Uri.encodeComponent(id)}/market_chart')
        .replace(queryParameters: {
      'vs_currency': vsCurrency,
      'days': '${timeframe.days}',
    });
    final json = await _getJson(uri);
    final dynamic prices = json is Map ? json['prices'] : null;
    if (prices is! List) throw const ApiException(ApiErrorType.invalidData);
    final points = prices
        .map(GraphPoint.tryParse)
        .whereType<GraphPoint>()
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final trimmed = timeframe.apply(points);
    if (trimmed.length < 2) throw const ApiException(ApiErrorType.invalidData);
    return trimmed;
  }

  /// Tìm coin theo tên/ký hiệu trên toàn CoinGecko, trả về dữ liệu thị trường
  /// USD của tối đa [limit] kết quả (giữ thứ tự xếp hạng).
  Future<List<Map<String, dynamic>>> searchMarkets(String query,
      {int limit = 12}) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final json = await _getJson(Uri.parse('$_base/search')
        .replace(queryParameters: {'query': q}));
    final dynamic coins = json is Map ? json['coins'] : null;
    if (coins is! List) throw const ApiException(ApiErrorType.invalidData);
    final ids = coins
        .whereType<Map>()
        .map((c) => c['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .take(limit)
        .toList();
    if (ids.isEmpty) return [];
    final markets = await fetchMarkets(ids: ids, perPage: limit);
    final order = {for (int i = 0; i < ids.length; i++) ids[i]: i};
    markets.sort((a, b) => (order[a['id']] ?? 999).compareTo(order[b['id']] ?? 999));
    return markets;
  }

  Future<List<TrendingCoin>> fetchTrending() async {
    final json = await _getJson(Uri.parse('$_base/search/trending'));
    final dynamic coins = json is Map ? json['coins'] : null;
    if (coins is! List) throw const ApiException(ApiErrorType.invalidData);
    return coins.map(TrendingCoin.tryParse).whereType<TrendingCoin>().toList();
  }
}

/// Tin tức crypto (RSS Cointelegraph qua rss2json).
class NewsService {
  NewsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _feed =
      'https://api.rss2json.com/v1/api.json?rss_url=https://cointelegraph.com/rss';

  Future<List<NewsItem>> fetchNews() async {
    try {
      final res = await _client
          .get(Uri.parse(_feed))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw ApiException(ApiErrorType.server, 'HTTP ${res.statusCode}');
      }
      final dynamic data = jsonDecode(res.body);
      final dynamic items = data is Map ? data['items'] : null;
      if (items is! List) throw const ApiException(ApiErrorType.invalidData);
      return items.map((e) => NewsItem.tryParse(e)).whereType<NewsItem>().toList();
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
}
