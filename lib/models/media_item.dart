class MediaItem {
  final int id;
  final String? title;
  final String? name;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final double voteAverage;
  final String? releaseDate;
  final String? firstAirDate;
  final List<int>? genreIds;
  final String? mediaType;

  MediaItem({
    required this.id,
    this.title,
    this.name,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.voteAverage = 0,
    this.releaseDate,
    this.firstAirDate,
    this.genreIds,
    this.mediaType,
  });

  factory MediaItem.fromJson(Map<String, dynamic> json) {
    return MediaItem(
      id: json['id'] ?? 0,
      title: json['title'],
      name: json['name'],
      posterPath: json['poster_path'],
      backdropPath: json['backdrop_path'],
      overview: json['overview'],
      voteAverage: (json['vote_average'] ?? 0).toDouble(),
      releaseDate: json['release_date'],
      firstAirDate: json['first_air_date'],
      genreIds: (json['genre_ids'] as List?)?.map((e) => e as int).toList(),
      mediaType: json['media_type'],
    );
  }

  String get displayTitle => title ?? name ?? 'Unknown';
  String get year {
    final date = releaseDate ?? firstAirDate ?? '';
    return date.length >= 4 ? date.substring(0, 4) : '';
  }

  String get type {
    if (mediaType != null) return mediaType!;
    if (releaseDate != null && releaseDate!.isNotEmpty) return 'movie';
    return 'tv';
  }
}

class SeasonInfo {
  final int seasonNumber;
  final int episodeCount;

  SeasonInfo({required this.seasonNumber, required this.episodeCount});

  factory SeasonInfo.fromJson(Map<String, dynamic> json) => SeasonInfo(
    seasonNumber: json['season_number'] ?? 0,
    episodeCount: json['episode_count'] ?? 0,
  );
}

class MediaDetail {
  final int id;
  final String? title;
  final String? name;
  final String? posterPath;
  final String? backdropPath;
  final String? overview;
  final double voteAverage;
  final String? releaseDate;
  final String? firstAirDate;
  final List<Genre> genres; 
  final int? runtime;
  final int? numberOfSeasons;
  final int? numberOfEpisodes;
  final String? imdbId;
  final String? status;
  final String? tagline;
  final List<SeasonInfo> seasons;

  MediaDetail({
    required this.id,
    this.title,
    this.name,
    this.posterPath,
    this.backdropPath,
    this.overview,
    this.voteAverage = 0,
    this.releaseDate,
    this.firstAirDate,
    this.genres = const [],
    this.runtime,
    this.numberOfSeasons,
    this.numberOfEpisodes,
    this.imdbId,
    this.status,
    this.tagline,
    this.seasons = const [],
  });

  factory MediaDetail.fromJson(Map<String, dynamic> json, {String? type}) {
    return MediaDetail(
      id: json['id'] ?? 0,
      title: json['title'],
      name: json['name'],
      posterPath: json['poster_path'],
      backdropPath: json['backdrop_path'],
      overview: json['overview'],
      voteAverage: (json['vote_average'] ?? 0).toDouble(),
      releaseDate: json['release_date'],
      firstAirDate: json['first_air_date'],
      genres:
          (json['genres'] as List?)?.map((e) => Genre.fromJson(e)).toList() ??
          [],
      runtime: json['runtime'],
      numberOfSeasons: json['number_of_seasons'],
      numberOfEpisodes: json['number_of_episodes'],
      imdbId: json['external_ids']?['imdb_id'] ?? json['imdb_id'], // covering two endpoints
      status: json['status'],
      tagline: json['tagline'],
      seasons: (json['seasons'] as List?)
              ?.map((e) => SeasonInfo.fromJson(e))
              .toList() ??
          [],
    );
  }

  String get displayTitle => title ?? name ?? 'Unknown';
  String get year {
    final date = releaseDate ?? firstAirDate ?? '';
    return date.length >= 4 ? date.substring(0, 4) : '';
  }

  bool get isSeries => numberOfSeasons != null && numberOfSeasons! > 0;
}

class Genre {
  final int id;
  final String name;

  Genre({required this.id, required this.name});

  factory Genre.fromJson(Map<String, dynamic> json) => // fromJson factory converts that raw map into a typed Dart object. Used inside MediaDetail.
      Genre(id: json['id'], name: json['name']);
}
