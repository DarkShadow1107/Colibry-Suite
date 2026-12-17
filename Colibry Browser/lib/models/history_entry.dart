import 'package:flutter/foundation.dart';

@immutable
class HistoryEntry {
  final String id;
  final String title;
  final String url;
  final DateTime visitedAt;
  final int visitCount;

  const HistoryEntry({
    required this.id,
    required this.title,
    required this.url,
    required this.visitedAt,
    this.visitCount = 1,
  });

  HistoryEntry copyWith({String? title, DateTime? visitedAt, int? visitCount}) {
    return HistoryEntry(
      id: id,
      title: title ?? this.title,
      url: url,
      visitedAt: visitedAt ?? this.visitedAt,
      visitCount: visitCount ?? this.visitCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'visitedAt': visitedAt.millisecondsSinceEpoch,
        'visitCount': visitCount,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        url: (j['url'] ?? '') as String,
        visitedAt: DateTime.fromMillisecondsSinceEpoch(j['visitedAt'] as int),
        visitCount: (j['visitCount'] ?? 1) as int,
      );
}
