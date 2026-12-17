import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/bookmark.dart';
import '../services/storage_service.dart';

class BookmarksController extends ChangeNotifier {
  BookmarksController(this._storage);
  final StorageService _storage;
  final _uuid = const Uuid();

  List<Bookmark> get all => _storage.bookmarks;

  List<String> get folders {
    final set = <String>{'Bookmarks'};
    for (final b in all) {
      set.add(b.folder);
    }
    return set.toList()..sort();
  }

  List<Bookmark> byFolder(String folder) =>
      all.where((b) => b.folder == folder).toList(growable: false);

  bool isBookmarked(String url) =>
      all.any((b) => b.url.trim() == url.trim());

  Future<Bookmark> add({
    required String url,
    required String title,
    String folder = 'Bookmarks',
    String? favicon,
  }) async {
    final list = List<Bookmark>.from(all);
    final existingIdx = list.indexWhere((b) => b.url == url);
    if (existingIdx != -1) {
      list[existingIdx] = list[existingIdx].copyWith(
        title: title.isNotEmpty ? title : list[existingIdx].title,
        folder: folder,
        favicon: favicon ?? list[existingIdx].favicon,
      );
      await _storage.setBookmarks(list);
      notifyListeners();
      return list[existingIdx];
    }
    final b = Bookmark(
      id: _uuid.v4(),
      url: url,
      title: title.isEmpty ? url : title,
      folder: folder,
      createdAt: DateTime.now(),
      favicon: favicon,
    );
    list.add(b);
    await _storage.setBookmarks(list);
    notifyListeners();
    return b;
  }

  Future<void> remove(String id) async {
    final list = all.where((b) => b.id != id).toList();
    await _storage.setBookmarks(list);
    notifyListeners();
  }

  Future<void> update(Bookmark updated) async {
    final list = List<Bookmark>.from(all);
    final idx = list.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    list[idx] = updated;
    await _storage.setBookmarks(list);
    notifyListeners();
  }

  Future<void> moveToFolder(String id, String folder) async {
    final list = List<Bookmark>.from(all);
    final idx = list.indexWhere((b) => b.id == id);
    if (idx == -1) return;
    list[idx] = list[idx].copyWith(folder: folder);
    await _storage.setBookmarks(list);
    notifyListeners();
  }

  Future<void> reorderFolders(List<String> ordered) async {
    final allFolders = folders;
    final merged = [
      ...ordered.where((f) => allFolders.contains(f)),
      ...allFolders.where((f) => !ordered.contains(f)),
    ];
    final list = List<Bookmark>.from(all);
    for (var i = 0; i < list.length; i++) {
      final f = list[i].folder;
      final pos = merged.indexOf(f);
      if (pos != -1) {
        list[i] = list[i].copyWith(folder: merged[pos]);
      }
    }
    await _storage.setBookmarks(list);
    notifyListeners();
  }

  List<Bookmark> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where((b) =>
            b.title.toLowerCase().contains(q) ||
            b.url.toLowerCase().contains(q))
        .toList(growable: false);
  }

  Future<void> clear() async {
    await _storage.setBookmarks(const []);
    notifyListeners();
  }
}

class TopSitesController extends ChangeNotifier {
  TopSitesController(this._storage);
  final StorageService _storage;

  List<String> get sites => _storage.topSites;

  Future<void> add(String url) async {
    final list = List<String>.from(_storage.topSites);
    list.removeWhere((u) => u == url);
    list.insert(0, url);
    if (list.length > ZenithConstants.topSitesLimit) {
      list.removeRange(ZenithConstants.topSitesLimit, list.length);
    }
    await _storage.setTopSites(list);
    notifyListeners();
  }

  Future<void> remove(String url) async {
    final list = _storage.topSites.where((u) => u != url).toList();
    await _storage.setTopSites(list);
    notifyListeners();
  }

  Future<void> reset() async {
    await _storage.setTopSites(const []);
    notifyListeners();
  }
}
