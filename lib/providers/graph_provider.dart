import 'dart:async';

import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/services/crypto_com_service.dart';
import 'package:flutter/foundation.dart';

enum ChartStatus { loading, ready, error }

/// Trạng thái của MỘT biểu đồ (coin + khung thời gian).
class ChartState {
  final ChartStatus status;
  final List<GraphPoint> points;
  final ApiException? error;
  final DateTime? fetchedAt;

  const ChartState({
    required this.status,
    this.points = const [],
    this.error,
    this.fetchedAt,
  });

  const ChartState.loading() : this(status: ChartStatus.loading);

  bool get hasData => points.length >= 2;
}

/// Quản lý dữ liệu biểu đồ theo khoá `coinId + timeframe`.
/// Ưu tiên lấy nến trực tiếp từ Crypto.com Exchange API khi có [exchangePair]
/// (nhanh, trực tiếp và ít bị giới hạn tần suất), tự động fallback sang CoinGecko.
class GraphProvider with ChangeNotifier {
  GraphProvider({
    CoinGeckoService? service,
    CryptoComService? exchangeService,
    this.ttl = const Duration(minutes: 2),
  })  : _service = service ?? CoinGeckoService(),
        _exchangeService = exchangeService ?? CryptoComService();

  final CoinGeckoService _service;
  final CryptoComService _exchangeService;
  final Duration ttl;
  final Map<String, ChartState> _states = {};
  final Map<String, Future<void>> _inflight = {};
  bool _disposed = false;

  static String _key(String id, ChartTimeframe tf) => '$id|${tf.name}';

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  ChartState stateFor(String id, ChartTimeframe tf) =>
      _states[_key(id, tf)] ?? const ChartState.loading();

  bool _isFresh(ChartState? s) =>
      s != null &&
      s.status == ChartStatus.ready &&
      s.hasData &&
      s.fetchedAt != null &&
      DateTime.now().difference(s.fetchedAt!) < ttl;

  Future<List<GraphPoint>> _fetchPreferred(
      String id, ChartTimeframe tf, String? exchangePair) async {
    // Khung 1Y ưu tiên CoinGecko (đủ 365 ngày), fallback Crypto.com (300 ngày).
    if (tf == ChartTimeframe.y1) {
      try {
        return await _service.fetchChart(id, tf);
      } catch (e) {
        if (exchangePair != null && exchangePair.isNotEmpty) {
          return await _exchangeService.fetchCandles(exchangePair, tf);
        }
        rethrow;
      }
    }

    // Các khung 1H..3M ưu tiên nến trực tiếp từ Crypto.com Exchange API.
    if (exchangePair != null && exchangePair.isNotEmpty) {
      try {
        return await _exchangeService.fetchCandles(exchangePair, tf);
      } catch (_) {
        // Rơi về CoinGecko nếu cặp chưa có đủ dữ liệu nến.
      }
    }
    return await _service.fetchChart(id, tf);
  }

  /// Tải biểu đồ. Bỏ qua nếu dữ liệu còn mới (trừ khi [force]).
  Future<void> load(
    String id,
    ChartTimeframe tf, {
    String? exchangePair,
    bool force = false,
  }) {
    final key = _key(id, tf);
    if (!force && _isFresh(_states[key])) return Future.value();
    final running = _inflight[key];
    if (running != null) return running;

    final previous = _states[key];
    _states[key] = ChartState(
      status: ChartStatus.loading,
      points: previous?.points ?? const [],
      fetchedAt: previous?.fetchedAt,
    );
    _notify();

    final future = () async {
      try {
        final points = await _fetchPreferred(id, tf, exchangePair);
        _states[key] = ChartState(
          status: ChartStatus.ready,
          points: points,
          fetchedAt: DateTime.now(),
        );
      } on ApiException catch (e) {
        _states[key] = ChartState(
          status: ChartStatus.error,
          points: previous?.points ?? const [],
          error: e,
          fetchedAt: previous?.fetchedAt,
        );
      } catch (_) {
        _states[key] = ChartState(
          status: ChartStatus.error,
          points: previous?.points ?? const [],
          error: const ApiException(ApiErrorType.invalidData),
          fetchedAt: previous?.fetchedAt,
        );
      } finally {
        _inflight.remove(key);
        _notify();
      }
    }();
    _inflight[key] = future;
    return future;
  }

  /// Tải lần lượt nhiều coin, truyền cặp Crypto.com Exchange nếu có.
  Future<void> loadMany(
    Iterable<String> ids,
    ChartTimeframe tf, {
    Map<String, String?> exchangePairs = const {},
    bool force = false,
  }) async {
    for (final id in ids) {
      if (_disposed) return;
      await load(id, tf, exchangePair: exchangePairs[id], force: force);
    }
  }

  void clear() {
    _states.clear();
    _notify();
  }
}
