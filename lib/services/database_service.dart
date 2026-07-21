import 'package:hive_flutter/hive_flutter.dart';
import '../models/watch_entry.dart';
import 'imdb_cache_service.dart';

class DatabaseService {
  static const String _boxName = 'watchlist';
  static const String _settingsBoxName = 'settings';
  static DatabaseService? _instance;
  late Box<WatchEntry> _box;
  late Box _settingsBox;

  DatabaseService._(); // private constructor — nobody can call DatabaseService() directly

  static Future<DatabaseService> init() async {
    if (_instance != null) return _instance!; // already initialized → return it
    await Hive.initFlutter();
    Hive.registerAdapter(WatchEntryAdapter());
    _instance = DatabaseService._();
    _instance!._box = await Hive.openBox<WatchEntry>(_boxName);
    _instance!._settingsBox = await Hive.openBox(_settingsBoxName);
    await ImdbCacheService.init();
    return _instance!;
  }

  static DatabaseService get instance {
    if (_instance == null) {
      throw Exception(
        'DatabaseService not initialized. Call DatabaseService.init() first.',
      );
    }
    return _instance!;
  }

  Box<WatchEntry> get box => _box;

  bool get hasEntries => _box.isNotEmpty;
  int get entryCount => _box.length;

  // True until the auth screen has been shown/dismissed once (first install).
  bool get isFirstLaunch =>
      !_settingsBox.get('onboardingSeen', defaultValue: false);

  Future<void> markOnboardingSeen() =>
      _settingsBox.put('onboardingSeen', true);

  Future<void> clearAll() async {
    await _box.clear();
  }

  // Replace the entire local cache with the account's remote watchlist
  // (source of truth). Stamps each entry with the signed-in user's id.
  Future<void> replaceWith(List<WatchEntry> entries, String uid) async {
    await _box.clear();
    for (final entry in entries) {
      entry.userId = uid;
      await _box.add(entry);
    }
  }

  List<WatchEntry> getAll() => _box.values.toList();

  List<WatchEntry> getByStatus(String status) =>
      _box.values.where((e) => e.status == status).toList();

  WatchEntry? getByTmdbId(String tmdbId) {
    try {
      return _box.values.firstWhere((e) => e.tmdbId == tmdbId);
    } catch (_) {
      return null;
    }
  }

  Future<void> addOrUpdate(WatchEntry entry) async {
    entry.lastUpdated = DateTime.now();
    final existing = getByTmdbId(entry.tmdbId);
    if (existing != null) {
      await existing.delete();
    }
    await _box.add(entry);
  }

  Future<void> delete(WatchEntry entry) async {
    await entry.delete();
  }

  Future<void> deleteByTmdbId(String tmdbId) async {
    final entry = getByTmdbId(tmdbId);
    if (entry != null) {
      await entry.delete();
    }
  }

  Future<void> updateStatus(String tmdbId, String status) async {
    final entry = getByTmdbId(tmdbId);
    if (entry != null) {
      entry.status = status;
      entry.lastUpdated = DateTime.now();
      if (status == 'completed') entry.completedDate = DateTime.now();
      await entry.save();
    }
  }

  Future<void> markEpisodeWatched(
    String tmdbId,
    int season,
    int episode,
    bool watched,
  ) async {
    final entry = getByTmdbId(tmdbId);
    if (entry != null) {
      final key = 'S${season}E$episode';
      entry.episodeWatchedMap[key] = watched;
      entry.currentSeason = season;
      entry.currentEpisode = watched && episode > entry.currentEpisode
          ? episode
          : entry.currentEpisode;
      entry.lastUpdated = DateTime.now();
      await entry.save();
    }
  }

  List<WatchEntry> getRecentWatched({int limit = 10}) {
    final watched = _box.values
        .where((e) => e.status == 'completed' || e.watchedEpisodeCount > 0)
        .toList();
    watched.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    return watched.take(limit).toList();
  }

  int get totalMoviesWatched => _box.values
      .where((e) => e.type == 'movie' && e.status == 'completed')
      .length;

  int get totalEpisodesWatched {
    int count = 0;
    for (final entry in _box.values) {
      if (entry.type == 'movie') continue;
      count += entry.watchedEpisodeCount;
    }
    return count;
  }

  int get totalWatchTimeMinutes {
    int total = 0;
    for (final entry in _box.values) {
      if (entry.type == 'movie' && entry.status == 'completed') {
        total += 120;
      } else if (entry.type != 'movie') {
        total += entry.watchedEpisodeCount * 24;
      }
    }
    return total;
  }

  Map<String, int> getGenreCounts(List<WatchEntry> entries) {
    final counts = <String, int>{};
    for (final entry in entries) {
      if (entry.status != 'completed') continue;
      if (entry.type == 'movie') {
        counts['Movie'] = (counts['Movie'] ?? 0) + 1;
      } else if (entry.type == 'anime') {
        counts['Anime'] = (counts['Anime'] ?? 0) + 1;
      } else {
        counts['TV Series'] = (counts['TV Series'] ?? 0) + 1;
      }
    }
    return counts;
  }
}
