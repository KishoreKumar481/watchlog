class AppConstants {
  static const String appName = 'WatchLog';
  static const String tmdbImageBase = 'https://image.tmdb.org/t/p';
  static const String posterSizeW500 = '$tmdbImageBase/w500';
  static const String posterSizeW342 = '$tmdbImageBase/w342';
  static const String backdropSizeW1280 = '$tmdbImageBase/w1280';
  static const String backdropSizeW780 = '$tmdbImageBase/w780';
  static const String profileSizeW185 = '$tmdbImageBase/w185';

  static const Duration searchDebounce = Duration(milliseconds: 300);

  static const List<String> statusLabels = [
    'Watching',
    'Completed',
    'Plan to Watch',
    'Dropped',
  ];
  static const List<String> statusValues = [
    'watching',
    'completed',
    'plan_to_watch',
    'dropped',
  ];

  static const List<String> mediaTypes = ['all', 'movie', 'tv', 'anime'];

  static const int animeGenreId = 16;
}
