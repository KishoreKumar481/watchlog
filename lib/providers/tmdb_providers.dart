import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/media_item.dart';
import '../models/season_detail.dart';
import '../models/cast_crew.dart';
import '../services/tmdb_service.dart';

final tmdbServiceProvider = Provider<TmdbService>((ref) => TmdbService());

final trendingProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.read(tmdbServiceProvider).getTrending();
});

final popularMoviesProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.read(tmdbServiceProvider).getPopular(type: 'movie');
});

final popularTvProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.read(tmdbServiceProvider).getPopular(type: 'tv');
});

class DetailParams {
  final int id;
  final String type;
  const DetailParams(this.id, this.type);

  @override
  bool operator ==(Object other) =>
      identical(
        this,
        other,
      ) || // using identical for optimization bc it is cheaper than field by field comparison
      other is DetailParams && id == other.id && type == other.type;

  @override
  int get hashCode => Object.hash(id, type);
}

final detailProvider = FutureProvider.family<MediaDetail, DetailParams>((
  ref,
  params,
) {
  return ref.read(tmdbServiceProvider).getDetail(params.id, type: params.type);
});

final creditsProvider = FutureProvider.family<Credits, DetailParams>((
  ref,
  params,
) {
  return ref.read(tmdbServiceProvider).getCredits(params.id, type: params.type);
});

class SeasonParams {
  final int tvId;
  final int season;
  const SeasonParams(this.tvId, this.season);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeasonParams && tvId == other.tvId && season == other.season;

  @override
  int get hashCode => Object.hash(tvId, season);
}

final seasonEpisodesProvider =
    FutureProvider.family<SeasonDetail, SeasonParams>((ref, params) {
      return ref
          .read(tmdbServiceProvider)
          .getSeasonDetail(params.tvId, params.season);
    });

class SearchParams {
  final String query;
  final String filter;
  const SearchParams(this.query, this.filter);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchParams && query == other.query && filter == other.filter;

  @override
  int get hashCode => Object.hash(query, filter);
}

final searchResultsProvider =
    FutureProvider.family<List<MediaItem>, SearchParams>((ref, params) {
      return ref
          .read(tmdbServiceProvider)
          .search(query: params.query, type: params.filter);
    });
