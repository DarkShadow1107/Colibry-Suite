import '../models/search_engine.dart';

class ZenithConstants {
  static const String appName = 'Browser';
  static const String appPackage = 'com.colibry.browser';
  static const String version = '0.98.0';

  // SharedPreferences keys
  static const String kTheme = 'zb_theme';
  static const String kCustomColor = 'zb_custom_color';
  static const String kUseCustomColor = 'zb_use_custom_color';
  static const String kSearchEngine = 'zb_search_engine';
  static const String kHomepage = 'zb_homepage';
  static const String kDesktopMode = 'zb_desktop_mode';
  static const String kForceDark = 'zb_force_dark';
  static const String kFontScale = 'zb_font_scale';
  static const String kBottomToolbar = 'zb_bottom_toolbar';
  static const String kHttpsOnly = 'zb_https_only';
  static const String kBlockTrackers = 'zb_block_trackers';
  static const String kBlockCookies3p = 'zb_block_cookies_3p';
  static const String kBlockPopups = 'zb_block_popups';
  static const String kBlockImages = 'zb_block_images';
  static const String kAdBlock = 'zb_adblock';
  static const String kJavaScript = 'zb_js';
  static const String kSaveHistory = 'zb_save_history';
  static const String kSaveCookies = 'zb_save_cookies';
  static const String kSaveCache = 'zb_save_cache';
  static const String kSecureDns = 'zb_secure_dns';
  static const String kUserAgent = 'zb_user_agent';
  static const String kDownloadDir = 'zb_download_dir';
  static const String kReadReceipts = 'zb_read_receipts';
  static const String kReaderMode = 'zb_reader_mode';
  static const String kBookmarks = 'zb_bookmarks';
  static const String kHistory = 'zb_history';
  static const String kTabs = 'zb_tabs';
  static const String kActiveTabId = 'zb_active_tab';
  static const String kDownloads = 'zb_downloads';
  static const String kRestrictions = 'zb_restrictions';
  static const String kRestrictionsEnabled = 'zb_restrictions_enabled';
  static const String kRestrictionPin = 'zb_restriction_pin';
  static const String kSitePermissions = 'zb_site_permissions';
  static const String kTopSites = 'zb_top_sites';
  static const String kOnboardingComplete = 'zb_onboarding';
  static const String kCloseAllTabsOnExit = 'zb_close_tabs_exit';
  static const String kSendDoNotTrack = 'zb_dnt';
  static const String kDisablePullRefresh = 'zb_pull_refresh';
  static const String kEngineMode = 'zb_engine_mode';
  static const String kGraniteBannerDismissed = 'zb_granite_banner_dismissed';

  // Engine modes
  // - gecko:   Mozilla GeckoView — the **default** in this build.
  //            Bundled as `libgeckoview.so` via the official
  //            org.mozilla.geckoview:geckoview AAR. We do not ship a
  //            fork of Gecko. Mozilla updates the AAR; we bump the
  //            version pin to pick up their fixes.
  // - granite: in-development Granite engine (stage 0 only — falls back
  //            to Gecko, with a banner explaining the stage).
  //
  // The system WebView is **not** an option. Gecko is the floor.
  static const String engineModeGecko = 'gecko';
  static const String engineModeGranite = 'granite';
  static const String engineModeDefault = engineModeGecko;

  static const String homepageDefault = 'zenith://start';

  // Search engines (3 options: Google default, Bing, DuckDuckGo)
  static const List<SearchEngine> searchEngines = [
    SearchEngine(
      name: 'Google',
      url: 'https://www.google.com/search?q={q}',
      suggestionUrl:
          'https://suggestqueries.google.com/complete/search?client=firefox&q={q}',
      favicon: 'https://www.google.com/favicon.ico',
    ),
    SearchEngine(
      name: 'Bing',
      url: 'https://www.bing.com/search?q={q}',
      suggestionUrl:
          'https://www.bing.com/AS/Suggestions?pt=page.serp&mkt=en-us&q={q}',
      favicon: 'https://www.bing.com/favicon.ico',
    ),
    SearchEngine(
      name: 'DuckDuckGo',
      url: 'https://duckduckgo.com/?q={q}',
      suggestionUrl: 'https://duckduckgo.com/ac/?q={q}&type=list',
      favicon: 'https://duckduckgo.com/favicon.ico',
    ),
  ];

  /// Default search engine name (Google).
  static const String defaultSearchEngine = 'Google';

  // Secure DNS providers
  static const Map<String, String> secureDnsProviders = {
    'Off': '',
    'Cloudflare (1.1.1.1)': 'https://cloudflare-dns.com/dns-query',
    'Google (8.8.8.8)': 'https://dns.google/dns-query',
    'Quad9 (9.9.9.9)': 'https://dns.quad9.net/dns-query',
    'AdGuard': 'https://dns.adguard.com/dns-query',
    'Mullvad': 'https://adblock.dns.mullvad.net/dns-query',
  };

  // Desktop UA
  static const String desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  // Mobile UA (default)
  static const String mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  static const int historyLimit = 5000;
  static const int topSitesLimit = 8;

  // Ad/tracker block list (small starter set; users can extend)
  static const List<String> defaultBlockHosts = [
    'doubleclick.net',
    'googleadservices.com',
    'googlesyndication.com',
    'google-analytics.com',
    'googletagmanager.com',
    'googletagservices.com',
    'adservice.google.com',
    'amazon-adsystem.com',
    'adsystem.amazon.com',
    'adnxs.com',
    'rubiconproject.com',
    'pubmatic.com',
    'criteo.com',
    'criteo.net',
    'outbrain.com',
    'taboola.com',
    'scorecardresearch.com',
    'quantserve.com',
    'adsrvr.org',
    'mathtag.com',
    'moatads.com',
    'serving-sys.com',
    'atdmt.com',
    'yieldmo.com',
    'bidswitch.net',
    'casalemedia.com',
    'indexww.com',
    'openx.net',
    'sharethrough.com',
    'smartadserver.com',
    'spotxchange.com',
    'tribalfusion.com',
    'media.net',
    'adform.net',
    'adroll.com',
    'demdex.net',
    'everesttech.net',
    'mookie1.com',
    'rlcdn.com',
    'turn.com',
    'eyeota.net',
    'adsymptotic.com',
    'adcolony.com',
    'applovin.com',
    'unityads.unity3d.com',
    'chartbeat.com',
    'hotjar.com',
    'mixpanel.com',
    'segment.io',
    'amplitude.com',
    'kissmetrics.com',
    'newrelic.com',
    'optimizely.com',
    'doubleclick.com',
    'ads.facebook.com',
    'connect.facebook.net',
    'facebook.net',
    'pixel.facebook.com',
    'analytics.twitter.com',
    'ads.yahoo.com',
    'advertising.com',
    'tracking.facebook.com',
  ];
}
