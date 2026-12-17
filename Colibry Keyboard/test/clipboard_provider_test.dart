import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_keyboard/models/clipboard_item.dart';
import 'package:zenith_keyboard/providers/clipboard_provider.dart';
import 'package:zenith_keyboard/services/clipboard_store.dart';

void main() {
  late MemoryClipboardStore store;
  late ClipboardProvider provider;

  setUp(() {
    store = MemoryClipboardStore();
    provider = ClipboardProvider(store: store);
  });

  tearDown(() => provider.dispose());

  test('loads history and exposes an immutable view', () async {
    await store.insertClipboardItem(ClipboardItem(text: 'hello'));

    await provider.loadHistory();

    expect(provider.items, hasLength(1));
    expect(provider.items.single.text, 'hello');
    expect(
      () => provider.items.add(ClipboardItem(text: 'nope')),
      throwsUnsupportedError,
    );
  });

  test('keeps pinned items first after a pin change', () async {
    await provider.addItem(
      ClipboardItem(text: 'older', createdAt: DateTime(2024)),
    );
    await provider.addItem(
      ClipboardItem(text: 'newer', createdAt: DateTime(2025)),
    );

    final older = provider.items.firstWhere((item) => item.text == 'older');
    await provider.togglePin(older);

    expect(provider.items.first.text, 'older');
    expect(provider.pinned.single.text, 'older');
  });

  test(
    'captures storage failures without leaving loading state active',
    () async {
      store.failure = StateError('storage unavailable');

      await provider.loadHistory();

      expect(provider.isLoading, isFalse);
      expect(provider.error, isA<StateError>());
    },
  );
}

class MemoryClipboardStore implements ClipboardStore {
  final List<ClipboardItem> _items = [];
  int _nextId = 1;
  Object? failure;

  void _failIfConfigured() {
    final configuredFailure = failure;
    if (configuredFailure != null) throw configuredFailure;
  }

  @override
  Future<List<ClipboardItem>> getClipboardHistory({int limit = 100}) async {
    _failIfConfigured();
    final copy = [..._items]
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.createdAt.compareTo(a.createdAt);
      });
    return copy.take(limit).toList(growable: false);
  }

  @override
  Future<int> insertClipboardItem(ClipboardItem item) async {
    _failIfConfigured();
    final id = _nextId++;
    _items.add(item.copyWith(id: id));
    return id;
  }

  @override
  Future<void> togglePin(int id, bool pinned) async {
    _failIfConfigured();
    _update(id, (item) => item.copyWith(isPinned: pinned));
  }

  @override
  Future<void> toggleFavorite(int id, bool favorite) async {
    _failIfConfigured();
    _update(id, (item) => item.copyWith(isFavorite: favorite));
  }

  @override
  Future<void> deleteItem(int id) async {
    _failIfConfigured();
    _items.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> clearHistory() async {
    _failIfConfigured();
    _items.removeWhere((item) => !item.isPinned);
  }

  @override
  Future<bool> hasDuplicate(String text) async {
    _failIfConfigured();
    return _items.any((item) => item.text == text);
  }

  @override
  Future<int> getItemCount() async {
    _failIfConfigured();
    return _items.length;
  }

  void _update(int id, ClipboardItem Function(ClipboardItem) update) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) _items[index] = update(_items[index]);
  }
}
