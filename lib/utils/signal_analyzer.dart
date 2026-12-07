import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/utils/currency_formatter.dart';

enum SignalVerdict { buy, watch, caution }

/// Một chỉ báo đóng góp vào tín hiệu, kèm giá trị thật và lý do.
class SignalFactor {
  final String name;

  /// Giá trị đã định dạng, vd. "+4.20%", "RSI 72.1".
  final String value;

  /// +1 ủng hộ mua, -1 cảnh báo, 0 trung tính / chỉ để tham khảo.
  final int score;
  final String reason;

  const SignalFactor({
    required this.name,
    required this.value,
    required this.score,
    required this.reason,
  });
}

class SignalAnalysis {
  final List<SignalFactor> factors;
  final bool hasEnoughData;

  const SignalAnalysis({required this.factors, required this.hasEnoughData});

  int get score => factors.fold(0, (s, f) => s + f.score);

  /// Số chỉ báo ủng hộ mua / cảnh báo.
  int get positives => factors.where((f) => f.score > 0).length;
  int get negatives => factors.where((f) => f.score < 0).length;

  /// Tổng số chỉ báo có tham gia chấm điểm (không tính thông tin tham khảo).
  int get scoredCount => factors.where((f) => f.isScored).length;

  SignalVerdict get verdict {
    if (!hasEnoughData) return SignalVerdict.watch;
    if (score >= SignalAnalyzer.buyThreshold) return SignalVerdict.buy;
    if (score <= SignalAnalyzer.cautionThreshold) return SignalVerdict.caution;
    return SignalVerdict.watch;
  }

  String get verdictLabel {
    switch (verdict) {
      case SignalVerdict.buy:
        return 'Nghiêng về MUA';
      case SignalVerdict.caution:
        return 'THẬN TRỌNG';
      case SignalVerdict.watch:
        return 'QUAN SÁT';
    }
  }

  /// Câu tóm tắt nêu rõ cơ sở của kết luận.
  String get summary {
    if (!hasEnoughData) {
      return 'Chưa đủ dữ liệu để đánh giá.';
    }
    final pos = factors.where((f) => f.score > 0).map((f) => f.name).toList();
    final neg = factors.where((f) => f.score < 0).map((f) => f.name).toList();
    final b = StringBuffer();
    switch (verdict) {
      case SignalVerdict.buy:
        b.write('Có $positives/$scoredCount chỉ báo ủng hộ: ${pos.join(', ')}.');
        break;
      case SignalVerdict.caution:
        b.write('Có $negatives/$scoredCount chỉ báo cảnh báo: ${neg.join(', ')}.');
        break;
      case SignalVerdict.watch:
        b.write('Các chỉ báo chưa đồng thuận ($positives ủng hộ, $negatives cảnh báo).');
        break;
    }
    if (verdict == SignalVerdict.buy && neg.isNotEmpty) {
      b.write(' Lưu ý: ${neg.join(', ')} đang cảnh báo.');
    }
    return b.toString();
  }
}

extension on SignalFactor {
  bool get isScored => name != 'Cách đỉnh lịch sử';
}

/// Phân tích kỹ thuật minh bạch dựa HOÀN TOÀN trên dữ liệu thị trường USD thật
/// (giá, biến động 24h, sparkline 7 ngày, khối lượng, vốn hóa). Không có số
/// "độ tin cậy" bịa ra: mỗi kết luận đều liệt kê chỉ báo và giá trị dẫn tới nó.
class SignalAnalyzer {
  SignalAnalyzer._();

  static const int buyThreshold = 2;
  static const int cautionThreshold = -2;

  /// RSI (Wilder) từ chuỗi giá. Trả về null nếu không đủ dữ liệu.
  static double? rsi(List<double> prices, {int period = 14}) {
    if (prices.length <= period) return null;
    double gain = 0;
    double loss = 0;
    for (int i = 1; i <= period; i++) {
      final d = prices[i] - prices[i - 1];
      if (d >= 0) {
        gain += d;
      } else {
        loss -= d;
      }
    }
    double avgGain = gain / period;
    double avgLoss = loss / period;
    for (int i = period + 1; i < prices.length; i++) {
      final d = prices[i] - prices[i - 1];
      final g = d > 0 ? d : 0.0;
      final l = d < 0 ? -d : 0.0;
      avgGain = (avgGain * (period - 1) + g) / period;
      avgLoss = (avgLoss * (period - 1) + l) / period;
    }
    if (avgLoss == 0) return avgGain == 0 ? 50 : 100;
    final rs = avgGain / avgLoss;
    return 100 - 100 / (1 + rs);
  }

  static SignalAnalysis analyze(CryptoCurrency coin) {
    final factors = <SignalFactor>[];
    final double? pct = coin.priceChangePercentage24;

    if (pct == null || coin.currentPrice == null) {
      return const SignalAnalysis(factors: [], hasEnoughData: false);
    }

    // 1. Động lượng 24h
    if (pct >= 3) {
      factors.add(SignalFactor(
        name: 'Động lượng 24h',
        value: CurrencyFormatter.percent(pct),
        score: 1,
        reason: 'Giá tăng mạnh trong 24h qua, cho thấy lực mua đang chiếm ưu thế.',
      ));
    } else if (pct <= -3) {
      factors.add(SignalFactor(
        name: 'Động lượng 24h',
        value: CurrencyFormatter.percent(pct),
        score: -1,
        reason: 'Giá giảm mạnh trong 24h qua, áp lực bán vẫn lớn.',
      ));
    } else {
      factors.add(SignalFactor(
        name: 'Động lượng 24h',
        value: CurrencyFormatter.percent(pct),
        score: 0,
        reason: 'Biến động 24h nhỏ (dưới ±3%), chưa tạo xu hướng rõ.',
      ));
    }

    // 2. Xu hướng 7 ngày (từ sparkline)
    final spark = coin.sparkline;
    if (spark.length >= 2 && spark.first > 0) {
      final change7 = (spark.last - spark.first) / spark.first * 100;
      if (change7 >= 5) {
        factors.add(SignalFactor(
          name: 'Xu hướng 7 ngày',
          value: CurrencyFormatter.percent(change7),
          score: 1,
          reason: 'Giá đã tăng trong 7 ngày qua: xu hướng trung hạn đang đi lên.',
        ));
      } else if (change7 <= -5) {
        factors.add(SignalFactor(
          name: 'Xu hướng 7 ngày',
          value: CurrencyFormatter.percent(change7),
          score: -1,
          reason: 'Giá đã giảm trong 7 ngày qua: xu hướng trung hạn đang đi xuống.',
        ));
      } else {
        factors.add(SignalFactor(
          name: 'Xu hướng 7 ngày',
          value: CurrencyFormatter.percent(change7),
          score: 0,
          reason: 'Giá đi ngang trong 7 ngày qua (dưới ±5%).',
        ));
      }
    }

    // 3. RSI(14) trên chuỗi giá theo giờ
    final r = rsi(spark);
    if (r != null) {
      final String v = 'RSI ${r.toStringAsFixed(1)}';
      if (r > 70) {
        factors.add(SignalFactor(
          name: 'RSI (quá mua)',
          value: v,
          score: -1,
          reason: 'RSI trên 70: giá đã tăng nóng, rủi ro điều chỉnh ngắn hạn cao.',
        ));
      } else if (r < 30) {
        factors.add(SignalFactor(
          name: 'RSI (quá bán)',
          value: v,
          score: 0,
          reason: 'RSI dưới 30: bán quá đà, có thể hồi nhưng chưa có xác nhận đảo chiều.',
        ));
      } else {
        factors.add(SignalFactor(
          name: 'RSI',
          value: v,
          score: 0,
          reason: 'RSI trong vùng 30-70: chưa quá mua hay quá bán.',
        ));
      }
    }

    // 4. Vị trí trong biên độ 24h
    final pos = coin.rangePosition;
    if (pos != null) {
      final String v = '${(pos * 100).toStringAsFixed(0)}% biên độ';
      if (pos >= 0.66) {
        factors.add(SignalFactor(
          name: 'Vị trí biên độ 24h',
          value: v,
          score: 1,
          reason: 'Giá đang ở nửa trên của biên độ 24h: phe mua giữ được giá.',
        ));
      } else if (pos <= 0.33) {
        factors.add(SignalFactor(
          name: 'Vị trí biên độ 24h',
          value: v,
          score: -1,
          reason: 'Giá đang sát đáy biên độ 24h: phe bán đang kiểm soát.',
        ));
      } else {
        factors.add(SignalFactor(
          name: 'Vị trí biên độ 24h',
          value: v,
          score: 0,
          reason: 'Giá ở giữa biên độ 24h.',
        ));
      }
    }

    // 5. Thanh khoản (khối lượng / vốn hóa)
    final vol = coin.totalVolume;
    final cap = coin.marketCap;
    if (vol != null && cap != null && cap > 0) {
      final ratio = vol / cap;
      final String v = '${(ratio * 100).toStringAsFixed(1)}% vốn hóa';
      if (ratio >= 0.08) {
        factors.add(SignalFactor(
          name: 'Thanh khoản 24h',
          value: v,
          score: 1,
          reason: 'Khối lượng giao dịch lớn so với vốn hóa: dòng tiền đang quan tâm.',
        ));
      } else if (ratio < 0.01) {
        factors.add(SignalFactor(
          name: 'Thanh khoản 24h',
          value: v,
          score: -1,
          reason: 'Khối lượng rất thấp so với vốn hóa: thanh khoản mỏng, dễ trượt giá.',
        ));
      } else {
        factors.add(SignalFactor(
          name: 'Thanh khoản 24h',
          value: v,
          score: 0,
          reason: 'Khối lượng giao dịch ở mức bình thường.',
        ));
      }
    }

    // 6. Khoảng cách tới đỉnh lịch sử (chỉ tham khảo, không chấm điểm)
    final ath = coin.ath;
    final price = coin.currentPrice;
    if (ath != null && ath > 0 && price != null) {
      final down = (price - ath) / ath * 100;
      factors.add(SignalFactor(
        name: 'Cách đỉnh lịch sử',
        value: CurrencyFormatter.percent(down),
        score: 0,
        reason:
            'Đỉnh lịch sử ${CurrencyFormatter.usd(ath)}. Chỉ để tham khảo, không tính vào điểm.',
      ));
    }

    return SignalAnalysis(factors: factors, hasEnoughData: true);
  }
}
