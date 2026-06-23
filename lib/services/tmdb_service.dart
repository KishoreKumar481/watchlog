import '../core/api_client.dart';
import '../models/media_item.dart';
import '../models/season_detail.dart';
import '../models/cast_crew.dart';
import '../core/constants.dart';

class TmdbService {
  static final _detailCache = <String, MediaDetail>{};
  static final _creditsCache = <String, Credits>{};
  static final _seasonCache = <String, SeasonDetail>{};

  static String _detailKey(int id, String type) => '${type}_$id';
  static String _seasonKey(int tvId, int season) => '${tvId}_$season';

  static MediaDetail? getCachedDetail(int id, String type) {
    final key = _detailKey(id, type);
    return _detailCache[key];
  }

  static Credits? getCachedCredits(int id, String type) {
    final key = _detailKey(id, type);
    return _creditsCache[key];
  }

  static bool hasCachedSeason(int tvId, int season) =>
      _seasonCache.containsKey(_seasonKey(tvId, season));

  static SeasonDetail? getCachedSeason(int tvId, int season) =>
      _seasonCache[_seasonKey(tvId, season)];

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
    final key = _detailKey(id, type);
    if (_detailCache.containsKey(key)) return _detailCache[key]!;
    final endpoint = type == 'tv' || type == 'anime' ? '/tv/$id' : '/movie/$id';
    final data = await _client.tmdbGet(
      endpoint,
      params: {'append_to_response': 'external_ids'},
    );
    final detail = MediaDetail.fromJson(data, type: type);
    _detailCache[key] = detail;
    return detail;
  }

  Future<SeasonDetail> getSeasonDetail(int tvId, int seasonNumber) async {
    final key = _seasonKey(tvId, seasonNumber);
    if (_seasonCache.containsKey(key)) return _seasonCache[key]!;
    final data = await _client.tmdbGet('/tv/$tvId/season/$seasonNumber');
    final detail = SeasonDetail.fromJson(data);
    _seasonCache[key] = detail;
    return detail;
  }

  Future<Credits> getCredits(int id, {String type = 'movie'}) async {
    final key = _detailKey(id, type);
    if (_creditsCache.containsKey(key)) return _creditsCache[key]!;
    final endpoint = type == 'tv' ? '/tv/$id/credits' : '/movie/$id/credits';
    final data = await _client.tmdbGet(endpoint);
    final credits = Credits.fromJson(data);
    _creditsCache[key] = credits;
    return credits;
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
