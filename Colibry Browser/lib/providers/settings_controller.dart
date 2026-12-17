import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../models/search_engine.dart';
import '../services/storage_service.dart';

class SettingsController extends ChangeNotifier {
  final StorageService _storage;
  SettingsController(this._storage);

  // Toggles
  bool get desktopMode => _storage.desktopMode;
  bool get forceDark => _storage.forceDark;
  bool get bottomToolbar => _storage.bottomToolbar;
  bool get httpsOnly => _storage.httpsOnly;
  bool get blockTrackers => _storage.blockTrackers;
  bool get blockCookies3p => _storage.blockCookies3p;
  bool get blockPopups => _storage.blockPopups;
  bool get blockImages => _storage.blockImages;
  bool get adBlock => _storage.adBlock;
  bool get javaScript => _storage.javaScript;
  bool get saveHistory => _storage.saveHistory;
  bool get saveCookies => _storage.saveCookies;
  bool get saveCache => _storage.saveCache;
  bool get sendDoNotTrack => _storage.sendDoNotTrack;
  bool get disablePullRefresh => _storage.disablePullRefresh;
  bool get closeAllTabsOnExit => _storage.closeAllTabsOnExit;
  bool get readerMode => _storage.readerMode;

  // Engine mode
  String get engineMode => _storage.engineMode;
  bool get graniteEnabled => engineMode == ZenithConstants.engineModeGranite;
  bool get geckoEnabled => engineMode == ZenithConstants.engineModeGecko;

  Future<void> setEngineMode(String v) async {
    await _storage.setEngineMode(v);
    // Reset the dismissed flag whenever the user changes engine mode, so
    // the banner reappears if they switch back to Granite later.
    await _storage.setGraniteBannerDismissed(false);
    notifyListeners();
  }

  bool get graniteBannerDismissed => _storage.graniteBannerDismissed;
  Future<void> setGraniteBannerDismissed(bool v) async {
    await _storage.setGraniteBannerDismissed(v);
    notifyListeners();
  }

  double get fontScale => _storage.fontScale;
  String get homepage => _storage.homepage;
  String get secureDns => _storage.secureDns;
  String get userAgent => _storage.userAgent;

  SearchEngine get searchEngine {
    final list = ZenithConstants.searchEngines;
    final name = _storage.searchEngineName;
    for (final e in list) {
      if (e.name == name) return e;
    }
    final custom = _storage.customSearchEngine;
    if (custom != null) return custom;
    return list.first;
  }

  Future<void> setSearchEngine(SearchEngine e) async {
    await _storage.setSearchEngineName(e.name);
    if (e.isCustom) {
      await _storage.setCustomSearchEngine(e);
    } else {
      await _storage.setCustomSearchEngine(null);
    }
    notifyListeners();
  }

  Future<void> setCustomSearchEngine(SearchEngine e) async {
    await _storage.setSearchEngineName(e.name);
    await _storage.setCustomSearchEngine(e);
    notifyListeners();
  }

  Future<void> setDesktopMode(bool v) async {
    await _storage.setDesktopMode(v);
    notifyListeners();
  }

  Future<void> setForceDark(bool v) async {
    await _storage.setForceDark(v);
    notifyListeners();
  }

  Future<void> setBottomToolbar(bool v) async {
    await _storage.setBottomToolbar(v);
    notifyListeners();
  }

  Future<void> setHttpsOnly(bool v) async {
    await _storage.setHttpsOnly(v);
    notifyListeners();
  }

  Future<void> setBlockTrackers(bool v) async {
    await _storage.setBlockTrackers(v);
    notifyListeners();
  }

  Future<void> setBlockCookies3p(bool v) async {
    await _storage.setBlockCookies3p(v);
    notifyListeners();
  }

  Future<void> setBlockPopups(bool v) async {
    await _storage.setBlockPopups(v);
    notifyListeners();
  }

  Future<void> setBlockImages(bool v) async {
    await _storage.setBlockImages(v);
    notifyListeners();
  }

  Future<void> setAdBlock(bool v) async {
    await _storage.setAdBlock(v);
    notifyListeners();
  }

  Future<void> setJavaScript(bool v) async {
    await _storage.setJavaScript(v);
    notifyListeners();
  }

  Future<void> setSaveHistory(bool v) async {
    await _storage.setSaveHistory(v);
    notifyListeners();
  }

  Future<void> setSaveCookies(bool v) async {
    await _storage.setSaveCookies(v);
    notifyListeners();
  }

  Future<void> setSaveCache(bool v) async {
    await _storage.setSaveCache(v);
    notifyListeners();
  }

  Future<void> setSendDoNotTrack(bool v) async {
    await _storage.setSendDoNotTrack(v);
    notifyListeners();
  }

  Future<void> setDisablePullRefresh(bool v) async {
    await _storage.setDisablePullRefresh(v);
    notifyListeners();
  }

  Future<void> setCloseAllTabsOnExit(bool v) async {
    await _storage.setCloseAllTabsOnExit(v);
    notifyListeners();
  }

  Future<void> setReaderMode(bool v) async {
    await _storage.setReaderMode(v);
    notifyListeners();
  }

  Future<void> setFontScale(double v) async {
    await _storage.setFontScale(v.clamp(0.5, 2.0));
    notifyListeners();
  }

  Future<void> setHomepage(String v) async {
    await _storage.setHomepage(v);
    notifyListeners();
  }

  Future<void> setSecureDns(String v) async {
    await _storage.setSecureDns(v);
    notifyListeners();
  }

  Future<void> setUserAgent(String v) async {
    await _storage.setUserAgent(v);
    notifyListeners();
  }

  String resolvedUserAgent() {
    final ua = _storage.userAgent;
    if (ua.isNotEmpty) return ua;
    return _storage.desktopMode
        ? ZenithConstants.desktopUserAgent
        : ZenithConstants.mobileUserAgent;
  }
}
