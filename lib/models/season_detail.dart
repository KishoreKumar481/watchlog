class SeasonDetail {
  final int id;
  final int seasonNumber;
  final String? name;
  final String? overview;
  final String? posterPath;
  final String? airDate;
  final int episodeCount;
  final List<EpisodeDetail> episodes;

  SeasonDetail({
    required this.id,
    required this.seasonNumber,
    this.name,
    this.overview,
    this.posterPath,
    this.airDate,
    this.episodeCount = 0,
    this.episodes = const [],
  });

  factory SeasonDetail.fromJson(Map<String, dynamic> json) {
    return SeasonDetail(
      id: json['id'] ?? 0,
      seasonNumber: json['season_number'] ?? 0,
      name: json['name'],
      overview: json['overview'],
      posterPath: json['poster_path'],
      airDate: json['air_date'],
      episodeCount: json['episodes']?.length ?? json['episode_count'] ?? 0,
      episodes: (json['episodes'] as List?)
              ?.map((e) => EpisodeDetail.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class EpisodeDetail {
  final int id;
  final int episodeNumber;
  final int seasonNumber;
  final String? name;
  final String? overview;
  final String? stillPath;
  final String? airDate;
  final double voteAverage;
  final int voteCount;
  final int runtime;

  EpisodeDetail({
    required this.id,
    required this.episodeNumber,
    required this.seasonNumber,
    this.name,
    this.overview,
    this.stillPath,
    this.airDate,
    this.voteAverage = 0,
    this.voteCount = 0,
    this.runtime = 0,
  });

  factory EpisodeDetail.fromJson(Map<String, dynamic> json) {
    return EpisodeDetail(
      id: json['id'] ?? 0,
      episodeNumber: json['episode_number'] ?? 0,
      seasonNumber: json['season_number'] ?? 0,
      name: json['name'],
      overview: json['overview'],
      stillPath: json['still_path'],
      airDate: json['air_date'],
      voteAverage: (json['vote_average'] ?? 0).toDouble(),
      voteCount: json['vote_count'] ?? 0,
      runtime: json['runtime'] ?? 0,
    );
  }
}
