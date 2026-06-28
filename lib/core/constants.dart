class AppConstants {
  static const String appName = 'WatchLog';
  static const String tmdbImageBase = 'https://image.tmdb.org/t/p';
  static const String posterSizeW500 = '$tmdbImageBase/w500';
  static const String posterSizeW342 = '$tmdbImageBase/w342';
  static const String backdropSizeW1280 = '$tmdbImageBase/w1280';
  static const String backdropSizeW780 = '$tmdbImageBase/w780';
  static const String profileSizeW185 = '$tmdbImageBase/w185';

  static const Duration searchDebounce = Duration(
    milliseconds: 300,
  ); // Search waits 300ms after user stops typing before hitting the API. Prevents a request on every single keystroke.

  static const List<String> statusLabels = [
    // this is what user sees
    'Watchlist',
    'Watching',
    'Completed',
    'Dropped',
  ];
  static const List<String> statusValues = [
    // this is what gets saved to hive
    'watching',
    'completed',
    'plan_to_watch',
    'dropped',
  ];

  static const List<String> mediaTypes = [
    'all',
    'movie',
    'tv',
    'anime',
  ]; // TMDB's genre ID for Animation. Used to filter anime from regular TV shows since TMDB has no dedicated anime category.

  static const int animeGenreId = 16;

  static String statusLabel(String status) {
    switch (status) {
      case 'plan_to_watch':
        return 'Watchlist';
      case 'watching':
        return 'Watching';
      case 'completed':
        return 'Completed';
      case 'dropped':
        return 'Dropped';
      default:
        return status;
    }
  }
}
