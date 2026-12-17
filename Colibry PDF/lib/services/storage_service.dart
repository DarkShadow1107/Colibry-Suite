import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

class StorageService {
  StorageService._(this._prefs);

  static const int _maxRecent = 50;
  static const int _maxBookmarkDocuments = 100;
  static const int _maxBookmarksPerDocument = 10000;

  static StorageService? _instance;
  final SharedPreferences _prefs;

  static Future<StorageService> instance() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = StorageService._(prefs);
    return _instance!;
  }

  // --- Theme ---
  String get theme =>
      _prefs.getString(ZenithPdfConstants.kTheme) ?? 'Midnight Aurora';
  Future<void> setTheme(String v) =>
      _prefs.setString(ZenithPdfConstants.kTheme, v);

  int? get customColor => _prefs.getInt(ZenithPdfConstants.kCustomColor);
  Future<void> setCustomColor(int v) =>
      _prefs.setInt(ZenithPdfConstants.kCustomColor, v);

  bool get useCustomColor =>
      _prefs.getBool(ZenithPdfConstants.kUseCustomColor) ?? false;
  Future<void> setUseCustomColor(bool v) =>
      _prefs.setBool(ZenithPdfConstants.kUseCustomColor, v);

  // --- Reader settings ---
  double get zoomDefault =>
      _prefs.getDouble(ZenithPdfConstants.kZoomDefault) ?? 1.0;
  Future<void> setZoomDefault(double v) =>
      _prefs.setDouble(ZenithPdfConstants.kZoomDefault, v);

  int get dpiDefault => _prefs.getInt(ZenithPdfConstants.kDpiDefault) ?? 150;
  Future<void> setDpiDefault(int v) =>
      _prefs.setInt(ZenithPdfConstants.kDpiDefault, v);

  String get pdfPreviewLayout =>
      _prefs.getString(ZenithPdfConstants.kPdfPreviewLayout) ?? 'column';
  Future<void> setPdfPreviewLayout(String v) =>
      _prefs.setString(ZenithPdfConstants.kPdfPreviewLayout, v);

  // --- Recent files ---
  List<String> get recent =>
      (_prefs.getStringList(ZenithPdfConstants.kRecent) ?? const <String>[])
          .where((path) => path.isNotEmpty && path.length <= 4096)
          .take(_maxRecent)
          .toList(growable: false);
  Future<void> setRecent(List<String> v) => _prefs.setStringList(
    ZenithPdfConstants.kRecent,
    v
        .where((path) => path.isNotEmpty && path.length <= 4096)
        .take(_maxRecent)
        .toList(),
  );

  static const _readingPositionsKey = 'zp_reading_positions';

  Map<String, int> _readingPositions() {
    try {
      final decoded = jsonDecode(
        _prefs.getString(_readingPositionsKey) ?? '{}',
      );
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final entry in decoded.entries.take(_maxRecent))
          if (entry.value is int && (entry.value as int) >= 0)
            entry.key: entry.value as int,
      };
    } on FormatException {
      return {};
    }
  }

  int readingPage(String source) => _readingPositions()[source] ?? 0;

  Future<void> saveReadingPage(String source, int page) async {
    if (source.isEmpty || source.length > 4096 || page < 0) return;
    final existing = _readingPositions();
    if (existing.remove(source) == page) return;
    await _prefs.setString(
      _readingPositionsKey,
      jsonEncode({
        source: page,
        ...Map.fromEntries(existing.entries.take(_maxRecent - 1)),
      }),
    );
  }

  Future<void> clearReadingPages() => _prefs.remove(_readingPositionsKey);

  // --- Page bookmarks, keyed by the document path/URI ---
  Map<String, List<int>> get bookmarks {
    final raw = _prefs.getString(ZenithPdfConstants.kBookmarks);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.entries
          .take(_maxBookmarkDocuments)
          .fold<Map<String, List<int>>>(<String, List<int>>{}, (result, entry) {
            final key = entry.key.toString();
            final value = entry.value;
            final pages = value is List
                ? value
                      .whereType<num>()
                      .map((page) => page.toInt())
                      .where((page) => page >= 0 && page < 1000000)
                      .toSet()
                      .take(_maxBookmarksPerDocument)
                      .toList()
                : <int>[];
            if (key.isNotEmpty && key.length <= 4096 && pages.isNotEmpty) {
              result[key] = pages;
            }
            return result;
          });
    } catch (_) {
      return {};
    }
  }

  Future<void> setBookmarks(Map<String, List<int>> value) => _prefs.setString(
    ZenithPdfConstants.kBookmarks,
    jsonEncode(
      value.entries.take(_maxBookmarkDocuments).fold<Map<String, List<int>>>(
        <String, List<int>>{},
        (result, entry) {
          if (entry.key.isEmpty || entry.key.length > 4096) return result;
          result[entry.key] = entry.value
              .where((page) => page >= 0 && page < 1000000)
              .toSet()
              .take(_maxBookmarksPerDocument)
              .toList();
          return result;
        },
      ),
    ),
  );

  // --- Onboarding ---
  bool get onboardingComplete =>
      _prefs.getBool(ZenithPdfConstants.kOnboardingComplete) ?? false;
  Future<void> setOnboardingComplete(bool v) =>
      _prefs.setBool(ZenithPdfConstants.kOnboardingComplete, v);
}
