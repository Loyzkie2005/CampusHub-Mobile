import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/session_controller.dart';
import 'buyer_recommendation_signals.dart';

class SearchHistoryService {
  SearchHistoryService._();
  static final instance = SearchHistoryService._();
  static const _maxSearches = 10;
  static const _maxViewed = 8;

  Future<String> _key(String kind) async {
    final user = await SessionController.instance.loadUser();
    return 'campushub_${kind}_${user?.id ?? 'guest'}';
  }

  Future<List<String>> searches() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(await _key('search_history')) ?? const [];
  }

  Future<List<String>> searchesFor(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList('campushub_search_history_$userId') ?? [])
        .map((term) => term.trim())
        .where((term) => term.length >= 2 && term.length <= 100)
        .take(_maxSearches)
        .toList();
  }

  Future<void> addSearch(String term) async {
    final t = term.trim();
    if (t.length < 2) return;
    final prefs = await SharedPreferences.getInstance();
    final userId = (await SessionController.instance.loadUser())?.id;
    final key = 'campushub_search_history_${userId ?? 'guest'}';
    final old = prefs.getStringList(key) ?? const <String>[];
    final list = [t, ...old.where((x) => x.toLowerCase() != t.toLowerCase())];
    await prefs.setStringList(key, list.take(_maxSearches).toList());
    BuyerRecommendationSignals.changed(userId);
  }

  Future<void> removeSearch(String term) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = (await SessionController.instance.loadUser())?.id;
    final key = 'campushub_search_history_${userId ?? 'guest'}';
    final list = (prefs.getStringList(key) ?? const <String>[])
        .where((x) => x.toLowerCase() != term.toLowerCase())
        .toList();
    await prefs.setStringList(key, list);
    BuyerRecommendationSignals.changed(userId);
  }

  Future<void> clearSearches() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = (await SessionController.instance.loadUser())?.id;
    await prefs.remove('campushub_search_history_${userId ?? 'guest'}');
    BuyerRecommendationSignals.changed(userId);
  }

  Future<List<int>> viewed() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(await _key('recently_viewed')) ??
            const <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .take(_maxViewed)
        .toList();
  }

  Future<void> addViewed(int productId) async {
    if (productId <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final key = await _key('recently_viewed');
    final old = prefs.getStringList(key) ?? const <String>[];
    final list = ['$productId', ...old.where((x) => x != '$productId')];
    await prefs.setStringList(key, list.take(_maxViewed).toList());
  }
}
