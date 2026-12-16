import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

/// Account-scoped recent cart intent, not the legacy device-wide cart.
abstract final class BuyerRecommendationSignals {
  static final _changes = StreamController<int>.broadcast();
  static Stream<int> get changes => _changes.stream;
  static void changed(int? userId) {
    if (userId != null) _changes.add(userId);
  }

  static String _key(int id) => 'campushub_recommendation_cart_$id';
  static Future<void> _writes = Future.value();
  static List<String> _recent(List<String> rows) {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    return rows
        .where((row) {
          final parts = row.split(':');
          return parts.length == 2 &&
              (int.tryParse(parts[0]) ?? 0) > 0 &&
              (int.tryParse(parts[1]) ?? 0) >= cutoff;
        })
        .take(20)
        .toList();
  }

  static Future<List<int>> cartIdsFor(int userId) async {
    await _writes.catchError((Object _) {});
    final prefs = await SharedPreferences.getInstance();
    return _recent(
      prefs.getStringList(_key(userId)) ?? [],
    ).map((row) => int.parse(row.split(':').first)).toList();
  }

  static Future<void> recordCart(int userId, int productId) {
    if (productId <= 0) return Future.value();
    final write = _writes.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final key = _key(userId);
      final rows = _recent(prefs.getStringList(key) ?? []);
      final prefix = '$productId:';
      await prefs.setStringList(
        key,
        [
          '$prefix${DateTime.now().millisecondsSinceEpoch}',
          ...rows.where((row) => !row.startsWith(prefix)),
        ].take(20).toList(),
      );
      changed(userId);
    });
    _writes = write;
    return write;
  }
}
