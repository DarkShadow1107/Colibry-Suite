class ClipboardItem {
  final int? id;
  final String text;
  final DateTime createdAt;
  final bool isPinned;
  final String? sourceApp;
  final bool isFavorite;

  ClipboardItem({
    this.id,
    required this.text,
    DateTime? createdAt,
    this.isPinned = false,
    this.sourceApp,
    this.isFavorite = false,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'text': text,
    'created_at': createdAt.toIso8601String(),
    'is_pinned': isPinned ? 1 : 0,
    'source_app': sourceApp,
    'is_favorite': isFavorite ? 1 : 0,
  };

  factory ClipboardItem.fromMap(Map<String, dynamic> map) => ClipboardItem(
    id: map['id'] as int?,
    text: map['text'] as String,
    createdAt: DateTime.parse(map['created_at'] as String),
    isPinned: (map['is_pinned'] as int?) == 1,
    sourceApp: map['source_app'] as String?,
    isFavorite: (map['is_favorite'] as int?) == 1,
  );

  ClipboardItem copyWith({
    int? id,
    String? text,
    DateTime? createdAt,
    bool? isPinned,
    String? sourceApp,
    bool? isFavorite,
  }) => ClipboardItem(
    id: id ?? this.id,
    text: text ?? this.text,
    createdAt: createdAt ?? this.createdAt,
    isPinned: isPinned ?? this.isPinned,
    sourceApp: sourceApp ?? this.sourceApp,
    isFavorite: isFavorite ?? this.isFavorite,
  );
}

class ClipboardGroup {
  final String label;
  final List<ClipboardItem> items;

  const ClipboardGroup({required this.label, required this.items});
}
