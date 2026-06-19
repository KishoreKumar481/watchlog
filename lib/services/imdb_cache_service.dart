import 'package:hive_flutter/hive_flutter.dart';

class ImdbCacheService {
  static const String _boxName = 'imdb_cache';
  static ImdbCacheService? _instance;
  late Box<double> _box;

  ImdbCacheService._();

  static Future<ImdbCacheService> init() async {
    if (_instance != null) return _instance!;
    _instance = ImdbCacheService._();
    _instance!._box = await Hive.openBox<double>(_boxName);
    return _instance!;
  }

  static ImdbCacheService get instance {
    if (_instance == null) {
      throw Exception('ImdbCacheService not initialized. Call init() first.');
    }
    return _instance!;
  }

  double? get(int tmdbId) => _box.get(tmdbId.toString());

  bool has(int tmdbId) => _box.containsKey(tmdbId.toString());

  Future<void> put(int tmdbId, double rating) async {
    await _box.put(tmdbId.toString(), rating);
  }

  Set<int> filterMissing(Set<int> ids) =>
      ids.where((id) => !_box.containsKey(id.toString())).toSet();
}
