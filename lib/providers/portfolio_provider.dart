import 'package:crytoapp/models/LocalStorage.dart';
import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:crytoapp/utils/portfolio_calculator.dart';
import 'package:flutter/foundation.dart';

/// Giao dịch danh mục lưu cục bộ theo từng tài khoản (uid). Giá trị luôn là USD.
class PortfolioProvider with ChangeNotifier {
  PortfolioProvider();

  String? _uid;
  bool _loaded = false;
  bool _disposed = false;
  List<PortfolioTransaction> _transactions = [];

  bool get isLoaded => _loaded;
  List<PortfolioTransaction> get transactions =>
      List.unmodifiable(_transactions);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Nạp dữ liệu của [uid]. Gọi lại với cùng uid thì bỏ qua.
  Future<void> loadFor(String? uid) async {
    if (_loaded && _uid == uid) return;
    _uid = uid;
    _loaded = false;
    final list = await LocalStorage.loadTransactions(uid);
    if (_disposed) return;
    _transactions = list..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _loaded = true;
    _notify();
  }

  double heldQuantity(String coinId) =>
      PortfolioCalculator.heldQuantity(_transactions, coinId);

  /// coinId -> số lượng đang nắm giữ (> 0).
  Map<String, double> get currentQuantities {
    final map = <String, double>{};
    for (final h in PortfolioCalculator.computeHoldings(_transactions)) {
      if (h.quantity > 0) map[h.coinId] = h.quantity;
    }
    return map;
  }

  /// Thêm giao dịch. Trả về thông báo lỗi (tiếng Việt) hoặc null nếu thành công.
  Future<String?> addTransaction(PortfolioTransaction tx) async {
    if (!tx.quantity.isFinite || tx.quantity <= 0) {
      return 'Số lượng phải lớn hơn 0.';
    }
    if (!tx.pricePerUnit.isFinite || tx.pricePerUnit < 0) {
      return 'Giá không hợp lệ.';
    }
    final next = [..._transactions, tx];
    if (!PortfolioCalculator.isConsistent(next)) {
      return 'Số lượng bán vượt quá số lượng đang nắm giữ.';
    }
    _transactions = next..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _notify();
    await LocalStorage.saveTransactions(_uid, _transactions);
    return null;
  }

  /// Xoá giao dịch. Trả về thông báo lỗi hoặc null nếu thành công.
  Future<String?> removeTransaction(String id) async {
    final next = _transactions.where((t) => t.id != id).toList();
    if (!PortfolioCalculator.isConsistent(next)) {
      return 'Không thể xoá giao dịch này vì các lệnh bán sau đó sẽ vượt quá số lượng đang có.';
    }
    _transactions = next;
    _notify();
    await LocalStorage.saveTransactions(_uid, _transactions);
    return null;
  }
}
