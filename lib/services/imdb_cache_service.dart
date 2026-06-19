import 'package:hive_flutter/hive_flutter.dart';

class ImdbCacheService {
  static const String _boxName = 'imdb_cache';
  static const String _tsBoxName = 'imdb_cache_ts';
  static const int ttlDays = 7;
  static const int ttlMs = ttlDays * 24 * 60 * 60 * 1000;
  static ImdbCacheService? _instance;
  late Box<double> _box;
  late Box<int> _tsBox;

  ImdbCacheService._();

  static Future<ImdbCacheService> init() async {
    if (_instance != null) return _instance!;
    _instance = ImdbCacheService._();
    _instance!._box = await Hive.openBox<double>(_boxName);
    _instance!._tsBox = await Hive.openBox<int>(_tsBoxName);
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

  bool isFresh(int tmdbId) {
    final ts = _tsBox.get(tmdbId.toString());
    if (ts == null) return false;
    return DateTime.now().millisecondsSinceEpoch - ts < ttlMs;
  }

  Future<void> put(int tmdbId, double rating) async {
    await _box.put(tmdbId.toString(), rating);
    await _tsBox.put(tmdbId.toString(), DateTime.now().millisecondsSinceEpoch);
  }

  Set<int> filterMissing(Set<int> ids) =>
      ids.where((id) => !_box.containsKey(id.toString())).toSet();

  Set<int> filterStale(Set<int> ids) =>
      ids.where((id) => !_box.containsKey(id.toString()) || !isFresh(id)).toSet();
}
