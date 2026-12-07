import 'package:crytoapp/models/portfolio_transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CachedMarkets {
  final String raw;
  final DateTime savedAt;

  const CachedMarkets(this.raw, this.savedAt);
}

class LocalStorage {
  static const String _themeKey = 'theme';
  static const String _favoritesKey = 'favorites';

  // Khoá mới (USD). Khoá cũ `cached_markets_json` chứa giá VND nên bị xoá để
  // không bao giờ hiển thị nhầm dữ liệu cũ.
  static const String _marketsKey = 'cached_markets_usd_v1';
  static const String _marketsTimeKey = 'cached_markets_usd_v1_time';
  static const String _legacyVndMarketsKey = 'cached_markets_json';

  static String _portfolioKey(String? uid) => 'portfolio_tx_${uid ?? 'guest'}';

  // ---- Theme ----
  static Future<bool> saveTheme(String theme) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_themeKey, theme);
  }

  static Future<String?> getTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeKey);
  }

  // ---- Favorites ----
  static Future<bool> addFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = prefs.getStringList(_favoritesKey) ?? [];
    if (!favorites.contains(id)) favorites.add(id);
    return prefs.setStringList(_favoritesKey, favorites);
  }

  static Future<bool> removeFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = prefs.getStringList(_favoritesKey) ?? [];
    favorites.remove(id);
    return prefs.setStringList(_favoritesKey, favorites);
  }

  static Future<List<String>> fetchFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritesKey) ?? [];
  }

  // ---- Market cache (USD) ----
  static Future<void> saveMarketsCache(String raw) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_marketsKey, raw);
    await prefs.setInt(_marketsTimeKey, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<CachedMarkets?> loadMarketsCache() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacyVndMarketsKey)) {
      await prefs.remove(_legacyVndMarketsKey);
    }
    final raw = prefs.getString(_marketsKey);
    if (raw == null || raw.isEmpty) return null;
    final ms = prefs.getInt(_marketsTimeKey);
    return CachedMarkets(
      raw,
      ms == null ? DateTime.fromMillisecondsSinceEpoch(0) : DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }

  static Future<void> clearMarketsCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_marketsKey);
    await prefs.remove(_marketsTimeKey);
    await prefs.remove(_legacyVndMarketsKey);
  }

  // ---- Portfolio ----
  static Future<List<PortfolioTransaction>> loadTransactions(String? uid) async {
    final prefs = await SharedPreferences.getInstance();
    return PortfolioTransaction.decodeList(prefs.getString(_portfolioKey(uid)));
  }

  static Future<bool> saveTransactions(
      String? uid, List<PortfolioTransaction> list) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_portfolioKey(uid), PortfolioTransaction.encodeList(list));
  }
}
