import 'dart:math' as math;

/// Định dạng tiền tệ / số liệu thống nhất cho toàn ứng dụng. Mọi giá trị tiền
/// trong app đều là USD (CoinGecko `vs_currency=usd`), nên đây là nơi DUY NHẤT
/// quyết định cách hiển thị.
///
/// Ví dụ: `$95,420.50`, `$2,450.25`, `$0.000125`, `+3.25%`, `-1.45%`.
class CurrencyFormatter {
  CurrencyFormatter._();

  static const String currencyCode = 'USD';
  static const String symbol = r'$';

  /// Hiển thị khi không có dữ liệu.
  static const String placeholder = '—';

  static bool _invalid(double? v) => v == null || v.isNaN || v.isInfinite;

  /// Thêm dấu phân cách hàng nghìn (`,`) cho chuỗi số nguyên không dấu.
  static String groupDigits(String digits) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  static String _fixedGrouped(double absValue, int decimals) {
    final String fixed = absValue.toStringAsFixed(decimals);
    final int dot = fixed.indexOf('.');
    final String intPart = dot == -1 ? fixed : fixed.substring(0, dot);
    final String frac = dot == -1 ? '' : fixed.substring(dot);
    return '${groupDigits(intPart)}$frac';
  }

  /// Số chữ số thập phân cần để hiển thị giá nhỏ (<1) với ~3 chữ số có nghĩa.
  static int decimalsForSmall(double absValue) {
    if (absValue <= 0) return 2;
    final int magnitude = (math.log(absValue) / math.ln10).floor();
    return math.min(8, math.max(4, -magnitude + 2));
  }

  /// Giá USD: `$95,420.50`, `$0.000125`. Giá trị âm: `-$1,234.50`.
  static String usd(double? value, {bool showSign = false}) {
    if (_invalid(value)) return placeholder;
    final double abs = value!.abs();
    String body;
    if (abs >= 1 || abs == 0) {
      body = _fixedGrouped(abs, 2);
    } else if (abs < 1e-8) {
      body = '0.00000001';
      return '${value < 0 ? '-' : (showSign ? '+' : '')}<$symbol$body';
    } else {
      body = _fixedGrouped(abs, decimalsForSmall(abs));
    }
    final bool isZero = double.parse(body.replaceAll(',', '')) == 0;
    final String sign = isZero
        ? (showSign ? '+' : '')
        : (value < 0 ? '-' : (showSign ? '+' : ''));
    return '$sign$symbol$body';
  }

  /// Số tiền lớn dạng rút gọn: `$1.30T`, `$32.48B`, `$1.20M`.
  static String compactUsd(double? value) {
    if (_invalid(value)) return placeholder;
    final double abs = value!.abs();
    final String sign = value < 0 ? '-' : '';
    if (abs >= 1e12) return '$sign$symbol${(abs / 1e12).toStringAsFixed(2)}T';
    if (abs >= 1e9) return '$sign$symbol${(abs / 1e9).toStringAsFixed(2)}B';
    if (abs >= 1e6) return '$sign$symbol${(abs / 1e6).toStringAsFixed(2)}M';
    if (abs >= 1000) return '$sign$symbol${_fixedGrouped(abs, 0)}';
    return usd(value);
  }

  /// Phần trăm có dấu: `+3.25%`, `-1.45%`, `0.00%`.
  static String percent(double? value, {bool showSign = true}) {
    if (_invalid(value)) return placeholder;
    final String fixed = value!.abs().toStringAsFixed(2);
    final bool isZero = double.parse(fixed) == 0;
    if (isZero) return '0.00%';
    final String sign = value < 0 ? '-' : (showSign ? '+' : '');
    return '$sign$fixed%';
  }

  /// Nguồn cung: `19.80M`, `120.45M`, `1.20B`.
  static String supply(double? value) {
    if (_invalid(value) || value == 0) return placeholder;
    final double abs = value!.abs();
    if (abs >= 1e12) return '${(abs / 1e12).toStringAsFixed(2)}T';
    if (abs >= 1e9) return '${(abs / 1e9).toStringAsFixed(2)}B';
    if (abs >= 1e6) return '${(abs / 1e6).toStringAsFixed(2)}M';
    if (abs >= 1e3) return _fixedGrouped(abs, 0);
    return abs.toStringAsFixed(abs >= 1 ? 2 : 4);
  }

  /// Số lượng coin nắm giữ: tối đa 8 chữ số thập phân, bỏ số 0 thừa.
  static String quantity(double? value) {
    if (_invalid(value)) return placeholder;
    final double abs = value!.abs();
    String s = abs >= 1000 ? _fixedGrouped(abs, 2) : abs.toStringAsFixed(8);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return '${value < 0 ? '-' : ''}$s';
  }

  /// Nhãn trục Y của biểu đồ. [step] là khoảng cách giữa hai vạch chia,
  /// dùng để chọn số chữ số thập phân sao cho các nhãn không bị trùng nhau.
  static String axisUsd(double value, double step) {
    if (_invalid(value)) return placeholder;
    final double abs = value.abs();
    int decimals;
    if (step >= 1) {
      decimals = 0;
    } else if (step > 0) {
      decimals = math.min(8, (-(math.log(step) / math.ln10)).ceil());
    } else {
      decimals = 2;
    }
    final String sign = value < 0 ? '-' : '';
    return '$sign$symbol${_fixedGrouped(abs, decimals)}';
  }

  /// Phân tích chuỗi người dùng nhập (chấp nhận `,` làm dấu thập phân hoặc
  /// phân cách nghìn kiểu `1,234.5`). Trả về null nếu không hợp lệ.
  static double? parseInput(String raw) {
    String s = raw.trim().replaceAll(' ', '').replaceAll(r'$', '');
    if (s.isEmpty) return null;
    final bool hasDot = s.contains('.');
    final bool hasComma = s.contains(',');
    if (hasDot && hasComma) {
      s = s.replaceAll(',', '');
    } else if (hasComma) {
      // "1,5" -> 1.5 ; "1,234" -> 1234 (3 chữ số sau dấu phẩy = phân cách nghìn)
      final List<String> parts = s.split(',');
      if (parts.length == 2 && parts[1].length != 3) {
        s = '${parts[0]}.${parts[1]}';
      } else {
        s = s.replaceAll(',', '');
      }
    }
    final double? v = double.tryParse(s);
    if (v == null || v.isNaN || v.isInfinite) return null;
    return v;
  }
}
