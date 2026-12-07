import 'dart:convert';
import 'dart:math';

import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:http/http.dart' as http;

/// Kết quả dự đoán giá 24h từ AI (USD), kèm cơ sở dữ liệu tạo ra dự đoán.
class AIPrediction {
  final double upProb; // %
  final double downProb; // %
  final double sidewaysProb; // %
  final double targetPrice; // USD
  final double rangeLow; // USD
  final double rangeHigh; // USD
  final String horizon;
  final String risk; // Thấp / Trung bình / Cao
  final String summary;
  final List<String> basis; // Cơ sở dữ liệu & lập luận
  final bool isLocal; // true = mô hình thống kê cục bộ, false = Gemini AI

  const AIPrediction({
    required this.upProb,
    required this.downProb,
    required this.sidewaysProb,
    required this.targetPrice,
    required this.rangeLow,
    required this.rangeHigh,
    required this.horizon,
    required this.risk,
    required this.summary,
    this.basis = const [],
    this.isLocal = false,
  });
}

class AIService {
  /// Chạy app với: flutter run --dart-define=GEMINI_API_KEY=xxxx
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const List<String> _models = [
    'gemini-2.5-flash-lite',
    'gemini-2.5-flash',
    'gemini-flash-latest',
  ];

  static bool get hasKey => _apiKey.isNotEmpty;

  static Future<String> _generate(String prompt,
      {bool json = false, double temperature = 0.3}) async {
    Object? lastError;
    for (final model in _models) {
      try {
        final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
        final res = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': _apiKey,
              },
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': prompt}
                    ]
                  }
                ],
                'generationConfig': {
                  if (json) 'responseMimeType': 'application/json',
                  'temperature': temperature,
                },
              }),
            )
            .timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) {
          lastError = 'HTTP ${res.statusCode} ($model)';
          continue;
        }
        final body = jsonDecode(res.body);
        final parts = body['candidates'][0]['content']['parts'] as List;
        final text = parts.map((p) => p['text'] ?? '').join();
        if (text.toString().trim().isEmpty) {
          lastError = 'empty ($model)';
          continue;
        }
        return text.toString();
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Gemini failed: $lastError');
  }

  /// Hỏi đáp AI với dữ liệu thị trường thực tế (USD) và kết quả chấm điểm kỹ thuật.
  static Future<String> chat(
      String question, List<CryptoCurrency> markets) async {
    final top = markets.take(15).map((c) {
      final signal = SignalAnalyzer.analyze(c);
      final pct = CurrencyFormatter.percent(c.priceChangePercentage24);
      final price = CurrencyFormatter.usd(c.currentPrice);
      final cap = CurrencyFormatter.compactUsd(c.marketCap);
      final vol = CurrencyFormatter.compactUsd(c.totalVolume);
      final factorDetail = signal.factors
          .map((f) => '${f.name}: ${f.value} (${f.score > 0 ? "+1" : f.score < 0 ? "-1" : "0"})')
          .join('; ');
      return '${c.symbolUpper} (${c.name}): giá $price, 24h $pct, vốn hóa $cap, KL 24h $vol | Đánh giá: ${signal.verdictLabel} (${signal.score >= 0 ? "+${signal.score}" : signal.score} điểm) [$factorDetail]';
    });
    final prompt = '''
Bạn là trợ lý phân tích thị trường crypto trong ứng dụng theo dõi giá bằng USD.
Quy tắc bắt buộc:
1. Chỉ sử dụng số liệu thực tế được cung cấp bên dưới (đơn vị USD). Không tự bịa giá hay phần trăm không có trong dữ liệu.
2. Khi giải thích hoặc đề xuất theo dõi/mua, PHẢI nêu rõ cơ sở từ dữ liệu (biến động 24h, xu hướng 7 ngày, thanh khoản, vị trí trong biên độ 24h, RSI).
3. Trả lời bằng tiếng Việt ngắn gọn, rõ ràng (tối đa ~10 dòng).
4. Phân biệt rõ số liệu thị trường và nhận định tham khảo; nhắc đây không phải lời khuyên đầu tư.

Dữ liệu thị trường hiện tại (Top 15 theo vốn hóa, USD):
${top.join('\n')}

Câu hỏi của người dùng: $question
''';
    return (await _generate(prompt, temperature: 0.4)).trim();
  }

  static Future<AIPrediction> predict(
      CryptoCurrency coin, List<GraphPoint> points) async {
    final prices = _sample(points, 40);
    if (!hasKey) {
      return _localEstimate(coin, prices);
    }
    try {
      return await _callGemini(coin, prices);
    } catch (_) {
      return _localEstimate(coin, prices);
    }
  }

  static List<double> _sample(List<GraphPoint> points, int maxCount) {
    if (points.isEmpty) return [];
    if (points.length <= maxCount) return points.map((p) => p.price).toList();
    final step = points.length / maxCount;
    return List.generate(maxCount, (i) => points[(i * step).floor()].price);
  }

  static Future<AIPrediction> _callGemini(
      CryptoCurrency coin, List<double> prices) async {
    final double price = coin.currentPrice ?? 0;
    final analysis = SignalAnalyzer.analyze(coin);
    final factorsText = analysis.factors
        .map((f) => '- ${f.name}: ${f.value} (${f.reason})')
        .join('\n');

    final prompt = '''
Bạn là chuyên gia phân tích định lượng crypto. Dựa vào dữ liệu USD sau, ước tính kịch bản giá 24 GIỜ tới.
Coin: ${coin.name} (${coin.symbolUpper}), đơn vị: USD.
Giá hiện tại: ${CurrencyFormatter.usd(price)}
Thay đổi 24h: ${CurrencyFormatter.percent(coin.priceChangePercentage24)}
Biên độ 24h (Thấp / Cao): ${CurrencyFormatter.usd(coin.low24)} / ${CurrencyFormatter.usd(coin.high24)}
Vốn hóa: ${CurrencyFormatter.compactUsd(coin.marketCap)}, Khối lượng 24h: ${CurrencyFormatter.compactUsd(coin.totalVolume)}, hạng #${coin.marketCapRank ?? '-'}
Các chỉ báo kỹ thuật hiện tại:
$factorsText
Chuỗi giá gần đây theo USD (cũ -> mới): ${prices.map((e) => e.toStringAsPrecision(6)).toList()}

Trả về DUY NHẤT một JSON hợp lệ:
{
  "up_prob": số 0-100,
  "down_prob": số 0-100,
  "sideways_prob": số 0-100 (tổng = 100),
  "target_price": giá mục tiêu USD sau 24h (số thực),
  "range_low": vùng thấp USD (số thực),
  "range_high": vùng cao USD (số thực),
  "risk": "Thấp" | "Trung bình" | "Cao",
  "summary": "2-3 câu tiếng Việt giải thích ngắn gọn",
  "basis": ["3 gạch đầu dòng ngắn gọn nêu rõ cơ sở số liệu dẫn tới nhận định trên"]
}
''';

    final text = await _generate(prompt, json: true);
    final cleaned = text
        .trim()
        .replaceAll(RegExp(r'^```(json)?', multiLine: false), '')
        .replaceAll('```', '')
        .trim();
    final j = jsonDecode(cleaned) as Map<String, dynamic>;

    double n(dynamic v, double d) =>
        v is num ? v.toDouble() : (double.tryParse('$v') ?? d);

    double up = n(j['up_prob'], 33);
    double down = n(j['down_prob'], 33);
    double side = n(j['sideways_prob'], 34);
    final total = up + down + side;
    if (total <= 0) {
      up = 33.3;
      down = 33.3;
      side = 33.4;
    } else {
      up = up / total * 100;
      down = down / total * 100;
      side = side / total * 100;
    }

    final rawBasis = j['basis'];
    final List<String> basis = rawBasis is List
        ? rawBasis.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : analysis.factors.take(3).map((f) => '${f.name}: ${f.value}').toList();

    return AIPrediction(
      upProb: up,
      downProb: down,
      sidewaysProb: side,
      targetPrice: n(j['target_price'], price),
      rangeLow: n(j['range_low'], price * 0.97),
      rangeHigh: n(j['range_high'], price * 1.03),
      horizon: '24 giờ tới',
      risk: (j['risk'] ?? 'Trung bình').toString(),
      summary: (j['summary'] ?? '').toString(),
      basis: basis,
      isLocal: false,
    );
  }

  /// Ước lượng thống kê cục bộ (hồi quy tuyến tính + độ lệch chuẩn lợi suất),
  /// kèm danh sách cơ sở minh bạch để người dùng kiểm chứng.
  static AIPrediction _localEstimate(
      CryptoCurrency coin, List<double> prices) {
    final price = coin.currentPrice ?? 0;
    double slopePct = (coin.priceChangePercentage24 ?? 0) / 24;
    double volPct = 2.0;

    if (prices.length >= 5) {
      final n = prices.length;
      final xs = List.generate(n, (i) => i.toDouble());
      final xm = xs.reduce((a, b) => a + b) / n;
      final ym = prices.reduce((a, b) => a + b) / n;
      double num = 0, den = 0;
      for (int i = 0; i < n; i++) {
        num += (xs[i] - xm) * (prices[i] - ym);
        den += (xs[i] - xm) * (xs[i] - xm);
      }
      final slope = den == 0 ? 0.0 : num / den;
      slopePct = ym == 0 ? 0.0 : slope / ym * 100;
      final rets = <double>[];
      for (int i = 1; i < n; i++) {
        if (prices[i - 1] != 0) {
          rets.add((prices[i] - prices[i - 1]) / prices[i - 1] * 100);
        }
      }
      if (rets.isNotEmpty) {
        final m = rets.reduce((a, b) => a + b) / rets.length;
        final v =
            rets.map((r) => pow(r - m, 2)).reduce((a, b) => a + b) / rets.length;
        volPct = sqrt(v) * sqrt(24);
      }
    }

    final drift = (slopePct * 6).clamp(-8.0, 8.0);
    final z = drift / max(volPct, 0.5);
    final upRaw = 1 / (1 + exp(-1.6 * z)) * 100;
    final sideways = (28 - z.abs() * 8).clamp(8.0, 30.0);
    final up = upRaw * (100 - sideways) / 100;
    final down = 100 - sideways - up;

    final target = price * (1 + drift / 100);
    final band = max(volPct, 1.0) / 100 * price;
    final String risk = volPct > 6 ? 'Cao' : (volPct > 3 ? 'Trung bình' : 'Thấp');

    final analysis = SignalAnalyzer.analyze(coin);
    final basis = <String>[
      'Độ dốc hồi quy chuỗi giá (${prices.length} điểm): ${drift >= 0 ? '+' : ''}${drift.toStringAsFixed(2)}% kỳ vọng ngắn hạn.',
      'Độ biến động quy đổi 24h: ~${volPct.toStringAsFixed(1)}% → mức rủi ro $risk.',
      if (analysis.hasEnoughData) analysis.summary,
    ];

    return AIPrediction(
      upProb: up,
      downProb: down,
      sidewaysProb: sideways,
      targetPrice: target,
      rangeLow: max(0, target - band),
      rangeHigh: target + band,
      horizon: '24 giờ tới',
      risk: risk,
      summary:
          'Ước lượng định lượng cục bộ từ ${prices.isEmpty ? "biến động 24h" : "${prices.length} điểm giá gần nhất"} và độ biến động ~${volPct.toStringAsFixed(1)}%.',
      basis: basis,
      isLocal: true,
    );
  }
}
