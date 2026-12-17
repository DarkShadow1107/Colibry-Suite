import 'package:flutter/foundation.dart';

@immutable
class SearchEngine {
  final String name;
  final String url; // {q} placeholder
  final String suggestionUrl; // {q} placeholder
  final String favicon;

  const SearchEngine({
    required this.name,
    required this.url,
    required this.suggestionUrl,
    required this.favicon,
  });

  String urlFor(String query) => url.replaceAll('{q}', Uri.encodeComponent(query));
  String suggestionUrlFor(String query) =>
      suggestionUrl.replaceAll('{q}', Uri.encodeComponent(query));

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'suggestionUrl': suggestionUrl,
        'favicon': favicon,
      };

  factory SearchEngine.fromJson(Map<String, dynamic> j) => SearchEngine(
        name: (j['name'] ?? '') as String,
        url: (j['url'] ?? 'https://www.google.com/search?q={q}') as String,
        suggestionUrl: (j['suggestionUrl'] ?? '') as String,
        favicon: (j['favicon'] ?? '') as String,
      );

  bool get isCustom => name.toLowerCase() == 'custom';
}
