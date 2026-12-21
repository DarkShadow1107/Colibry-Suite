import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/bookmarks_controller.dart';
import '../../providers/history_controller.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';

class UrlBar extends StatefulWidget {
  final String url;
  final String title;
  final bool isLoading;
  final int progress;
  final bool isSecure;
  final bool canGoBack;
  final bool canGoForward;
  final bool isIncognito;
  final bool isBookmarked;
  final ValueChanged<String> onSubmit;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onRefresh;
  final VoidCallback onStop;
  final VoidCallback onMenu;
  final VoidCallback? onAgent;
  final VoidCallback? onBookmarkToggle;
  final VoidCallback? onHome;

  const UrlBar({
    super.key,
    required this.url,
    required this.title,
    required this.isLoading,
    required this.progress,
    required this.isSecure,
    required this.canGoBack,
    required this.canGoForward,
    required this.isIncognito,
    this.isBookmarked = false,
    required this.onSubmit,
    required this.onBack,
    required this.onForward,
    required this.onRefresh,
    required this.onStop,
    required this.onMenu,
    this.onAgent,
    this.onBookmarkToggle,
    this.onHome,
  });

  @override
  State<UrlBar> createState() => _UrlBarState();
}

class _UrlBarState extends State<UrlBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;
  Timer? _debounce;
  HttpClient? _http;
  int _requestSeq = 0;
  List<String> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    _controller.text = widget.url;
    _focus.addListener(() {
      if (_focus.hasFocus != _editing) {
        setState(() => _editing = _focus.hasFocus);
      }
    });
  }

  @override
  void didUpdateWidget(covariant UrlBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update the field text when the URL changes from the outside (page
    // navigation, link click, etc.). We don't clobber the user's typing
    // because the parent only updates the URL after a submission, and
    // at that point the field text and the URL are consistent.
    if (oldWidget.url != widget.url && !_focus.hasFocus) {
      _controller.text = widget.url;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _http?.close(force: true);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final query = value.trim();
    // Private tabs never contact the search engine for suggestions.
    if (widget.isIncognito || query.length < 2 || query == widget.url) {
      if (_suggestions.isNotEmpty) setState(() => _suggestions = const []);
      return;
    }
    final local = _localSuggestions(query);
    if (local.isNotEmpty) setState(() => _suggestions = local);
    _debounce = Timer(
      const Duration(milliseconds: 220),
      () => _fetchSuggestions(query, local),
    );
  }

  /// Matches already on the device: browsing history first, then bookmarks.
  List<String> _localSuggestions(String query) {
    final result = <String>[];
    try {
      for (final entry in context.read<HistoryController>().search(query)) {
        if (result.length >= 3) break;
        if (!result.contains(entry.url)) result.add(entry.url);
      }
      for (final bookmark in context.read<BookmarksController>().search(
        query,
      )) {
        if (result.length >= 4) break;
        if (!result.contains(bookmark.url)) result.add(bookmark.url);
      }
    } catch (_) {
      // A provider that is not mounted yet simply yields no local matches.
    }
    return result;
  }

  Future<void> _fetchSuggestions(String query, List<String> local) async {
    final engine = context.read<SettingsController>().searchEngine;
    if (engine.suggestionUrl.isEmpty) return;
    final seq = ++_requestSeq;
    try {
      _http ??= HttpClient()..connectionTimeout = const Duration(seconds: 3);
      final request = await _http!.getUrl(
        Uri.parse(engine.suggestionUrlFor(query)),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 3),
      );
      if (response.statusCode != HttpStatus.ok) return;
      final body = await utf8.decoder.bind(response).join();
      if (!mounted || seq != _requestSeq) return;
      final found = <String>[];
      _collectSuggestions(jsonDecode(body), query, found);
      if (!mounted || seq != _requestSeq) return;
      final merged = <String>[];
      for (final suggestion in [...local, ...found]) {
        if (merged.length >= 6) break;
        if (!merged.contains(suggestion)) merged.add(suggestion);
      }
      setState(() => _suggestions = merged);
    } catch (_) {
      // Suggestions are optional: typing keeps working without them.
    }
  }

  /// Search engines wrap suggestions in different JSON shapes (a list for
  /// Google, objects for Bing and DuckDuckGo), so collect any string that
  /// extends the query.
  void _collectSuggestions(Object? node, String query, List<String> out) {
    if (node is String) {
      final value = node.trim();
      if (value.length > query.length &&
          value.toLowerCase().startsWith(query.toLowerCase()) &&
          !out.contains(value)) {
        out.add(value);
      }
    } else if (node is List) {
      for (final child in node) {
        _collectSuggestions(child, query, out);
      }
    } else if (node is Map) {
      for (final child in node.values) {
        _collectSuggestions(child, query, out);
      }
    }
  }

  void _acceptSuggestion(String suggestion) {
    _controller.text = suggestion;
    _controller.selection = TextSelection.collapsed(offset: suggestion.length);
    setState(() => _suggestions = const []);
    widget.onSubmit(suggestion);
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final settings = context.watch<SettingsController>();
    final isWide = MediaQuery.of(context).size.width > 700;
    final showBookmarkButton =
        widget.onBookmarkToggle != null &&
        widget.url.isNotEmpty &&
        !widget.url.startsWith('zenith://');
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _NavButton(
                icon: LucideIcons.arrowLeft,
                enabled: widget.canGoBack,
                onTap: widget.onBack,
              ),
              if (isWide) ...[
                const SizedBox(width: 2),
                _NavButton(
                  icon: LucideIcons.arrowRight,
                  enabled: widget.canGoForward,
                  onTap: widget.onForward,
                ),
              ],
              if (widget.onHome != null &&
                  !_editing &&
                  (MediaQuery.sizeOf(context).width >= 375 ||
                      !widget.canGoForward)) ...[
                const SizedBox(width: 2),
                _NavButton(
                  icon: LucideIcons.home,
                  enabled: true,
                  onTap: widget.onHome!,
                ),
              ],
              const SizedBox(width: 4),
              Expanded(
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: widget.isIncognito
                        ? theme.tertiary.withValues(alpha: 0.12)
                        : GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _editing
                          ? theme.secondary.withValues(alpha: 0.6)
                          : GlassColors.glassBorder,
                      width: _editing ? 1.2 : 0.6,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Icon(
                        widget.isSecure && !widget.isIncognito
                            ? LucideIcons.lock
                            : widget.isIncognito
                            ? LucideIcons.eyeOff
                            : LucideIcons.search,
                        size: 14,
                        color: widget.isIncognito
                            ? theme.tertiary
                            : widget.isSecure
                            ? theme.secondary
                            : GlassColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          focusNode: _focus,
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: !widget.isIncognito,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textPrimary,
                            fontSize: 13 * settings.fontScale.clamp(0.85, 1.4),
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: _hintFor(settings, widget),
                            hintStyle: GlassTextStyles.bodyMedium.copyWith(
                              color: GlassColors.textMuted,
                            ),
                          ),
                          onSubmitted: (v) {
                            setState(() => _suggestions = const []);
                            widget.onSubmit(v);
                            _focus.unfocus();
                          },
                          onChanged: _onQueryChanged,
                          onTap: () {
                            _controller.selection = TextSelection(
                              baseOffset: 0,
                              extentOffset: _controller.text.length,
                            );
                          },
                        ),
                      ),
                      if (widget.isLoading)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.secondary,
                            ),
                          ),
                        )
                      else if (_controller.text.isNotEmpty && _editing)
                        GestureDetector(
                          onTap: () {
                            _controller.clear();
                            setState(() {});
                          },
                          child: const Icon(
                            LucideIcons.x,
                            size: 14,
                            color: GlassColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (showBookmarkButton && !_editing)
                _NavButton(
                  icon: LucideIcons.bookmark,
                  color: widget.isBookmarked
                      ? theme.tertiary
                      : GlassColors.textMuted,
                  filled: widget.isBookmarked,
                  enabled: true,
                  onTap: widget.onBookmarkToggle!,
                ),
              _NavButton(
                icon: widget.isLoading ? LucideIcons.x : LucideIcons.rotateCw,
                enabled: true,
                onTap: widget.isLoading ? widget.onStop : widget.onRefresh,
              ),
              if (!isWide && widget.canGoForward && !_editing) ...[
                const SizedBox(width: 2),
                _NavButton(
                  icon: LucideIcons.arrowRight,
                  enabled: widget.canGoForward,
                  onTap: widget.onForward,
                ),
              ],
              if (widget.onAgent != null && !widget.isIncognito && !_editing)
                IconButton(
                  tooltip: 'Ask Agent',
                  onPressed: widget.onAgent,
                  style: IconButton.styleFrom(
                    foregroundColor: theme.secondary,
                    backgroundColor: theme.secondary.withValues(alpha: .16),
                    minimumSize: const Size.square(40),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 20),
                ),
              const SizedBox(width: 2),
              _NavButton(
                icon: LucideIcons.menu,
                enabled: true,
                onTap: widget.onMenu,
              ),
            ],
          ),
          if (_editing && _suggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6, left: 6, right: 6),
              decoration: BoxDecoration(
                color: theme.backgroundCard.withValues(alpha: 0.97),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final suggestion in _suggestions)
                    InkWell(
                      onTap: () => _acceptSuggestion(suggestion),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.search,
                              size: 14,
                              color: GlassColors.textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                suggestion,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GlassTextStyles.bodyMedium.copyWith(
                                  color: GlassColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              LucideIcons.arrowRight,
                              size: 13,
                              color: GlassColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (widget.progress > 0 && widget.progress < 100)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(1),
                child: LinearProgressIndicator(
                  value: (widget.progress / 100).clamp(0.0, 1.0),
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.isIncognito ? theme.tertiary : theme.secondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _hintFor(SettingsController settings, UrlBar bar) {
    if (bar.isLoading) return 'Loading…';
    if (bar.url.isNotEmpty) return bar.url;
    return 'Search or enter URL';
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final bool filled;
  final Color? color;
  final VoidCallback onTap;
  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.filled = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c =
        color ??
        (enabled
            ? GlassColors.textSecondary
            : GlassColors.textMuted.withValues(alpha: 0.5));
    return Material(
      color: filled ? Colors.white.withValues(alpha: 0.1) : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: Icon(icon, size: 18, color: c),
        ),
      ),
    );
  }
}
