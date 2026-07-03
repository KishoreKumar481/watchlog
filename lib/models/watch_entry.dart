import 'package:hive/hive.dart';

// Projects notes / 1. watchlog / 5. watch_entry
class WatchEntry extends HiveObject {
  String tmdbId;
  String type;
  String title;
  String? posterPath;
  String? imdbId;
  double imdbRating;
  String status;
  int currentSeason;
  int currentEpisode;
  Map<String, bool> episodeWatchedMap;
  DateTime dateAdded;
  DateTime lastUpdated;
  DateTime? completedDate;
  String? userId;

  WatchEntry({
    required this.tmdbId,
    required this.type,
    required this.title,
    this.posterPath,
    this.imdbId,
    this.imdbRating = 0,
    this.status = 'plan_to_watch',
    this.currentSeason = 1,
    this.currentEpisode = 0,
    Map<String, bool>? episodeWatchedMap,
    DateTime? dateAdded,
    DateTime? lastUpdated,
    this.completedDate,
    this.userId,
  }) : episodeWatchedMap = episodeWatchedMap ?? {},
       dateAdded = dateAdded ?? DateTime.now(),
       lastUpdated = lastUpdated ?? DateTime.now();

  int get watchedEpisodeCount =>
      episodeWatchedMap.values.where((v) => v).length;

  String get progressText {
    if (type == 'movie')
      return status == 'completed' ? 'Watched' : 'Not Watched';
    if (currentEpisode > 0) {
      return 'S${currentSeason}E${currentEpisode}';
    }
    return status; // for series only plan_to_watch is defined, dropped and watching is defined somewhere like tracke or detail screen
  }

  Map<String, dynamic> toJson() => {
    // Converts the object into a plain Map for **export** (e.g. CSV export, sharing).
    'tmdbId': tmdbId,
    'type': type,
    'title': title,
    'posterPath': posterPath,
    'imdbId': imdbId,
    'imdbRating': imdbRating,
    'status': status,
    'currentSeason': currentSeason,
    'currentEpisode': currentEpisode,
    'episodeWatchedMap': episodeWatchedMap,
    'dateAdded': dateAdded.toIso8601String(),
    'lastUpdated': lastUpdated.toIso8601String(),
    'completedDate': completedDate?.toIso8601String(),
    'userId': userId,
  };

  Map<String, dynamic> toSupabase(String uid) => {
    'user_id': uid,
    'tmdb_id': tmdbId,
    'type': type,
    'title': title,
    'poster_path': posterPath,
    'imdb_id': imdbId,
    'imdb_rating': imdbRating,
    'status': status,
    'current_season': currentSeason,
    'current_episode': currentEpisode,
    'episode_watched_map': episodeWatchedMap,
    'date_added': dateAdded.toIso8601String(),
    'last_updated': lastUpdated.toIso8601String(),
    'completed_date': completedDate?.toIso8601String(),
  };

  factory WatchEntry.fromSupabase(Map<String, dynamic> json) => WatchEntry(
    tmdbId: json['tmdb_id'].toString(),
    type: json['type'] ?? 'movie',
    title: json['title'] ?? '',
    posterPath: json['poster_path'],
    imdbId: json['imdb_id'],
    imdbRating: (json['imdb_rating'] ?? 0).toDouble(),
    status: json['status'] ?? 'plan_to_watch',
    currentSeason: json['current_season'] ?? 1,
    currentEpisode: json['current_episode'] ?? 0,
    episodeWatchedMap:
        (json['episode_watched_map'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v as bool),
        ) ?? {},
    dateAdded: DateTime.tryParse(json['date_added'] ?? '') ?? DateTime.now(),
    lastUpdated: DateTime.tryParse(json['last_updated'] ?? '') ?? DateTime.now(),
    completedDate: DateTime.tryParse(json['completed_date'] ?? ''),
    userId: json['user_id']?.toString(),
  );

  factory WatchEntry.fromJson(Map<String, dynamic> json) => WatchEntry(
    tmdbId: json['tmdbId'].toString(),
    type: json['type'] ?? 'movie',
    title: json['title'] ?? '',
    posterPath: json['posterPath'],
    imdbId: json['imdbId'],
    imdbRating: (json['imdbRating'] ?? 0).toDouble(),
    status: json['status'] ?? 'plan_to_watch',
    currentSeason: json['currentSeason'] ?? 1,
    currentEpisode: json['currentEpisode'] ?? 0,
    episodeWatchedMap:
        (json['episodeWatchedMap'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v as bool),
        ) ??
        {},
    dateAdded: DateTime.tryParse(json['dateAdded'] ?? '') ?? DateTime.now(),
    lastUpdated: DateTime.tryParse(json['lastUpdated'] ?? '') ?? DateTime.now(),
    completedDate: DateTime.tryParse(json['completedDate'] ?? ''),
    userId: json['userId']?.toString(),
  );
}

class WatchEntryAdapter extends TypeAdapter<WatchEntry> {
  @override
  final int typeId = 0;

  @override
  WatchEntry read(BinaryReader reader) {
    return WatchEntry(
      tmdbId: reader.readString(),
      type: reader.readString(),
      title: reader.readString(),
      posterPath: reader.readStringNullable(),
      imdbId: reader.readStringNullable(),
      imdbRating: reader.readDouble(),
      status: reader.readString(),
      currentSeason: reader.readInt(),
      currentEpisode: reader.readInt(),
      episodeWatchedMap: reader.readMap().map(
        (k, v) => MapEntry(k as String, v as bool),
      ),
      dateAdded: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      lastUpdated: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      completedDate: _readCompletedDate(reader),
      userId: _readUserId(reader),
    );
  }

  String? _readUserId(BinaryReader reader) {
    try {
      return reader.readStringNullable();
    } catch (_) {
      return null;
    }
  }

  DateTime? _readCompletedDate(BinaryReader reader) {
    try {
      final ts = reader.readInt();
      return ts >= 0 ? DateTime.fromMillisecondsSinceEpoch(ts) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  void write(BinaryWriter writer, WatchEntry obj) {
    writer.writeString(obj.tmdbId);
    writer.writeString(obj.type);
    writer.writeString(obj.title);
    writer.writeStringNullable(obj.posterPath);
    writer.writeStringNullable(obj.imdbId);
    writer.writeDouble(obj.imdbRating);
    writer.writeString(obj.status);
    writer.writeInt(obj.currentSeason);
    writer.writeInt(obj.currentEpisode);
    writer.writeMap(obj.episodeWatchedMap);
    writer.writeInt(obj.dateAdded.millisecondsSinceEpoch);
    writer.writeInt(obj.lastUpdated.millisecondsSinceEpoch);
    writer.writeInt(obj.completedDate?.millisecondsSinceEpoch ?? -1);
    writer.writeStringNullable(obj.userId);
  }
}

extension StringNullableAdapter on BinaryReader {
  String? readStringNullable() {
    final hasValue = readBool();
    return hasValue ? readString() : null;
  }
}

extension StringNullableWriter on BinaryWriter {
  void writeStringNullable(String? value) {
    writeBool(value != null);
    if (value != null) writeString(value);
  }
}
