import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/high_refresh_rate.dart';
import '../../core/in_app_back.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/browser_tab.dart';
import '../../models/download.dart';
import '../../providers/bookmarks_controller.dart';
import '../../providers/downloads_controller.dart';
import '../../providers/history_controller.dart';
import '../../providers/restrictions_controller.dart';
import '../../providers/settings_controller.dart';
import '../../providers/tabs_controller.dart';
import '../../providers/theme_controller.dart';
import '../../providers/site_permissions_controller.dart';
import '../../models/site_permission.dart';
import '../widgets/find_bar.dart';
import '../widgets/granite/granite_view.dart';
import '../widgets/granite_banner.dart';
import '../widgets/url_bar.dart';
import 'agent_page.dart';
import 'bookmarks_screen.dart';
import 'downloads_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'search_engine_screen.dart';
import 'settings_screen.dart';
import 'tabs_screen.dart';
import 'theme_selector_sheet.dart';

// A dialog, menu or extension panel still shows the underlying web page.
// Only a covering page route should deactivate the selected Gecko session.
final browserPageObserver = RouteObserver<PageRoute<dynamic>>();

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen>
    with TickerProviderStateMixin {
  bool _findOpen = false;
  bool _agentOpen = false;
  GraniteController? _activeController;
  final _retainedTabIds = <String>[];
  final _controllers = <String, GraniteController>{};
  bool _blockedByRestrictions = false;
  late final AnimationController _webViewFadeCtrl;
  late final Animation<double> _webViewFade;
  String? _webViewFadeKey;
  late final InAppBackHandler _backHandler;

  @override
  void initState() {
    super.initState();
    _webViewFadeCtrl = AnimationController(
      vsync: this,
      duration: HighRefreshRate.proportional(const Duration(milliseconds: 220)),
      value: 1,
    );
    _webViewFade = CurvedAnimation(
      parent: _webViewFadeCtrl,
      curve: Curves.easeOutCubic,
    );
    _backHandler = InAppBackHandler(
      findOpen: () => _findOpen,
      closeFind: () => setState(() => _findOpen = false),
      canWebViewGoBack: () async {
        final c = _activeController;
        if (c == null) return false;
        return c.canGoBack;
      },
      webViewGoBack: () async {
        final c = _activeController;
        if (c == null) return;
        await c.goBack();
      },
      activeTabIsStartPage: _activeTabIsStartPage,
      goToStartPage: _goToStartPage,
      tabCount: () => context.read<TabsController>().tabs.length,
      closeActiveTab: _closeActiveTab,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final tabs = context.read<TabsController>();
      if (tabs.tabs.isEmpty) {
        await tabs.newTab();
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _webViewFadeCtrl.dispose();
    super.dispose();
  }

  bool _activeTabIsStartPage() {
    final t = context.read<TabsController>().activeTab;
    if (t == null) return true;
    if (t.url.isEmpty) return true;
    if (t.url.startsWith('zenith://')) return true;
    return false;
  }

  Future<void> _goToStartPage() async {
    final tabs = context.read<TabsController>();
    final t = tabs.activeTab;
    if (t == null) return;
    await tabs.update(t.id, (x) => x.copyWith(url: ''));
  }

  Future<void> _closeActiveTab() async {
    final tabs = context.read<TabsController>();
    final t = tabs.activeTab;
    if (t == null) return;
    HapticFeedback.lightImpact();
    await tabs.closeTab(t.id);
  }

  void _maybeAnimateOnAttach(String tabId) {
    if (_webViewFadeKey == tabId) return;
    _webViewFadeKey = tabId;
    _webViewFadeCtrl
      ..reset()
      ..forward();
  }

  /// Resolves a user-typed string to a URL.
  /// - If it has a scheme, normalize and return.
  /// - If it has a space or no dot, treat as a search query.
  /// - If it looks like a host, add https://.
  Future<String> _resolve(String input) async {
    final raw = input.trim();
    if (raw.isEmpty) return '';

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return _normalizeScheme(raw);
    }

    // Single word or multi-word → search.
    if (!raw.contains('.') || raw.contains(' ')) {
      return _searchUrlFor(raw);
    }

    if (_isLocalhostish(raw)) {
      return _normalizeScheme('http://$raw');
    }

    if (_looksLikeUrl(raw)) {
      return _normalizeScheme('https://$raw');
    }

    return _searchUrlFor(raw);
  }

  String _normalizeScheme(String url) {
    if (_settings().httpsOnly && url.startsWith('http://')) {
      return 'https://${url.substring(7)}';
    }
    return url;
  }

  bool _isLocalhostish(String s) {
    final lower = s.toLowerCase();
    if (lower == 'localhost' || lower.startsWith('localhost:')) return true;
    return RegExp(r'^\d{1,3}(\.\d{1,3}){3}(:\d+)?(/.*)?$').hasMatch(s);
  }

  bool _looksLikeUrl(String s) {
    return RegExp(
      r'^[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?)+(:\d+)?(/.*)?$',
    ).hasMatch(s);
  }

  String _searchUrlFor(String q) {
    final engine = _settings().searchEngine;
    return engine.urlFor(q);
  }

  SettingsController _settings() => context.read<SettingsController>();

  void _attachController(BrowserTab tab, GraniteController c) {
    _controllers[tab.id] = c;
    c.downloadRequest = (download) => _handleDownloadRequest(tab, c, download);
    c.downloadUpdate = _handleDownloadUpdate;
    c.externalNavigationRequest = _handleExternalNavigation;
    c.newWindowRequest = (url) => _openNewWindow(tab, url);
    if (context.read<TabsController>().activeTabId != tab.id) return;
    if (_activeController == c) return;
    _activeController = c;
  }

  Future<void> _handleExternalNavigation(Map<String, dynamic> request) async {
    if (!mounted || request['hasUserGesture'] != true) return;
    final uri = Uri.tryParse(request['url'] as String? ?? '');
    if (uri == null ||
        !const {
          'tel',
          'mailto',
          'sms',
          'geo',
        }.contains(uri.scheme.toLowerCase())) {
      return;
    }
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showError('No installed app can open this link.');
      }
    } catch (_) {
      _showError('Could not open this link in another app.');
    }
  }

  Future<void> _openNewWindow(BrowserTab sourceTab, String url) async {
    if (!mounted) return;
    final uri = Uri.tryParse(url);
    final scheme = uri?.scheme.toLowerCase();
    if (uri == null ||
        !const {'http', 'https', 'about'}.contains(scheme) ||
        (scheme != 'about' && uri.host.isEmpty)) {
      return;
    }
    var targetUrl = url;
    if (_settings().httpsOnly && scheme == 'http') {
      targetUrl = uri.replace(scheme: 'https').toString();
    }
    if (context.read<RestrictionsController>().evaluate(targetUrl) ==
        RestrictionDecision.block) {
      _showError('Blocked by restrictions.');
      return;
    }
    final tabs = context.read<TabsController>();
    if (tabs.tabs.length >= 20) {
      _showError('Close a tab before opening another window.');
      return;
    }
    await tabs.newTab(url: targetUrl, incognito: sourceTab.isIncognito);
  }

  Future<bool> _handleDownloadRequest(
    BrowserTab tab,
    GraniteController source,
    Map<String, dynamic> request,
  ) async {
    if (!mounted) return false;
    final id = request['id'] as String?;
    final url = request['url'] as String?;
    final filename = request['filename'] as String?;
    final savedPath = request['savedPath'] as String?;
    if (id == null ||
        id.isEmpty ||
        url == null ||
        filename == null ||
        savedPath == null) {
      return false;
    }

    final downloads = context.read<DownloadsController>();
    try {
      await downloads.start(
        id: id,
        url: url,
        filename: filename,
        mimeType: request['mimeType'] as String?,
        savedPath: savedPath,
        bytesTotal: (request['bytesTotal'] as num?)?.toInt() ?? 0,
        isIncognito: tab.isIncognito,
      );
      downloads.registerCancelHandler(id, () => source.cancelDownload(id));
    } catch (_) {
      return false;
    }

    if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Downloading $filename'),
          action: SnackBarAction(
            label: 'Downloads',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const DownloadsScreen())),
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _handleDownloadUpdate(Map<String, dynamic> update) async {
    if (!mounted) return;
    final id = update['id'] as String?;
    if (id == null) return;
    final status = DownloadStatus.values.firstWhere(
      (value) => value.name == update['status'],
      orElse: () => DownloadStatus.failed,
    );
    await context.read<DownloadsController>().update(
      id,
      (item) => item.copyWith(
        bytesDownloaded:
            (update['bytesDownloaded'] as num?)?.toInt() ??
            item.bytesDownloaded,
        bytesTotal: (update['bytesTotal'] as num?)?.toInt() ?? item.bytesTotal,
        status: status,
        error: update['error'] as String?,
      ),
    );
  }

  Future<bool> _onWillStart(String url) async {
    if (!mounted) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || !['https', 'http', 'about'].contains(uri.scheme)) {
      return false;
    }
    if (_settings().httpsOnly && uri.scheme == 'http') {
      _activeController?.loadUrl(uri.replace(scheme: 'https').toString());
      return false;
    }
    final res = context.read<RestrictionsController>().evaluate(url);
    if (res == RestrictionDecision.block) {
      setState(() => _blockedByRestrictions = true);
      return false;
    }
    return true;
  }

  Future<void> _openAgent() async {
    final tabs = context.read<TabsController>();
    final tab = tabs.activeTab;
    if (_agentOpen ||
        tab == null ||
        tab.isIncognito ||
        _blockedByRestrictions) {
      return;
    }
    _agentOpen = true;
    try {
      FocusScope.of(context).unfocus();
      await askAgent(
        context,
        _activeTabIsStartPage() ? null : _controllers[tab.id],
        stillCurrent: () =>
            mounted &&
            tabs.activeTabId == tab.id &&
            tabs.activeTab?.isIncognito == false &&
            !_blockedByRestrictions,
      );
    } on PlatformException {
      if (!mounted) return;
      _showError(
        'Could not open Agent. Try again after the page finishes loading.',
      );
    } finally {
      _agentOpen = false;
    }
  }

  void _showMenu() async {
    final settings = context.read<SettingsController>();
    final tabs = context.read<TabsController>();
    final theme = context.read<ThemeController>().currentEffectiveTheme;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .72,
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _MenuRow(
                icon: LucideIcons.plus,
                label: 'New tab',
                onTap: () async {
                  Navigator.pop(ctx);
                  await tabs.newTab();
                },
              ),
              _MenuRow(
                icon: LucideIcons.eyeOff,
                label: 'New incognito tab',
                onTap: () async {
                  Navigator.pop(ctx);
                  await tabs.newTab(incognito: true);
                },
              ),
              _MenuRow(
                icon: LucideIcons.layoutGrid,
                label: 'Tabs (${tabs.tabs.length})',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const TabsScreen()));
                },
              ),
              _MenuRow(
                icon: LucideIcons.bookmark,
                label: 'Bookmarks',
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await Navigator.of(context).push<String>(
                    MaterialPageRoute(builder: (_) => const BookmarksScreen()),
                  );
                  if (result != null && result.isNotEmpty && mounted) {
                    final t = tabs.activeTab;
                    if (t != null) {
                      final c = _activeController;
                      if (c != null) {
                        await c.loadUrl(result);
                      }
                      await tabs.update(
                        t.id,
                        (x) => x.copyWith(url: result, title: result),
                      );
                    }
                  }
                },
              ),
              _MenuRow(
                icon: LucideIcons.clock,
                label: 'History',
                onTap: () async {
                  Navigator.pop(ctx);
                  final result = await Navigator.of(context).push<String>(
                    MaterialPageRoute(builder: (_) => const HistoryScreen()),
                  );
                  if (result != null && mounted) {
                    final tab = tabs.activeTab;
                    if (tab != null) {
                      await tabs.update(
                        tab.id,
                        (current) => current.copyWith(url: result),
                      );
                    }
                  }
                },
              ),
              _MenuRow(
                icon: LucideIcons.download,
                label: 'Downloads',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const DownloadsScreen()),
                  );
                },
              ),
              const Divider(color: GlassColors.glassBorder, height: 24),
              _MenuRow(
                icon: LucideIcons.search,
                label: 'Find in page',
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _findOpen = true);
                },
              ),
              if (tabs.activeTab?.isIncognito == false)
                _MenuRow(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Ask Agent',
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _openAgent();
                  },
                ),
              _MenuRow(
                icon: LucideIcons.share2,
                label: 'Share page',
                onTap: () async {
                  Navigator.pop(ctx);
                  final t = tabs.activeTab;
                  if (t == null) return;
                  await Share.share('${t.title}\n${t.url}');
                },
              ),
              const Divider(color: GlassColors.glassBorder, height: 24),
              _MenuRow(
                icon: LucideIcons.searchCode,
                label: 'Search engine (${settings.searchEngine.name})',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SearchEngineScreen(),
                    ),
                  );
                },
              ),
              _MenuRow(
                icon: LucideIcons.palette,
                label: 'Theme',
                onTap: () {
                  Navigator.pop(ctx);
                  showThemeSelectorSheet(context);
                },
              ),
              _MenuRow(
                icon: LucideIcons.settings,
                label: 'Settings',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showError(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: GlassColors.glassWhite,
        content: Text(s, style: GlassTextStyles.bodyMedium),
      ),
    );
  }

  Future<void> _toggleBookmark() async {
    final tabs = context.read<TabsController>();
    final t = tabs.activeTab;
    if (t == null) return;
    final url = t.url;
    if (url.isEmpty || url.startsWith('zenith://')) return;
    final bookmarks = context.read<BookmarksController>();
    if (bookmarks.isBookmarked(url)) {
      final existing = bookmarks.all.firstWhere((b) => b.url == url);
      await bookmarks.remove(existing.id);
      _showError('Bookmark removed');
    } else {
      await bookmarks.add(
        url: url,
        title: t.title.isNotEmpty ? t.title : url,
        folder: 'Bookmarks',
      );
      _showError('Bookmark added');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final settings = context.watch<SettingsController>();
    final tabs = context.watch<TabsController>();
    final active = tabs.activeTab;
    _retainedTabIds.removeWhere((id) => !tabs.tabs.any((tab) => tab.id == id));
    if (active != null) {
      _retainedTabIds.remove(active.id);
      _retainedTabIds.add(active.id);
    }
    // Two warm sessions bound native renderer memory while preserving nearby
    // tab history, forms and scroll state. Older tabs reopen from their URL.
    while (_retainedTabIds.length > 2) {
      _retainedTabIds.removeAt(0);
    }
    _controllers.removeWhere((id, _) => !_retainedTabIds.contains(id));
    _activeController = _controllers[active?.id];
    final bookmarks = context.watch<BookmarksController>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final handled = await _backHandler.handle();
        if (!handled && mounted) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              UrlBar(
                url: active?.url ?? '',
                title: active?.title ?? '',
                isLoading: active?.isLoading ?? false,
                progress: active?.progress ?? 0,
                isSecure: (active?.url.startsWith('https') ?? false),
                canGoBack: active?.canGoBack ?? false,
                canGoForward: active?.canGoForward ?? false,
                isIncognito: active?.isIncognito ?? false,
                isBookmarked: active != null && active.url.isNotEmpty
                    ? bookmarks.isBookmarked(active.url)
                    : false,
                onSubmit: (s) async {
                  final restrictionsController = context
                      .read<RestrictionsController>();
                  final url = await _resolve(s);
                  if (url.isEmpty) return;
                  final restrictions = restrictionsController.evaluate(url);
                  if (restrictions == RestrictionDecision.block) {
                    _showError('Blocked by restrictions.');
                    return;
                  }
                  final c = _activeController;
                  if (c != null) {
                    await c.loadUrl(url);
                    if (active != null) {
                      await tabs.update(
                        active.id,
                        (t) => t.copyWith(url: url, title: s),
                      );
                    }
                  } else {
                    // No controller yet (page still initializing).
                    // Update the tab URL so the WebView loads it when ready.
                    if (active != null) {
                      await tabs.update(
                        active.id,
                        (t) => t.copyWith(url: url, title: s),
                      );
                    }
                  }
                },
                onBack: () async {
                  final c = _activeController;
                  if (c == null) return;
                  await c.goBack();
                },
                onForward: () async {
                  final c = _activeController;
                  if (c == null) return;
                  await c.goForward();
                },
                onRefresh: () async {
                  final c = _activeController;
                  if (c == null) return;
                  await c.reload();
                },
                onStop: () async {
                  final c = _activeController;
                  if (c == null) return;
                  await c.stopLoading();
                },
                onMenu: _showMenu,
                onAgent:
                    active != null &&
                        !active.isIncognito &&
                        !_blockedByRestrictions
                    ? _openAgent
                    : null,
                onBookmarkToggle: _toggleBookmark,
                onHome: () async {
                  final t = tabs.activeTab;
                  if (t == null) return;
                  await tabs.update(
                    t.id,
                    (x) => x.copyWith(url: '', title: 'Home'),
                  );
                  HapticFeedback.lightImpact();
                },
              ),
              const GraniteBanner(),
              if (_findOpen)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: FindBar(
                    controller: _activeController,
                    onClose: () => setState(() => _findOpen = false),
                  ),
                ),
              if (tabs.tabs.length > 1)
                _TabStrip(
                  tabs: tabs.tabs,
                  activeTabId: tabs.activeTabId,
                  onActivate: (id) async {
                    await tabs.activate(id);
                    if (mounted) {
                      setState(() => _webViewFadeKey = null);
                    }
                  },
                  onClose: (id) => tabs.closeTab(id),
                  theme: theme,
                ),
              Expanded(
                child: _blockedByRestrictions
                    ? _BlockedView(
                        theme: theme,
                        onBack: () =>
                            setState(() => _blockedByRestrictions = false),
                      )
                    : active == null
                    ? const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : FadeTransition(
                        opacity: _webViewFade,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            for (final id in _retainedTabIds)
                              Offstage(
                                key: ValueKey('wv_$id'),
                                offstage: id != active.id,
                                child: TickerMode(
                                  enabled: id == active.id,
                                  child: _WebViewLayer(
                                    key: ValueKey('layer_$id'),
                                    tab: tabs.tabs.firstWhere(
                                      (tab) => tab.id == id,
                                    ),
                                    active: id == active.id,
                                    onAttach: _attachController,
                                    onWillStart: (url) async =>
                                        id == tabs.activeTabId &&
                                        await _onWillStart(url),
                                    onFirstPaint: id == active.id
                                        ? _maybeAnimateOnAttach
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              if (settings.bottomToolbar)
                _BottomToolbar(
                  activeTab: active,
                  onNewTab: () => tabs.newTab(),
                  onShowTabs: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const TabsScreen())),
                  onShowBookmarks: () async {
                    final result = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const BookmarksScreen(),
                      ),
                    );
                    if (result != null && result.isNotEmpty && mounted) {
                      final t = tabs.activeTab;
                      if (t != null) {
                        final c = _activeController;
                        if (c != null) {
                          await c.loadUrl(result);
                        }
                        await tabs.update(
                          t.id,
                          (x) => x.copyWith(url: result, title: result),
                        );
                      }
                    }
                  },
                  onShowMenu: _showMenu,
                  onShowDownloads: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const DownloadsScreen()),
                  ),
                  onHome: () async {
                    final t = tabs.activeTab;
                    if (t == null) return;
                    await tabs.update(
                      t.id,
                      (x) => x.copyWith(url: '', title: 'Home'),
                    );
                    HapticFeedback.lightImpact();
                  },
                  theme: theme,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WebViewLayer extends StatefulWidget {
  final BrowserTab tab;
  final void Function(BrowserTab, GraniteController) onAttach;
  final Future<bool> Function(String) onWillStart;
  final bool active;
  final void Function(String tabId)? onFirstPaint;
  const _WebViewLayer({
    super.key,
    required this.tab,
    required this.onAttach,
    required this.onWillStart,
    this.active = true,
    this.onFirstPaint,
  });

  @override
  State<_WebViewLayer> createState() => _WebViewLayerState();
}

class _WebViewLayerState extends State<_WebViewLayer>
    with WidgetsBindingObserver, RouteAware {
  GraniteController? _controller;
  bool _attached = false;
  bool _foreground = true;
  bool _routeVisible = true;
  PageRoute<dynamic>? _observed;
  String? _failedUrl;

  void _syncActive() {
    _controller?.setActive(widget.active && _foreground && _routeVisible);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncActive();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _observed) {
      browserPageObserver.unsubscribe(this);
      _observed = route;
      browserPageObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    _syncActive();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    _syncActive();
  }

  GraniteController _ensureController() {
    _controller ??= GraniteController();
    _controller!.onInterrupted = (url) {
      if (!mounted) return;
      setState(() => _failedUrl = url);
      context.read<TabsController>().update(
        widget.tab.id,
        (t) => t.copyWith(isLoading: false, progress: 0),
      );
      widget.onFirstPaint?.call(widget.tab.id);
    };
    _controller!.navigationPolicy = (url) async =>
        mounted && await widget.onWillStart(url);
    _controller!.sitePermission = _requestSitePermission;
    _controller!.androidPermissions = (names) async {
      for (final name in names) {
        final permission = switch (name) {
          'android.permission.CAMERA' => Permission.camera,
          'android.permission.RECORD_AUDIO' => Permission.microphone,
          'android.permission.ACCESS_COARSE_LOCATION' ||
          'android.permission.ACCESS_FINE_LOCATION' =>
            Permission.locationWhenInUse,
          _ => null,
        };
        if (permission == null || !await permission.request().isGranted) {
          return false;
        }
      }
      return true;
    };
    return _controller!;
  }

  Future<bool> _requestSitePermission(Map<String, dynamic> request) async {
    if (!mounted) return false;
    final uri = Uri.tryParse('${request['uri']}');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    final rules = context.read<SitePermissionsController>();
    final kinds = (request['kinds'] as List? ?? []).cast<String>();
    if (kinds.isEmpty) return false;
    for (final kind in kinds) {
      final permission = SitePermission.values
          .where((value) => value.name == kind)
          .firstOrNull;
      if (permission == null) return false;
      final decision = rules.decisionFor(uri.origin, permission);
      if (decision == SitePermissionDecision.block) return false;
      if (decision == SitePermissionDecision.allow) continue;
      if (!mounted) return false;
      final allow = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Allow ${permission.label.toLowerCase()}?'),
          content: Text(
            '${uri.origin} is requesting ${permission.label.toLowerCase()} access.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Block'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Allow this time'),
            ),
          ],
        ),
      );
      if (allow != true) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final controller = _ensureController();
    // Attach the controller to the parent immediately so URL bar
    // submissions work even before the platform view is fully ready.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_attached) {
        _attached = true;
        widget.onAttach(widget.tab, controller);
      }
    });
  }

  @override
  void dispose() {
    browserPageObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<String> _resolveInput(String input) async {
    final raw = input.trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    if (!raw.contains('.') || raw.contains(' ')) {
      final engine = context.read<SettingsController>().searchEngine;
      return engine.urlFor(raw);
    }
    return 'https://$raw';
  }

  @override
  void didUpdateWidget(_WebViewLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncActive();
    if (widget.active && !oldWidget.active && _controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) widget.onAttach(widget.tab, _controller!);
      });
    }
    // If the tab URL changed (e.g. user submitted a new URL), load it.
    if (oldWidget.tab.url != widget.tab.url &&
        widget.tab.url.isNotEmpty &&
        _controller != null &&
        _controller!.isReady &&
        _controller!.currentUrl != widget.tab.url) {
      _controller!.loadUrl(widget.tab.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _ensureController();
    final settings = context.watch<SettingsController>();

    // Show the home screen when the tab has no URL.
    if (widget.tab.url.isEmpty) {
      return HomeScreen(
        isIncognito: widget.tab.isIncognito,
        onSubmit: (input) async {
          final tabs = context.read<TabsController>();
          final resolved = await _resolveInput(input);
          if (resolved.isEmpty) return;
          if (!await widget.onWillStart(resolved)) return;
          await tabs.update(
            widget.tab.id,
            (t) => t.copyWith(url: resolved, title: input),
          );
        },
      );
    }

    return Stack(
      children: [
        GraniteView(
          key: ValueKey('gv_${widget.tab.id}'),
          initialUrl: widget.tab.url,
          privateMode: widget.tab.isIncognito,
          engineSettings: {
            'javaScript': settings.javaScript,
            'blockTrackers': settings.adBlock,
            'desktopMode': settings.desktopMode,
            'userAgent': settings.userAgent,
          },
          controller: controller,
          onAttach: (c) {
            _syncActive();
            if (!_attached) {
              _attached = true;
              widget.onAttach(widget.tab, c);
            }
          },
          onLoadStart: (url) async {
            if (_failedUrl != null) setState(() => _failedUrl = null);
            widget.onAttach(widget.tab, controller);
            final tabs = context.read<TabsController>();
            await tabs.update(
              widget.tab.id,
              (t) => t.copyWith(url: url, isLoading: true, progress: 0),
            );
          },
          onLoadStop: (url) async {
            if (_failedUrl != null || controller.currentUrl != url) return;
            final tabs = context.read<TabsController>();
            final settings = context.read<SettingsController>();
            final history = context.read<HistoryController>();
            final topSites = context.read<TopSitesController>();
            final title = controller.currentTitle;
            await tabs.update(
              widget.tab.id,
              (t) => t.copyWith(
                url: url,
                title: title.isEmpty ? url : title,
                isLoading: false,
                progress: 100,
              ),
            );
            if (!mounted) return;
            try {
              if (!widget.tab.isIncognito &&
                  settings.saveHistory &&
                  url.isNotEmpty &&
                  !url.startsWith('zenith://') &&
                  url != 'about:blank') {
                await history.record(url: url, title: title);
                await topSites.add(url);
              }
            } catch (_) {}
            if (mounted) widget.onFirstPaint?.call(widget.tab.id);
          },
          onProgressChanged: (p) async {
            final tabs = context.read<TabsController>();
            await tabs.update(widget.tab.id, (t) => t.copyWith(progress: p));
          },
          onTitleChanged: (title) async {
            if (title.isNotEmpty) {
              final tabs = context.read<TabsController>();
              await tabs.update(widget.tab.id, (t) => t.copyWith(title: title));
            }
          },
          onCanGoBack: (v) async {
            final tabs = context.read<TabsController>();
            await tabs.update(widget.tab.id, (t) => t.copyWith(canGoBack: v));
          },
          onCanGoForward: (v) async {
            final tabs = context.read<TabsController>();
            await tabs.update(
              widget.tab.id,
              (t) => t.copyWith(canGoForward: v),
            );
          },
        ),
        if (_failedUrl != null)
          Positioned.fill(
            child: Material(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 44),
                      const SizedBox(height: 12),
                      const Text('Page could not be loaded'),
                      Text(
                        Uri.tryParse(_failedUrl!)?.host ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => controller.loadUrl(_failedUrl!),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _failedUrl = null),
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TabStrip extends StatelessWidget {
  final List<BrowserTab> tabs;
  final String? activeTabId;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onClose;
  final ZenithThemeColors theme;

  const _TabStrip({
    required this.tabs,
    required this.activeTabId,
    required this.onActivate,
    required this.onClose,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: tabs.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (_, i) {
          if (i == tabs.length) {
            return Center(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => context.read<TabsController>().newTab(),
                  child: Container(
                    width: 32,
                    height: 28,
                    decoration: BoxDecoration(
                      color: GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: GlassColors.glassBorder,
                        width: 0.5,
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.plus,
                      size: 14,
                      color: GlassColors.textMuted,
                    ),
                  ),
                ),
              ),
            );
          }
          final tab = tabs[i];
          final isActive = tab.id == activeTabId;
          return GestureDetector(
            onTap: () => onActivate(tab.id),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 160, minWidth: 80),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: tab.isIncognito
                    ? theme.tertiary.withValues(alpha: 0.15)
                    : isActive
                    ? GlassColors.glassWhiteSelected
                    : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isActive
                      ? theme.secondary.withValues(alpha: 0.5)
                      : GlassColors.glassBorder,
                  width: isActive ? 1.2 : 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab.isIncognito ? LucideIcons.eyeOff : LucideIcons.globe,
                    size: 10,
                    color: tab.isIncognito
                        ? theme.tertiary
                        : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _tabLabel(tab),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: isActive
                            ? GlassColors.textPrimary
                            : GlassColors.textMuted,
                        fontSize: 10,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    tooltip: 'Close tab',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    onPressed: () => onClose(tab.id),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 13,
                      color: GlassColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _tabLabel(BrowserTab tab) {
    if (tab.title.isNotEmpty) return tab.title;
    if (tab.url.isEmpty) return 'New tab';
    return _hostOf(tab.url);
  }

  String _hostOf(String url) {
    if (url.isEmpty) return '';
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return '';
    }
  }
}

class _BlockedView extends StatelessWidget {
  final ZenithThemeColors theme;
  final VoidCallback onBack;
  const _BlockedView({required this.theme, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.shieldOff,
              size: 64,
              color: GlassColors.accentPink,
            ),
            const SizedBox(height: 16),
            Text(
              'Site blocked by restrictions',
              style: GlassTextStyles.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Your parent/admin has restricted access to this site. To request an exception, change the restrictions in Settings.',
              textAlign: TextAlign.center,
              style: GlassTextStyles.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onBack,
              child: Text(
                'GO BACK',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomToolbar extends StatelessWidget {
  final BrowserTab? activeTab;
  final VoidCallback onNewTab;
  final VoidCallback onShowTabs;
  final VoidCallback onShowBookmarks;
  final VoidCallback onShowMenu;
  final VoidCallback onShowDownloads;
  final VoidCallback onHome;
  final ZenithThemeColors theme;
  const _BottomToolbar({
    required this.activeTab,
    required this.onNewTab,
    required this.onShowTabs,
    required this.onShowBookmarks,
    required this.onShowMenu,
    required this.onShowDownloads,
    required this.onHome,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: GlassColors.glassWhite,
        border: Border(
          top: BorderSide(color: GlassColors.glassBorder, width: 0.6),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: onHome,
            icon: const Icon(LucideIcons.home, size: 20),
            tooltip: 'Home',
          ),
          IconButton(
            onPressed: onShowBookmarks,
            icon: const Icon(LucideIcons.bookmark, size: 20),
            tooltip: 'Bookmarks',
          ),
          IconButton(
            onPressed: onShowDownloads,
            icon: const Icon(LucideIcons.download, size: 20),
            tooltip: 'Downloads',
          ),
          IconButton(
            onPressed: onNewTab,
            icon: const Icon(LucideIcons.plus, size: 22),
            tooltip: 'New tab',
          ),
          IconButton(
            onPressed: onShowTabs,
            icon: const Icon(LucideIcons.layoutGrid, size: 20),
            tooltip: 'Tabs',
          ),
          IconButton(
            onPressed: onShowMenu,
            icon: const Icon(LucideIcons.menu, size: 20),
            tooltip: 'Menu',
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.textMuted),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
