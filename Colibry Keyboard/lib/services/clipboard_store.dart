import '../models/clipboard_item.dart';

/// Persistence boundary for clipboard history.
///
/// Keeping storage behind this interface makes the providers deterministic to
/// test and prevents UI code from depending on SQLite details.
abstract interface class ClipboardStore {
  Future<List<ClipboardItem>> getClipboardHistory({int limit = 100});

  Future<int> insertClipboardItem(ClipboardItem item);

  Future<void> togglePin(int id, bool pinned);

  Future<void> toggleFavorite(int id, bool favorite);

  Future<void> deleteItem(int id);

  Future<void> clearHistory();

  Future<bool> hasDuplicate(String text);

  Future<int> getItemCount();
}
