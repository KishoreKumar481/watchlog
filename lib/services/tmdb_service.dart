import '../core/api_client.dart';
import '../models/media_item.dart';
import '../models/season_detail.dart';
import '../models/cast_crew.dart';
import '../core/constants.dart';

class TmdbService {
  final ApiClient _client = ApiClient();

  Future<List<MediaItem>> getTrending({
    String type = 'all',
    int page = 1,
  }) async {
    final mediaType = type == 'all' ? 'all' : type;
    final data = await _client.tmdbGet(
      '/trending/$mediaType/week',
      params: {'page': page},
    );
    final results = data['results'] as List? ?? [];
    return results.map((e) => MediaItem.fromJson(e)).toList();
  }

  Future<List<MediaItem>> getPopular({
    String type = 'movie',
    int page = 1,
  }) async {
    final endpoint = type == 'tv' ? '/tv/popular' : '/movie/popular';
    final data = await _client.tmdbGet(endpoint, params: {'page': page});
    final results = data['results'] as List? ?? [];
    return results.map((e) => MediaItem.fromJson(e)).toList();
  }

  Future<List<MediaItem>> getTopRated({
    String type = 'movie',
    int page = 1,
  }) async {
    final endpoint = type == 'tv' ? '/tv/top_rated' : '/movie/top_rated';
    final data = await _client.tmdbGet(endpoint, params: {'page': page});
    final results = data['results'] as List? ?? [];
    return results.map((e) => MediaItem.fromJson(e)).toList();
  }

  Future<List<MediaItem>> search({
    required String query,
    String type = 'all',
    int page = 1,
  }) async {
    if (query.isEmpty) return [];

    final params = <String, dynamic>{'query': query, 'page': page};
    if (type == 'anime') {
      final data = await _client.tmdbGet(
        '/search/tv',
        params: {'query': query, 'page': page},
      );
      final results = data['results'] as List? ?? [];
      return results
          .map((e) => MediaItem.fromJson(e))
          .where(
            (item) =>
                item.genreIds?.contains(AppConstants.animeGenreId) ?? false,
          )
          .toList();
    }

    final data = await _client.tmdbGet(
      '/search/${_searchEndpoint(type)}',
      params: params,
    );
    final results = data['results'] as List? ?? [];
    return results.map((e) => MediaItem.fromJson(e)).toList();
  }

  Future<MediaDetail> getDetail(int id, {String type = 'movie'}) async {
    final endpoint = type == 'tv' || type == 'anime' ? '/tv/$id' : '/movie/$id';
    final data = await _client.tmdbGet(
      endpoint,
      params: {'append_to_response': 'external_ids'},
    );
    return MediaDetail.fromJson(data, type: type);
  }

  Future<SeasonDetail> getSeasonDetail(int tvId, int seasonNumber) async {
    final data = await _client.tmdbGet('/tv/$tvId/season/$seasonNumber');
    return SeasonDetail.fromJson(data);
  }

  Future<Credits> getCredits(int id, {String type = 'movie'}) async {
    final endpoint = type == 'tv' ? '/tv/$id/credits' : '/movie/$id/credits';
    final data = await _client.tmdbGet(endpoint);
    return Credits.fromJson(data);
  }

  String _searchEndpoint(String type) {
    switch (type) {
      case 'movie':
        return 'movie';
      case 'tv':
        return 'tv';
      case 'anime':
        return 'tv';
      default:
        return 'multi';
    }
  }
}
