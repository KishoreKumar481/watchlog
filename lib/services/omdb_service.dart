import '../core/api_client.dart';

class OmdbService {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getRating(String imdbId) async {
    // returns everything IMDB rating, vote count, Rotten Tomatoes score all together.
    if (imdbId.isEmpty) return {'imdbRating': 'N/A', 'imdbVotes': 'N/A'};
    try {
      final data = await _client.omdbGet({'i': imdbId});
      return data;
    } catch (_) {
      return {'imdbRating': 'N/A', 'imdbVotes': 'N/A'};
    }
  }

  Future<double?> getImdbRating(String imdbId) async {
    // returns Just the Number
    if (imdbId.isEmpty) return null;
    try {
      final data = await getRating(imdbId);
      final rating = data['imdbRating']?.toString() ?? 'N/A';
      return rating != 'N/A' ? double.tryParse(rating) : null;
    } catch (_) {
      return null;
    }
  }

  Future<double?> searchByTitle(String title, String? year) async {
    if (title.isEmpty) return null;
    try {
      final params = <String, dynamic>{'t': title, 'plot': 'short'};
      if (year != null && year.length >= 4) {
        params['y'] = year.substring(0, 4);
      }
      final data = await _client.omdbGet(params);
      if (data['Response'] == 'False') return null;
      final rating = data['imdbRating']?.toString() ?? 'N/A';
      return rating != 'N/A' ? double.tryParse(rating) : null;
    } catch (_) {
      return null;
    }
  }
}
