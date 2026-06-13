import '../core/api_client.dart';

class OmdbService {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getRating(String imdbId) async {
    if (imdbId.isEmpty) return {'imdbRating': 'N/A', 'imdbVotes': 'N/A'};
    try {
      final data = await _client.omdbGet({'i': imdbId});
      return data;
    } catch (_) {
      return {'imdbRating': 'N/A', 'imdbVotes': 'N/A'};
    }
  }

  Future<double?> getImdbRating(String imdbId) async {
    if (imdbId.isEmpty) return null;
    try {
      final data = await getRating(imdbId);
      final rating = data['imdbRating']?.toString() ?? 'N/A';
      return rating != 'N/A' ? double.tryParse(rating) : null;
    } catch (_) {
      return null;
    }
  }
}
