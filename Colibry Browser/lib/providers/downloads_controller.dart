import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/download.dart';
import '../services/storage_service.dart';

class DownloadsController extends ChangeNotifier {
  DownloadsController(this._storage) {
    _recovery = _recoverInterruptedDownloads();
  }

  final StorageService _storage;
  final _uuid = const Uuid();
  final List<DownloadItem> _privateDownloads = [];
  final Map<String, Future<void> Function()> _cancelHandlers = {};
  late final Future<void> _recovery;

  List<DownloadItem> get all => [
    ..._privateDownloads,
    ..._storage.downloads.where((download) => !download.isIncognito),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<DownloadItem> get active => all
      .where(
        (d) =>
            d.status == DownloadStatus.downloading ||
            d.status == DownloadStatus.queued,
      )
      .toList();

  List<DownloadItem> get completed =>
      all.where((d) => d.status == DownloadStatus.completed).toList();

  Future<DownloadItem> start({
    required String url,
    required String filename,
    String? mimeType,
    required String savedPath,
    bool isIncognito = false,
    String? id,
    int bytesTotal = 0,
  }) async {
    await _recovery;
    final item = DownloadItem(
      id: id ?? _uuid.v4(),
      url: url,
      filename: filename,
      mimeType: mimeType,
      savedPath: savedPath,
      bytesTotal: bytesTotal,
      createdAt: DateTime.now(),
      status: DownloadStatus.queued,
      isIncognito: isIncognito,
    );
    if (isIncognito) {
      _privateDownloads.insert(0, item);
      notifyListeners();
      return item;
    }
    final list = List<DownloadItem>.from(all)..insert(0, item);
    await _persist(list);
    notifyListeners();
    return item;
  }

  Future<void> update(String id, DownloadItem Function(DownloadItem) f) async {
    await _recovery;
    final privateIndex = _privateDownloads.indexWhere((d) => d.id == id);
    if (privateIndex >= 0) {
      _privateDownloads[privateIndex] = f(_privateDownloads[privateIndex]);
      notifyListeners();
      return;
    }
    final list = List<DownloadItem>.from(all);
    final idx = list.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    list[idx] = f(list[idx]);
    await _persist(list);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    await _recovery;
    DownloadItem? item;
    for (final download in all) {
      if (download.id == id) {
        item = download;
        break;
      }
    }
    if (item != null && _isActive(item)) {
      await _cancelHandlers.remove(id)?.call();
    } else {
      _cancelHandlers.remove(id);
    }
    _privateDownloads.removeWhere((d) => d.id == id);
    final list = all.where((d) => d.id != id).toList();
    await _persist(list);
    notifyListeners();
  }

  Future<void> clearCompleted() async {
    await _recovery;
    _privateDownloads.removeWhere((d) => !_isActive(d));
    _cancelHandlers.removeWhere((id, _) => !all.any((d) => d.id == id));
    final list = all
        .where(
          (d) =>
              d.status != DownloadStatus.completed &&
              d.status != DownloadStatus.failed &&
              d.status != DownloadStatus.cancelled,
        )
        .toList();
    await _persist(list);
    notifyListeners();
  }

  Future<void> clearAll() async {
    await _recovery;
    final activeIds = all.where(_isActive).map((d) => d.id).toList();
    for (final id in activeIds) {
      await _cancelHandlers.remove(id)?.call();
    }
    _privateDownloads.clear();
    _cancelHandlers.clear();
    await _persist(const []);
    notifyListeners();
  }

  void registerCancelHandler(String id, Future<void> Function() cancel) {
    _cancelHandlers[id] = cancel;
  }

  Future<void> _persist(List<DownloadItem> downloads) => _storage.setDownloads(
    downloads.where((download) => !download.isIncognito).toList(),
  );

  Future<void> _recoverInterruptedDownloads() async {
    try {
      final saved = _storage.downloads;
      var changed = false;
      final recovered = saved
          .map((download) {
            if (download.isIncognito) {
              changed = true;
              return null;
            }
            if (_isActive(download)) {
              changed = true;
              return download.copyWith(
                status: DownloadStatus.failed,
                error: 'Interrupted when Browser closed',
              );
            }
            return download;
          })
          .whereType<DownloadItem>()
          .toList();
      if (changed) await _storage.setDownloads(recovered);
    } catch (_) {
      // A corrupted downloads record should not block Browser startup.
    }
  }

  bool _isActive(DownloadItem item) =>
      item.status == DownloadStatus.queued ||
      item.status == DownloadStatus.downloading;
}
