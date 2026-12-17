import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/bookmarks_controller.dart';
import '../../providers/history_controller.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';

class StartScreen extends StatefulWidget {
  final bool isIncognito;
  final ValueChanged<String> onPick;
  const StartScreen({super.key, required this.isIncognito, required this.onPick});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _searchController;
  late final FocusNode _searchFocus;
  late final AnimationController _enterCtrl;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocus = FocusNode();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _enterCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitted) return;
    final v = _searchController.text.trim();
    if (v.isEmpty) return;
    _submitted = true;
    HapticFeedback.selectionClick();
    widget.onPick(v);
    Future.microtask(() {
      if (mounted) _searchController.clear();
      _submitted = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final settings = context.watch<SettingsController>();
    final topSites = context.watch<TopSitesController>();
    final bookmarks = context.watch<BookmarksController>();
    final history = context.watch<HistoryController>();
    final mq = MediaQuery.of(context);
    final isWide = mq.size.width > 700;
    final hPad = isWide ? 64.0 : 20.0;

    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _enterCtrl,
        curve: Curves.easeOutCubic,
      ),
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 24),
        children: [
          const SizedBox(height: 24),
          _Logo(theme: theme, isIncognito: widget.isIncognito),
          const SizedBox(height: 18),
          _Headline(theme: theme, isIncognito: widget.isIncognito),
          const SizedBox(height: 6),
          _Subtitle(theme: theme, isIncognito: widget.isIncognito),
          const SizedBox(height: 28),
          _SearchField(
            controller: _searchController,
            focusNode: _searchFocus,
            theme: theme,
            settings: settings,
            onSubmit: _submit,
          ),
          const SizedBox(height: 28),
          if (topSites.sites.isNotEmpty)
            _Section(
              title: 'Top sites',
              theme: theme,
              child: _TopSitesGrid(
                sites: topSites.sites,
                isWide: isWide,
                onPick: widget.onPick,
              ),
            ),
          if (bookmarks.all.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Section(
              title: 'Bookmarks',
              theme: theme,
              trailingLabel: 'See all',
              onTrailing: () {
                widget.onPick('zenith://bookmarks');
              },
              child: Column(
                children: bookmarks.all
                    .take(4)
                    .map((b) => _RowLink(
                          title: b.title.isEmpty ? b.url : b.title,
                          subtitle: b.url,
                          iconData: LucideIcons.bookmark,
                          onTap: () => widget.onPick(b.url),
                        ))
                    .toList(growable: false),
              ),
            ),
          ],
          if (history.all.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Section(
              title: 'Recently visited',
              theme: theme,
              child: Column(
                children: history.all
                    .take(5)
                    .map((h) => _RowLink(
                          title: h.title.isEmpty ? h.url : h.title,
                          subtitle: h.url,
                          iconData: LucideIcons.clock,
                          onTap: () => widget.onPick(h.url),
                        ))
                    .toList(growable: false),
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  final ZenithThemeColors theme;
  final bool isIncognito;
  const _Logo({required this.theme, required this.isIncognito});

  @override
  Widget build(BuildContext context) {
    final grad = isIncognito
        ? const LinearGradient(colors: [Color(0xFFFF2E93), Color(0xFF8A2BE2)])
        : theme.gradientPrimaryToSecondary() ??
            LinearGradient(colors: [theme.primary, theme.secondary]);
    return Center(
      child: RepaintBoundary(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: grad,
            boxShadow: [
              BoxShadow(
                color: theme.secondary.withValues(alpha: 0.45),
                blurRadius: 22,
                spreadRadius: 1,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            isIncognito ? LucideIcons.eyeOff : LucideIcons.globe,
            size: 30,
            color: GlassColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  final ZenithThemeColors theme;
  final bool isIncognito;
  const _Headline({required this.theme, required this.isIncognito});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        isIncognito ? 'Private browsing' : 'Search the web',
        style: GlassTextStyles.titleLarge.copyWith(
          color: GlassColors.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

class _Subtitle extends StatelessWidget {
  final ZenithThemeColors theme;
  final bool isIncognito;
  const _Subtitle({required this.theme, required this.isIncognito});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        isIncognito
            ? 'No history, no cookies, no cache.'
            : 'Type a URL or a search query to get started.',
        style: GlassTextStyles.bodyMedium.copyWith(
          color: GlassColors.textMuted,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _SearchField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ZenithThemeColors theme;
  final SettingsController settings;
  final VoidCallback onSubmit;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.theme,
    required this.settings,
    required this.onSubmit,
  });

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return RepaintBoundary(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _focused
                ? t.secondary.withValues(alpha: 0.75)
                : GlassColors.glassBorder,
            width: _focused ? 1.2 : 0.6,
          ),
          boxShadow: [
            if (_focused)
              BoxShadow(
                color: t.secondary.withValues(alpha: 0.25),
                blurRadius: 18,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(
              LucideIcons.search,
              size: 18,
              color: _focused ? t.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                style: GlassTextStyles.bodyLarge.copyWith(
                  color: GlassColors.textPrimary,
                  fontSize: 16,
                ),
                cursorColor: t.secondary,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText:
                      'Search with ${widget.settings.searchEngine.name} or type a URL',
                  hintStyle: GlassTextStyles.bodyLarge.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 15,
                  ),
                ),
                onSubmitted: (_) => widget.onSubmit(),
              ),
            ),
            if (widget.controller.text.isNotEmpty)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(LucideIcons.x, size: 16),
                color: GlassColors.textMuted,
                onPressed: () {
                  widget.controller.clear();
                  widget.focusNode.requestFocus();
                  setState(() {});
                },
              ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final ZenithThemeColors theme;
  final Widget child;
  final String? trailingLabel;
  final VoidCallback? onTrailing;
  const _Section({
    required this.title,
    required this.theme,
    required this.child,
    this.trailingLabel,
    this.onTrailing,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title.toUpperCase(),
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.primary,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (trailingLabel != null && onTrailing != null)
                GestureDetector(
                  onTap: onTrailing,
                  child: Text(
                    trailingLabel!,
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _TopSitesGrid extends StatelessWidget {
  final List<String> sites;
  final bool isWide;
  final ValueChanged<String> onPick;
  const _TopSitesGrid({
    required this.sites,
    required this.isWide,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sites.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 6 : 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.0,
      ),
      itemBuilder: (_, i) {
        final url = sites[i];
        return _TopSiteTile(
          url: url,
          onTap: () => onPick(url),
        );
      },
    );
  }
}

class _TopSiteTile extends StatelessWidget {
  final String url;
  final VoidCallback onTap;
  const _TopSiteTile({required this.url, required this.onTap});

  @override
  Widget build(BuildContext context) {
    String host = url;
    try {
      final u = Uri.parse(url);
      if (u.host.isNotEmpty) host = u.host;
    } catch (_) {}
    final initial = host.isNotEmpty ? host[0].toUpperCase() : '?';
    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: GlassColors.glassWhiteSelected,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: GlassTextStyles.bodyLarge.copyWith(
                      color: GlassColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RowLink extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData iconData;
  final VoidCallback onTap;
  const _RowLink({
    required this.title,
    required this.subtitle,
    required this.iconData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Icon(iconData, size: 14, color: GlassColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GlassTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.arrowUpRight,
                  size: 12,
                  color: GlassColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
