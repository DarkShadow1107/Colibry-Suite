class Album {
  final String id;
  final String name;
  final String coverPath;
  final int mediaCount;
  final DateTime createdAt;
  final bool isAuto;

  Album({
    required this.id,
    required this.name,
    this.coverPath = '',
    this.mediaCount = 0,
    required this.createdAt,
    this.isAuto = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'coverPath': coverPath,
      'mediaCount': mediaCount,
      'createdAt': createdAt.toIso8601String(),
      'isAuto': isAuto,
    };
  }

  factory Album.fromMap(Map<String, dynamic> map) {
    return Album(
      id: map['id'] as String,
      name: map['name'] as String,
      coverPath: map['coverPath'] as String? ?? '',
      mediaCount: map['mediaCount'] as int? ?? 0,
      createdAt: DateTime.parse(map['createdAt'] as String),
      isAuto: map['isAuto'] as bool? ?? false,
    );
  }

  Album copyWith({
    String? id,
    String? name,
    String? coverPath,
    int? mediaCount,
    DateTime? createdAt,
    bool? isAuto,
  }) {
    return Album(
      id: id ?? this.id,
      name: name ?? this.name,
      coverPath: coverPath ?? this.coverPath,
      mediaCount: mediaCount ?? this.mediaCount,
      createdAt: createdAt ?? this.createdAt,
      isAuto: isAuto ?? this.isAuto,
    );
  }
}
