import 'package:flutter/foundation.dart';

import '../services/storage_service.dart';

enum PdfPreviewLayout { hidden, row, column }

class SettingsController extends ChangeNotifier {
  SettingsController(this._storage);

  final StorageService _storage;

  double get zoomDefault => _storage.zoomDefault;
  int get dpiDefault => _storage.dpiDefault;
  PdfPreviewLayout get pdfPreviewLayout {
    return PdfPreviewLayout.values.firstWhere(
      (value) => value.name == _storage.pdfPreviewLayout,
      orElse: () => PdfPreviewLayout.column,
    );
  }

  List<String> get recent => _storage.recent;
  int readingPage(String source) => _storage.readingPage(source);
  Future<void> saveReadingPage(String source, int page) =>
      _storage.saveReadingPage(source, page);

  Future<void> setZoomDefault(double v) async {
    await _storage.setZoomDefault(v.clamp(0.5, 4.0).toDouble());
    notifyListeners();
  }

  Future<void> setDpiDefault(int v) async {
    await _storage.setDpiDefault(v.clamp(72, 600).toInt());
    notifyListeners();
  }

  Future<void> setPdfPreviewLayout(PdfPreviewLayout value) async {
    await _storage.setPdfPreviewLayout(value.name);
    notifyListeners();
  }

  Future<void> addRecent(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty || trimmed.length > 4096) return;
    final list = List<String>.from(_storage.recent);
    list.remove(trimmed);
    list.insert(0, trimmed);
    while (list.length > 50) {
      list.removeLast();
    }
    await _storage.setRecent(list);
    notifyListeners();
  }

  Set<int> bookmarksFor(String path) =>
      _storage.bookmarks[path]?.toSet() ?? <int>{};

  bool isBookmarked(String path, int page) => bookmarksFor(path).contains(page);

  Future<void> toggleBookmark(String path, int page) async {
    final all = _storage.bookmarks.map(
      (key, value) => MapEntry(key, List<int>.from(value)),
    );
    final pages = all.putIfAbsent(path, () => <int>[]);
    if (pages.contains(page)) {
      pages.remove(page);
    } else {
      pages.add(page);
      pages.sort();
    }
    if (pages.isEmpty) all.remove(path);
    await _storage.setBookmarks(all);
    notifyListeners();
  }

  Future<void> clearRecent() async {
    await _storage.setRecent(const []);
    await _storage.clearReadingPages();
    notifyListeners();
  }
}
