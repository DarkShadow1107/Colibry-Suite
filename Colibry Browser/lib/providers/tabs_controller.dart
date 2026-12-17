import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../models/browser_tab.dart';
import '../services/storage_service.dart';
import '../ui/widgets/granite/granite_view.dart';

class TabsController extends ChangeNotifier with WidgetsBindingObserver {
  TabsController(this._storage) {
    WidgetsBinding.instance.addObserver(this);
  }

  final StorageService _storage;
  final _uuid = const Uuid();

  final List<BrowserTab> _tabs = [];
  String? _activeTabId;
  Timer? _saveTimer;
  Future<void> _writeQueue = Future<void>.value();

  List<BrowserTab> get tabs => List.unmodifiable(_tabs);
  String? get activeTabId => _activeTabId;
  BrowserTab? get activeTab =>
      _tabs.where((t) => t.id == _activeTabId).cast<BrowserTab?>().firstOrNull;

  List<BrowserTab> get regularTabs =>
      _tabs.where((t) => !t.isIncognito).toList(growable: false);
  List<BrowserTab> get incognitoTabs =>
      _tabs.where((t) => t.isIncognito).toList(growable: false);

  Future<void> load() async {
    _tabs
      ..clear()
      ..addAll(_storage.tabs.where((tab) => !tab.isIncognito));
    _activeTabId = _storage.activeTabId;
    if (_tabs.isNotEmpty &&
        (_activeTabId == null || !_tabs.any((t) => t.id == _activeTabId))) {
      _activeTabId = _tabs.first.id;
    }
    notifyListeners();
    await _persist(); // Remove private tabs written by earlier versions.
  }

  Future<BrowserTab> newTab({
    String? url,
    bool incognito = false,
    bool activate = true,
  }) async {
    final tab = BrowserTab(
      id: _uuid.v4(),
      title: incognito ? 'New incognito tab' : 'New tab',
      url: url ?? '',
      isIncognito: incognito,
      createdAt: DateTime.now(),
    );
    _tabs.add(tab);
    if (activate) _activeTabId = tab.id;
    await _persist();
    notifyListeners();
    return tab;
  }

  Future<void> closeTab(String id) async {
    final idx = _tabs.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final wasActive = _activeTabId == id;
    _tabs.removeAt(idx);
    if (wasActive) {
      if (_tabs.isEmpty) {
        _activeTabId = null;
      } else {
        final next = idx.clamp(0, _tabs.length - 1);
        _activeTabId = _tabs[next].id;
      }
    }
    if (_tabs.isEmpty) {
      await newTab();
      return;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> closeAll({bool incognitoOnly = false}) async {
    if (incognitoOnly) {
      _tabs.removeWhere((t) => t.isIncognito);
    } else {
      _tabs.clear();
    }
    _activeTabId = _tabs.isNotEmpty ? _tabs.first.id : null;
    if (_tabs.isEmpty) {
      await newTab();
      return;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> activate(String id) async {
    if (!_tabs.any((t) => t.id == id)) return;
    _activeTabId = id;
    await _persist();
    notifyListeners();
  }

  Future<void> update(String id, BrowserTab Function(BrowserTab) f) async {
    final idx = _tabs.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final previous = _tabs[idx];
    final updated = f(previous);
    _tabs[idx] = updated;
    if (!updated.isIncognito &&
        (previous.url != updated.url || previous.title != updated.title)) {
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 400), () {
        unawaited(_persist());
      });
    }
    notifyListeners();
  }

  Future<void> attachControllerGecko(
    String id,
    GraniteController controller,
  ) async {
    final idx = _tabs.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _tabs[idx] = _tabs[idx].copyWith(controller: controller);
    notifyListeners();
  }

  Future<void> _persist() async {
    _saveTimer?.cancel();
    final regular = regularTabs;
    final active = regular.any((tab) => tab.id == _activeTabId)
        ? _activeTabId
        : (regular.isEmpty ? null : regular.first.id);
    final operation = _writeQueue.catchError((_) {}).then((_) async {
      await _storage.setTabs(regular);
      await _storage.setActiveTabId(active);
    });
    _writeQueue = operation.catchError((_) {});
    return operation;
  }

  Future<void> flush() => _persist();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_persist());
  }

  @override
  void dispose() {
    unawaited(_persist());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
