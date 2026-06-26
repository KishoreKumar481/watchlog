import 'package:hive_flutter/hive_flutter.dart';
import '../models/media_item.dart';
import 'omdb_service.dart';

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

  double? get(int tmdbId) {
    final val = _box.get(tmdbId.toString());
    return (val != null && val < 0) ? null : val;
  }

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

  Set<int> filterMissing(
    Set<int> ids,
  ) => // only returns IDs not in cache at all
  ids
      .where((id) => !_box.containsKey(id.toString()))
      .toSet(); // if _box contains id, it returns true but !_box makes it false and discards it.

  Set<int> filterStale(Set<int> ids) =>
      ids // returns IDs that are missing OR older than 7 days
          .where((id) => !_box.containsKey(id.toString()) || !isFresh(id))
          .toSet();

  static Future<void> batchFetchImdbRatings({
    required List<MediaItem> items,
    required OmdbService omdbService,
    required void Function(Map<int, double> ratings)
    onUpdate, // callback when ratings update
    Future<bool> Function()? isCancelled, // optional cancel check
  }) async {
    final ratings = <int, double>{};
    final instance = ImdbCacheService.instance;

    for (final item in items) {
      if (instance.isFresh(item.id)) {
        final cached = instance.get(item.id);
        if (cached != null) {
          ratings[item.id] = cached; // from hive cache no api calls
        }
      }
    }
    onUpdate(Map.unmodifiable(ratings));

    final staleIds = instance.filterStale(items.map((e) => e.id).toSet());
    if (staleIds.isEmpty) return;
    final staleItems = items.where((e) => staleIds.contains(e.id)).toList();

    for (var i = 0; i < staleItems.length; i += 5) {
      if (isCancelled != null && await isCancelled()) return;
      final batch = staleItems.skip(i).take(5).toList();
      await Future.wait(
        batch.map((item) async {
          final rating = await omdbService.searchByTitle(
            item.displayTitle,
            item.year,
          );
          if (rating != null) {
            await instance.put(item.id, rating);
            ratings[item.id] = rating;
          } else {
            await instance.put(item.id, -1);
          }
        }),
      );
      if (isCancelled != null && await isCancelled()) return;
      onUpdate(Map.unmodifiable(ratings));
    }
  }
}
