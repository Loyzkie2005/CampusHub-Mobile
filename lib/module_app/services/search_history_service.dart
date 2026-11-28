import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/session_controller.dart';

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

  Future<void> addSearch(String term) async {
    final t = term.trim();
    if (t.length < 2) return;
    final prefs = await SharedPreferences.getInstance();
    final key = await _key('search_history');
    final old = prefs.getStringList(key) ?? const <String>[];
    final list = [t, ...old.where((x) => x.toLowerCase() != t.toLowerCase())];
    await prefs.setStringList(key, list.take(_maxSearches).toList());
  }

  Future<void> removeSearch(String term) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _key('search_history');
    final list = (prefs.getStringList(key) ?? const <String>[])
        .where((x) => x.toLowerCase() != term.toLowerCase())
        .toList();
    await prefs.setStringList(key, list);
  }

  Future<void> clearSearches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(await _key('search_history'));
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
