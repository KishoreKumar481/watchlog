class CastMember {
  final int id;
  final String name;
  final String? character;
  final String? profilePath;
  final int order;

  CastMember({
    required this.id,
    required this.name,
    this.character,
    this.profilePath,
    this.order = 0,
  });

  factory CastMember.fromJson(Map<String, dynamic> json) {
    return CastMember(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      character: json['character'],
      profilePath: json['profile_path'],
      order: json['order'] ?? 0,
    );
  }
}

class CrewMember {
  final int id;
  final String name;
  final String? job;
  final String? department;
  final String? profilePath;

  CrewMember({
    required this.id,
    required this.name,
    this.job,
    this.department,
    this.profilePath,
  });

  factory CrewMember.fromJson(Map<String, dynamic> json) {
    return CrewMember(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      job: json['job'],
      department: json['department'],
      profilePath: json['profile_path'],
    );
  }
}

class Credits {
  final List<CastMember> cast;
  final List<CrewMember> crew;

  Credits({this.cast = const [], this.crew = const []});

  factory Credits.fromJson(Map<String, dynamic> json) {
    return Credits(
      cast: (json['cast'] as List?)?.map((e) => CastMember.fromJson(e)).toList() ?? [],
      crew: (json['crew'] as List?)?.map((e) => CrewMember.fromJson(e)).toList() ?? [],
    );
  }
}
