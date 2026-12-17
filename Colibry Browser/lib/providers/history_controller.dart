import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/history_entry.dart';
import '../services/storage_service.dart';

class HistoryController extends ChangeNotifier {
  HistoryController(this._storage);
  final StorageService _storage;
  final _uuid = const Uuid();

  List<HistoryEntry> get all => _storage.history;

  List<HistoryEntry> byDateGrouped() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final lastWeek = today.subtract(const Duration(days: 7));
    final groups = <String, List<HistoryEntry>>{
      'Today': [],
      'Yesterday': [],
      'This week': [],
      'Earlier': [],
    };
    for (final h in all) {
      final v = DateTime(h.visitedAt.year, h.visitedAt.month, h.visitedAt.day);
      if (v == today) {
        groups['Today']!.add(h);
      } else if (v == yesterday) {
        groups['Yesterday']!.add(h);
      } else if (v.isAfter(lastWeek)) {
        groups['This week']!.add(h);
      } else {
        groups['Earlier']!.add(h);
      }
    }
    final out = <HistoryEntry>[];
    for (final g in ['Today', 'Yesterday', 'This week', 'Earlier']) {
      out.addAll(groups[g]!);
    }
    return out;
  }

  Future<void> record({
    required String url,
    required String title,
  }) async {
    if (!_storage.saveHistory) return;
    if (url.isEmpty) return;
    final list = List<HistoryEntry>.from(all);
    final idx = list.indexWhere((h) => h.url == url);
    if (idx != -1) {
      list[idx] = list[idx].copyWith(
        title: title.isNotEmpty ? title : list[idx].title,
        visitedAt: DateTime.now(),
        visitCount: list[idx].visitCount + 1,
      );
    } else {
      list.insert(
          0,
          HistoryEntry(
            id: _uuid.v4(),
            url: url,
            title: title.isEmpty ? url : title,
            visitedAt: DateTime.now(),
          ));
    }
    if (list.length > ZenithConstants.historyLimit) {
      list.removeRange(ZenithConstants.historyLimit, list.length);
    }
    await _storage.setHistory(list);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    final list = all.where((h) => h.id != id).toList();
    await _storage.setHistory(list);
    notifyListeners();
  }

  Future<void> removeMany(Iterable<String> ids) async {
    final set = ids.toSet();
    final list = all.where((h) => !set.contains(h.id)).toList();
    await _storage.setHistory(list);
    notifyListeners();
  }

  Future<void> clear({DateTime? olderThan}) async {
    if (olderThan == null) {
      await _storage.setHistory(const []);
    } else {
      final list = all.where((h) => h.visitedAt.isAfter(olderThan)).toList();
      await _storage.setHistory(list);
    }
    notifyListeners();
  }

  List<HistoryEntry> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where((h) =>
            h.title.toLowerCase().contains(q) ||
            h.url.toLowerCase().contains(q))
        .toList(growable: false);
  }

  List<HistoryEntry> topByVisits({int limit = 8}) {
    final list = List<HistoryEntry>.from(all);
    list.sort((a, b) => b.visitCount.compareTo(a.visitCount));
    return list.take(limit).toList(growable: false);
  }
}
