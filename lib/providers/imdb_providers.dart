import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/omdb_service.dart';
import '../services/imdb_cache_service.dart';

final omdbServiceProvider = Provider<OmdbService>((ref) => OmdbService());

final imdbCacheServiceProvider = Provider<ImdbCacheService>((ref) {
  return ImdbCacheService.instance;
});

final imdbRatingProvider =
    FutureProvider.family<double?, String>((ref, imdbId) {
  return ref.read(omdbServiceProvider).getImdbRating(imdbId);
});

double? getCachedImdbRating(int tmdbId) {
  final cache = ImdbCacheService.instance;
  return cache.isFresh(tmdbId) ? cache.get(tmdbId) : null;
}
