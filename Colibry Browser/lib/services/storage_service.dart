import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/bookmark.dart';
import '../models/browser_tab.dart';
import '../models/download.dart';
import '../models/history_entry.dart';
import '../models/restriction.dart';
import '../models/search_engine.dart';
import '../models/site_permission.dart';

class StorageService {
  StorageService._(this._prefs);

  static StorageService? _instance;
  final SharedPreferences _prefs;

  static Future<StorageService> instance() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = StorageService._(prefs);
    return _instance!;
  }

  // --- Theme ---
  String get theme => _prefs.getString(ZenithConstants.kTheme) ?? 'Midnight Aurora';
  Future<void> setTheme(String v) => _prefs.setString(ZenithConstants.kTheme, v);

  int? get customColor => _prefs.getInt(ZenithConstants.kCustomColor);
  Future<void> setCustomColor(int v) => _prefs.setInt(ZenithConstants.kCustomColor, v);

  bool get useCustomColor => _prefs.getBool(ZenithConstants.kUseCustomColor) ?? false;
  Future<void> setUseCustomColor(bool v) => _prefs.setBool(ZenithConstants.kUseCustomColor, v);

  // --- Search engine ---
  String get searchEngineName =>
      _prefs.getString(ZenithConstants.kSearchEngine) ??
      ZenithConstants.defaultSearchEngine;
  Future<void> setSearchEngineName(String v) =>
      _prefs.setString(ZenithConstants.kSearchEngine, v);

  SearchEngine? get customSearchEngine {
    final raw = _prefs.getString('${ZenithConstants.kSearchEngine}_custom');
    if (raw == null) return null;
    try {
      return SearchEngine.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> setCustomSearchEngine(SearchEngine? e) async {
    if (e == null) {
      await _prefs.remove('${ZenithConstants.kSearchEngine}_custom');
    } else {
      await _prefs.setString(
          '${ZenithConstants.kSearchEngine}_custom', jsonEncode(e.toJson()));
    }
  }

  // --- Homepage ---
  String get homepage =>
      _prefs.getString(ZenithConstants.kHomepage) ?? ZenithConstants.homepageDefault;
  Future<void> setHomepage(String v) => _prefs.setString(ZenithConstants.kHomepage, v);

  // --- Browser flags ---
  bool get desktopMode => _prefs.getBool(ZenithConstants.kDesktopMode) ?? false;
  Future<void> setDesktopMode(bool v) => _prefs.setBool(ZenithConstants.kDesktopMode, v);

  bool get forceDark => _prefs.getBool(ZenithConstants.kForceDark) ?? false;
  Future<void> setForceDark(bool v) => _prefs.setBool(ZenithConstants.kForceDark, v);

  double get fontScale => _prefs.getDouble(ZenithConstants.kFontScale) ?? 1.0;
  Future<void> setFontScale(double v) => _prefs.setDouble(ZenithConstants.kFontScale, v);

  bool get bottomToolbar => _prefs.getBool(ZenithConstants.kBottomToolbar) ?? true;
  Future<void> setBottomToolbar(bool v) =>
      _prefs.setBool(ZenithConstants.kBottomToolbar, v);

  bool get httpsOnly => _prefs.getBool(ZenithConstants.kHttpsOnly) ?? false;
  Future<void> setHttpsOnly(bool v) => _prefs.setBool(ZenithConstants.kHttpsOnly, v);

  bool get blockTrackers => _prefs.getBool(ZenithConstants.kBlockTrackers) ?? true;
  Future<void> setBlockTrackers(bool v) =>
      _prefs.setBool(ZenithConstants.kBlockTrackers, v);

  bool get blockCookies3p =>
      _prefs.getBool(ZenithConstants.kBlockCookies3p) ?? true;
  Future<void> setBlockCookies3p(bool v) =>
      _prefs.setBool(ZenithConstants.kBlockCookies3p, v);

  bool get blockPopups => _prefs.getBool(ZenithConstants.kBlockPopups) ?? true;
  Future<void> setBlockPopups(bool v) => _prefs.setBool(ZenithConstants.kBlockPopups, v);

  bool get blockImages => _prefs.getBool(ZenithConstants.kBlockImages) ?? false;
  Future<void> setBlockImages(bool v) =>
      _prefs.setBool(ZenithConstants.kBlockImages, v);

  bool get adBlock => _prefs.getBool(ZenithConstants.kAdBlock) ?? true;
  Future<void> setAdBlock(bool v) => _prefs.setBool(ZenithConstants.kAdBlock, v);

  bool get javaScript => _prefs.getBool(ZenithConstants.kJavaScript) ?? true;
  Future<void> setJavaScript(bool v) => _prefs.setBool(ZenithConstants.kJavaScript, v);

  bool get saveHistory => _prefs.getBool(ZenithConstants.kSaveHistory) ?? true;
  Future<void> setSaveHistory(bool v) =>
      _prefs.setBool(ZenithConstants.kSaveHistory, v);

  bool get saveCookies => _prefs.getBool(ZenithConstants.kSaveCookies) ?? true;
  Future<void> setSaveCookies(bool v) => _prefs.setBool(ZenithConstants.kSaveCookies, v);

  bool get saveCache => _prefs.getBool(ZenithConstants.kSaveCache) ?? true;
  Future<void> setSaveCache(bool v) => _prefs.setBool(ZenithConstants.kSaveCache, v);

  String get secureDns => _prefs.getString(ZenithConstants.kSecureDns) ?? 'Off';
  Future<void> setSecureDns(String v) =>
      _prefs.setString(ZenithConstants.kSecureDns, v);

  String get userAgent => _prefs.getString(ZenithConstants.kUserAgent) ?? '';
  Future<void> setUserAgent(String v) =>
      _prefs.setString(ZenithConstants.kUserAgent, v);

  bool get sendDoNotTrack => _prefs.getBool(ZenithConstants.kSendDoNotTrack) ?? true;
  Future<void> setSendDoNotTrack(bool v) =>
      _prefs.setBool(ZenithConstants.kSendDoNotTrack, v);

  bool get disablePullRefresh =>
      _prefs.getBool(ZenithConstants.kDisablePullRefresh) ?? false;
  Future<void> setDisablePullRefresh(bool v) =>
      _prefs.setBool(ZenithConstants.kDisablePullRefresh, v);

  // --- Engine mode (gecko | granite) ---
  // The system WebView was removed in this build. Any user who still has
  // 'system' persisted from a prior install is migrated to 'gecko' on
  // read so the UI label stays valid.
  String get engineMode {
    final raw =
        _prefs.getString(ZenithConstants.kEngineMode) ??
            ZenithConstants.engineModeDefault;
    if (raw == 'system') {
      // Async-persist the migration in the background. We do not await
      // here so the getter stays synchronous.
      _prefs.setString(ZenithConstants.kEngineMode,
          ZenithConstants.engineModeDefault);
      return ZenithConstants.engineModeDefault;
    }
    return raw;
  }

  Future<void> setEngineMode(String v) =>
      _prefs.setString(ZenithConstants.kEngineMode, v);

  bool get graniteBannerDismissed =>
      _prefs.getBool(ZenithConstants.kGraniteBannerDismissed) ?? false;
  Future<void> setGraniteBannerDismissed(bool v) =>
      _prefs.setBool(ZenithConstants.kGraniteBannerDismissed, v);

  bool get closeAllTabsOnExit =>
      _prefs.getBool(ZenithConstants.kCloseAllTabsOnExit) ?? false;
  Future<void> setCloseAllTabsOnExit(bool v) =>
      _prefs.setBool(ZenithConstants.kCloseAllTabsOnExit, v);

  bool get readerMode => _prefs.getBool(ZenithConstants.kReaderMode) ?? true;
  Future<void> setReaderMode(bool v) => _prefs.setBool(ZenithConstants.kReaderMode, v);

  // --- Bookmarks ---
  List<Bookmark> get bookmarks {
    final raw = _prefs.getString(ZenithConstants.kBookmarks);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => Bookmark.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setBookmarks(List<Bookmark> v) =>
      _prefs.setString(ZenithConstants.kBookmarks,
          jsonEncode(v.map((b) => b.toJson()).toList()));

  // --- History ---
  List<HistoryEntry> get history {
    final raw = _prefs.getString(ZenithConstants.kHistory);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => HistoryEntry.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setHistory(List<HistoryEntry> v) =>
      _prefs.setString(ZenithConstants.kHistory,
          jsonEncode(v.map((h) => h.toJson()).toList()));

  // --- Tabs ---
  List<BrowserTab> get tabs {
    final raw = _prefs.getString(ZenithConstants.kTabs);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => BrowserTab.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setTabs(List<BrowserTab> v) =>
      _prefs.setString(ZenithConstants.kTabs,
          jsonEncode(v.map((t) => t.toJson()).toList()));

  String? get activeTabId => _prefs.getString(ZenithConstants.kActiveTabId);
  Future<void> setActiveTabId(String? v) async {
    if (v == null) {
      await _prefs.remove(ZenithConstants.kActiveTabId);
    } else {
      await _prefs.setString(ZenithConstants.kActiveTabId, v);
    }
  }

  // --- Downloads ---
  List<DownloadItem> get downloads {
    final raw = _prefs.getString(ZenithConstants.kDownloads);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => DownloadItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setDownloads(List<DownloadItem> v) =>
      _prefs.setString(ZenithConstants.kDownloads,
          jsonEncode(v.map((d) => d.toJson()).toList()));

  // --- Restrictions ---
  RestrictionState get restrictions {
    final raw = _prefs.getString(ZenithConstants.kRestrictions);
    if (raw == null) return const RestrictionState();
    try {
      return RestrictionState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const RestrictionState();
    }
  }

  Future<void> setRestrictions(RestrictionState v) =>
      _prefs.setString(ZenithConstants.kRestrictions, jsonEncode(v.toJson()));

  // --- Site permissions ---
  List<SitePermissionRule> get sitePermissions {
    final raw = _prefs.getString(ZenithConstants.kSitePermissions);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => SitePermissionRule.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setSitePermissions(List<SitePermissionRule> v) =>
      _prefs.setString(ZenithConstants.kSitePermissions,
          jsonEncode(v.map((p) => p.toJson()).toList()));

  // --- Top sites ---
  List<String> get topSites {
    return _prefs.getStringList(ZenithConstants.kTopSites) ?? const [];
  }

  Future<void> setTopSites(List<String> v) =>
      _prefs.setStringList(ZenithConstants.kTopSites, v);

  // --- Onboarding ---
  bool get onboardingComplete =>
      _prefs.getBool(ZenithConstants.kOnboardingComplete) ?? false;
  Future<void> setOnboardingComplete(bool v) =>
      _prefs.setBool(ZenithConstants.kOnboardingComplete, v);

  // --- Reset ---
  Future<void> clearAll() async {
    final keep = <String>{
      ZenithConstants.kTheme,
      ZenithConstants.kCustomColor,
      ZenithConstants.kUseCustomColor,
      ZenithConstants.kOnboardingComplete,
    };
    for (final k in _prefs.getKeys()) {
      if (!keep.contains(k)) await _prefs.remove(k);
    }
  }
}
