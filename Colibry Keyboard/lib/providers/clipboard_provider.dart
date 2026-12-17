import 'package:flutter/foundation.dart';

import '../models/clipboard_item.dart';
import '../services/clipboard_store.dart';
import '../services/database_service.dart';

class ClipboardProvider extends ChangeNotifier {
  ClipboardProvider({ClipboardStore? store})
    : _store = store ?? DatabaseService();

  static const maxItems = 100;

  final ClipboardStore _store;
  List<ClipboardItem> _items = const [];
  bool _isLoading = false;
  String _searchQuery = '';
  Object? _error;
  bool _disposed = false;

  List<ClipboardItem> get items => _filteredItems;
  List<ClipboardItem> get pinned =>
      List.unmodifiable(_items.where((item) => item.isPinned));
  List<ClipboardItem> get recent =>
      List.unmodifiable(_items.where((item) => !item.isPinned));
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  Object? get error => _error;

  List<ClipboardItem> get _filteredItems {
    if (_searchQuery.isEmpty) return List.unmodifiable(_items);
    final query = _searchQuery.toLowerCase();
    return List.unmodifiable(
      _items.where((item) => item.text.toLowerCase().contains(query)),
    );
  }

  Future<void> loadHistory() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      _items = await _store.getClipboardHistory(limit: maxItems);
    } catch (error) {
      _error = error;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  void setSearch(String query) {
    final normalized = query.trim();
    if (normalized == _searchQuery) return;
    _searchQuery = normalized;
    _notify();
  }

  Future<bool> addItem(ClipboardItem item) async {
    try {
      final id = await _store.insertClipboardItem(item);
      final updated = [..._items, item.copyWith(id: id)];
      updated.sort(_sortItems);
      _items = updated.take(maxItems).toList(growable: false);
      _error = null;
      _notify();
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<bool> togglePin(ClipboardItem item) async {
    if (item.id == null) return false;
    final newPinned = !item.isPinned;
    try {
      await _store.togglePin(item.id!, newPinned);
      _replace(item.copyWith(isPinned: newPinned));
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<bool> toggleFavorite(ClipboardItem item) async {
    if (item.id == null) return false;
    final newFavorite = !item.isFavorite;
    try {
      await _store.toggleFavorite(item.id!, newFavorite);
      _replace(item.copyWith(isFavorite: newFavorite));
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<bool> deleteItem(ClipboardItem item) async {
    if (item.id == null) return false;
    try {
      await _store.deleteItem(item.id!);
      _items = _items
          .where((entry) => entry.id != item.id)
          .toList(growable: false);
      _notify();
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<bool> clearHistory() async {
    try {
      await _store.clearHistory();
      _items = _items.where((item) => item.isPinned).toList(growable: false);
      _notify();
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<bool> purgeExpired(int minutes) async {
    if (minutes <= 0) return true;
    final cutoff = DateTime.now().subtract(Duration(minutes: minutes));
    try {
      final expired = _items
          .where((item) {
            return !item.isPinned &&
                item.id != null &&
                item.createdAt.isBefore(cutoff);
          })
          .toList(growable: false);
      for (final item in expired) {
        await _store.deleteItem(item.id!);
      }
      if (expired.isNotEmpty) {
        final expiredIds = expired.map((item) => item.id).toSet();
        _items = _items
            .where((item) => !expiredIds.contains(item.id))
            .toList(growable: false);
        _notify();
      }
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  void _replace(ClipboardItem updated) {
    final index = _items.indexWhere((item) => item.id == updated.id);
    if (index == -1) return;
    final copy = [..._items]..[index] = updated;
    copy.sort(_sortItems);
    _items = List.unmodifiable(copy);
    _error = null;
    _notify();
  }

  static int _sortItems(ClipboardItem a, ClipboardItem b) {
    if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
    return b.createdAt.compareTo(a.createdAt);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
