import 'package:flutter/foundation.dart';

import '../ui/widgets/granite/granite_view.dart';

@immutable
class BrowserTab {
  final String id;
  final String title;
  final String url;
  final String? favicon;
  final bool isIncognito;
  final bool isLoading;
  final int progress;
  final bool canGoBack;
  final bool canGoForward;
  final DateTime createdAt;
  final GraniteController? controller;

  const BrowserTab({
    required this.id,
    required this.title,
    required this.url,
    this.favicon,
    this.isIncognito = false,
    this.isLoading = false,
    this.progress = 0,
    this.canGoBack = false,
    this.canGoForward = false,
    required this.createdAt,
    this.controller,
  });

  BrowserTab copyWith({
    String? title,
    String? url,
    String? favicon,
    bool? isLoading,
    int? progress,
    bool? canGoBack,
    bool? canGoForward,
    GraniteController? controller,
  }) {
    return BrowserTab(
      id: id,
      title: title ?? this.title,
      url: url ?? this.url,
      favicon: favicon ?? this.favicon,
      isIncognito: isIncognito,
      isLoading: isLoading ?? this.isLoading,
      progress: progress ?? this.progress,
      canGoBack: canGoBack ?? this.canGoBack,
      canGoForward: canGoForward ?? this.canGoForward,
      createdAt: createdAt,
      controller: controller ?? this.controller,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'favicon': favicon,
        'isIncognito': isIncognito,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  factory BrowserTab.fromJson(Map<String, dynamic> j) => BrowserTab(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        url: (j['url'] ?? '') as String,
        favicon: j['favicon'] as String?,
        isIncognito: (j['isIncognito'] ?? false) as bool,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(j['createdAt'] as int),
      );
}
