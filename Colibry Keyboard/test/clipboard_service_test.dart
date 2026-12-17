import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_keyboard/models/clipboard_item.dart';
import 'package:zenith_keyboard/services/clipboard_service.dart';
import 'package:zenith_keyboard/services/clipboard_store.dart';

class _Store implements ClipboardStore {
  final items = <ClipboardItem>[];
  @override
  Future<List<ClipboardItem>> getClipboardHistory({int limit = 100}) async =>
      items.take(limit).toList();
  @override
  Future<int> getItemCount() async => items.length;
  @override
  Future<bool> hasDuplicate(String text) async =>
      items.any((item) => item.text == text);
  @override
  Future<int> insertClipboardItem(ClipboardItem item) async {
    items.add(item);
    return items.length;
  }

  @override
  Future<void> deleteItem(int id) async =>
      items.removeWhere((item) => item.id == id);
  @override
  Future<void> clearHistory() async => items.clear();
  @override
  Future<void> togglePin(int id, bool pinned) async {}
  @override
  Future<void> toggleFavorite(int id, bool favorite) async {}
}

void main() {
  testWidgets('all-pinned clipboard history cannot exceed its storage cap', (
    tester,
  ) async {
    final store = _Store()
      ..items.addAll(
        List.generate(
          500,
          (id) => ClipboardItem(id: id, text: '$id', isPinned: true),
        ),
      );
    final service = ClipboardService(
      store: store,
      reader: () async => const ClipboardData(text: 'new'),
    );
    service.startWatching();
    await tester.pump();
    expect(store.items, hasLength(500));
    expect(store.items.any((item) => item.text == 'new'), isFalse);
    service.dispose();
  });

  testWidgets('stopping capture invalidates a pending clipboard read', (
    tester,
  ) async {
    final store = _Store();
    final pending = Completer<ClipboardData?>();
    final service = ClipboardService(
      store: store,
      reader: () => pending.future,
    );
    service.startWatching();
    service.stopWatching();
    pending.complete(const ClipboardData(text: 'must not persist'));
    await tester.pump();
    expect(store.items, isEmpty);
    service.dispose();
  });
}
