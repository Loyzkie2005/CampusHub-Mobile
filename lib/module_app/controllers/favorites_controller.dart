import 'package:get/get.dart';
import 'controller_registry.dart';
import 'session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesController extends GetxController {
  FavoritesController();
  static FavoritesController get instance =>
      permanentController(FavoritesController.new);
  static const _storageKey = 'campushub_favorite_products';
  final Set<String> _favoriteKeys = <String>{};
  String? _scope;
  bool _loaded = false;
  int _generation = 0;
  Future<void> _writes = Future.value();
  int _revision = 0;
  int get revision => _revision;
  String? get accountRef => _scope;
  bool get loaded => _loaded;
  String get _key => '$_storageKey:${_scope ?? 'guest'}';

  void selectAccount(int? userId) {
    final scope = userId == null ? 'guest' : 'mobile:$userId';
    if (_scope == scope) return;
    _scope = scope;
    _generation++;
    _revision++;
    _favoriteKeys.clear();
    _loaded = false;
    update();
  }

  Future<void> load() async {
    final user = await SessionController.instance.loadUser();
    selectAccount(user?.id);
    if (_loaded) return;
    final generation = _generation;
    final preferences = await SharedPreferences.getInstance();
    if (generation != _generation || _loaded) return;
    _favoriteKeys
      ..clear()
      ..addAll(preferences.getStringList(_key) ?? const <String>[]);
    _loaded = true;
    update();
  }

  bool isFavorite(String key) => _favoriteKeys.contains(key);
  Future<List<int>> productIdsFor(int userId) async {
    await load();
    if (_scope != 'mobile:$userId') return [];
    return _favoriteKeys
        .where((key) => key.startsWith('id:'))
        .map((key) => int.tryParse(key.substring(3)))
        .whereType<int>()
        .where((id) => id > 0)
        .take(50)
        .toList();
  }

  Future<void> toggle(String key) async {
    final scope = _scope;
    await load();
    if (!_loaded || (scope != null && scope != _scope)) return;
    if (!_favoriteKeys.remove(key)) _favoriteKeys.add(key);
    final storage = _key;
    final values = _favoriteKeys.toList();
    _revision++;
    update();
    // Each write captures its original account; sequential writes prevent
    // a slower previous toggle from overriding a later one.
    final write = _writes.catchError((Object _) {}).then((_) async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(storage, values);
    });
    _writes = write;
    await write;
  }
}

String favoriteKeyForProduct({int? id, required String name}) {
  return id == null ? 'name:$name' : 'id:$id';
}
