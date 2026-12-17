import 'package:uuid/uuid.dart';

class Folder {
  final String id;
  String name;
  String color;
  String icon;
  String parentId;
  int noteCount;
  DateTime createdAt;

  Folder({
    String? id,
    required this.name,
    this.color = 'purple',
    this.icon = 'folder',
    this.parentId = '',
    this.noteCount = 0,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  Folder copyWith({
    String? name,
    String? color,
    String? icon,
    String? parentId,
    int? noteCount,
  }) {
    return Folder(
      id: id,
      name: name ?? this.name,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      parentId: parentId ?? this.parentId,
      noteCount: noteCount ?? this.noteCount,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'color': color,
    'icon': icon,
    'parentId': parentId,
    'noteCount': noteCount,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Folder.fromMap(Map<String, dynamic> map) => Folder(
    id: map['id'] as String? ?? const Uuid().v4(),
    name: map['name'] as String? ?? '',
    color: map['color'] as String? ?? 'purple',
    icon: map['icon'] as String? ?? 'folder',
    parentId: map['parentId'] as String? ?? '',
    noteCount: map['noteCount'] as int? ?? 0,
    createdAt:
        DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}
