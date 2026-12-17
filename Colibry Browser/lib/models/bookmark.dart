import 'package:flutter/foundation.dart';

@immutable
class Bookmark {
  final String id;
  final String title;
  final String url;
  final String folder;
  final DateTime createdAt;
  final String? favicon;

  const Bookmark({
    required this.id,
    required this.title,
    required this.url,
    this.folder = 'Bookmarks',
    required this.createdAt,
    this.favicon,
  });

  Bookmark copyWith({
    String? title,
    String? url,
    String? folder,
    String? favicon,
  }) =>
      Bookmark(
        id: id,
        title: title ?? this.title,
        url: url ?? this.url,
        folder: folder ?? this.folder,
        createdAt: createdAt,
        favicon: favicon ?? this.favicon,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'folder': folder,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'favicon': favicon,
      };

  factory Bookmark.fromJson(Map<String, dynamic> j) => Bookmark(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        url: (j['url'] ?? '') as String,
        folder: (j['folder'] ?? 'Bookmarks') as String,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(j['createdAt'] as int),
        favicon: j['favicon'] as String?,
      );
}

@immutable
class BookmarkFolder {
  final String name;
  final int count;
  const BookmarkFolder({required this.name, required this.count});
}
