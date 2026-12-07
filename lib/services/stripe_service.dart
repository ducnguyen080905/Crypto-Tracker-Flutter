import 'dart:convert';
import 'package:http/http.dart' as http;

class StripePaymentResult {
  final bool success;
  final String? paymentIntentId;
  final String? status;
  final double amountUsd;
  final String message;

  const StripePaymentResult({
    required this.success,
    this.paymentIntentId,
    this.status,
    required this.amountUsd,
    required this.message,
  });
}

class StripeService {
  StripeService._();

  /// Truyền khóa khi build nội bộ: --dart-define-from-file=dart_defines.json
  /// Nếu build bản public (APKPure) không nhúng secret key, hệ thống tự chuyển sang chế độ Sandbox Demo cục bộ để bảo mật khóa.
  static const String _secretKey = String.fromEnvironment('STRIPE_SECRET_KEY');

  static bool get hasKey => _secretKey.isNotEmpty;

  static const String _baseUrl = 'https://api.stripe.com/v1';

  /// Ánh xạ số thẻ test sang PaymentMethod token chuẩn của Stripe Sandbox
  static String resolveTestPaymentMethod(String rawCardNumber) {
    final cleaned = rawCardNumber.replaceAll(RegExp(r'\s+|-'), '');
    if (cleaned.startsWith('5555') || cleaned.startsWith('5105')) {
      return 'pm_card_mastercard';
    } else if (cleaned.endsWith('0002')) {
      return 'pm_card_chargeDeclined';
    } else if (cleaned.endsWith('9995')) {
      return 'pm_card_chargeDeclinedInsufficientFunds';
    } else if (cleaned.startsWith('3782') || cleaned.startsWith('3714')) {
      return 'pm_card_amex';
    }
    return 'pm_card_visa';
  }

  /// Tạo và xác nhận giao dịch PaymentIntent trực tiếp trên Stripe Sandbox (USD)
  static Future<StripePaymentResult> processUsdPayment({
    required double amountUsd,
    required String description,
    required String cardNumber,
    Map<String, String>? metadata,
  }) async {
    final int amountCents = (amountUsd * 100).round();
    if (amountCents < 100) {
      return StripePaymentResult(
        success: false,
        amountUsd: amountUsd,
        message: 'Số tiền thanh toán tối thiểu qua Stripe là \$1.00 USD.',
      );
    }

    try {
      final String paymentMethod = resolveTestPaymentMethod(cardNumber);

      // Chế độ Demo cục bộ khi build bản public không đính kèm secret key
      if (!hasKey) {
        await Future<void>.delayed(const Duration(milliseconds: 650));
        if (paymentMethod == 'pm_card_chargeDeclined' ||
            paymentMethod == 'pm_card_chargeDeclinedInsufficientFunds') {
          return StripePaymentResult(
            success: false,
            status: 'failed',
            amountUsd: amountUsd,
            message: 'Thẻ thử nghiệm bị từ chối (Stripe Sandbox Demo).',
          );
        }
        final demoId =
            'pi_demo_${DateTime.now().millisecondsSinceEpoch}';
        return StripePaymentResult(
          success: true,
          paymentIntentId: demoId,
          status: 'succeeded',
          amountUsd: amountUsd,
          message: 'Thanh toán qua Stripe Sandbox thành công!',
        );
      }

      final Map<String, String> body = {
        'amount': amountCents.toString(),
        'currency': 'usd',
        'payment_method': paymentMethod,
        'confirm': 'true',
        'description': description,
        'automatic_payment_methods[enabled]': 'true',
        'automatic_payment_methods[allow_redirects]': 'never',
      };

      if (metadata != null) {
        metadata.forEach((key, value) {
          body['metadata[$key]'] = value;
        });
      }

      final response = await http
          .post(
            Uri.parse('$_baseUrl/payment_intents'),
            headers: {
              'Authorization': 'Bearer $_secretKey',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 && data['status'] == 'succeeded') {
        return StripePaymentResult(
          success: true,
          paymentIntentId: data['id']?.toString(),
          status: data['status']?.toString(),
          amountUsd: amountUsd,
          message: 'Thanh toán qua Stripe thành công!',
        );
      } else {
        final dynamic errorObj = data['error'];
        String errorMsg = 'Giao dịch bị từ chối bởi cổng thanh toán Stripe.';
        if (errorObj is Map && errorObj['message'] != null) {
          errorMsg = errorObj['message'].toString();
        }
        return StripePaymentResult(
          success: false,
          paymentIntentId: data['id']?.toString(),
          status: data['status']?.toString() ?? 'failed',
          amountUsd: amountUsd,
          message: errorMsg,
        );
      }
    } catch (e) {
      return StripePaymentResult(
        success: false,
        amountUsd: amountUsd,
        message: 'Lỗi kết nối tới máy chủ Stripe: $e',
      );
    }
  }
}
