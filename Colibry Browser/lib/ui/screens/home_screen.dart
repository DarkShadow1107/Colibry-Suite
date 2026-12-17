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

/// Safari-like start page: a quiet header, one large search pill, favourites,
/// and grouped cards for bookmarks and recent history. All surfaces use the
/// active suite theme.
class HomeScreen extends StatefulWidget {
  final bool isIncognito;
  final ValueChanged<String> onSubmit;
  const HomeScreen({
    super.key,
    required this.isIncognito,
    required this.onSubmit,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  late final AnimationController _enterCtrl;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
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
    final value = _searchController.text.trim();
    if (value.isEmpty) return;
    HapticFeedback.selectionClick();
    widget.onSubmit(value);
    _searchController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final settings = context.watch<SettingsController>();
    final topSites = context.watch<TopSitesController>();
    final history = context.watch<HistoryController>();
    final bookmarks = context.watch<BookmarksController>();
    final personal = !widget.isIncognito;
    final mq = MediaQuery.of(context);
    final isWide = mq.size.width > 700;
    final horizontal = isWide ? 64.0 : 20.0;

    return FadeTransition(
      opacity: CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOutCubic),
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 18, horizontal, 28),
        children: [
          _Header(theme: theme, isIncognito: widget.isIncognito, settings: settings),
          const SizedBox(height: 22),
          _SearchPill(
            controller: _searchController,
            focusNode: _searchFocus,
            theme: theme,
            isIncognito: widget.isIncognito,
            onSubmit: _submit,
          ),
          if (widget.isIncognito) ...[
            const SizedBox(height: 14),
            const _PrivateNotice(),
          ],
          const SizedBox(height: 26),
          if (personal && topSites.sites.isNotEmpty) ...[
            _SectionHeader(title: 'Favourites', count: topSites.sites.length),
            const SizedBox(height: 14),
            _FavouritesGrid(
              sites: topSites.sites,
              isWide: isWide,
              onPick: widget.onSubmit,
            ),
            const SizedBox(height: 26),
          ],
          _PrivacyCard(settings: settings, theme: theme),
          if (personal && bookmarks.all.isNotEmpty) ...[
            const SizedBox(height: 26),
            _SectionHeader(title: 'Bookmarks', count: bookmarks.all.length),
            const SizedBox(height: 10),
            _GroupedCard(
              children: bookmarks.all
                  .take(4)
                  .map(
                    (b) => _GroupedRow(
                      icon: LucideIcons.bookmark,
                      title: b.title.isEmpty ? b.url : b.title,
                      subtitle: _hostOf(b.url),
                      onTap: () => widget.onSubmit(b.url),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          if (personal && history.all.isNotEmpty) ...[
            const SizedBox(height: 24),
            _SectionHeader(title: 'Recent', count: history.all.length),
            const SizedBox(height: 10),
            _GroupedCard(
              children: history.all
                  .take(5)
                  .map(
                    (h) => _GroupedRow(
                      icon: LucideIcons.clock,
                      title: h.title.isEmpty ? h.url : h.title,
                      subtitle: _hostOf(h.url),
                      onTap: () => widget.onSubmit(h.url),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Gecko-powered · private by default',
              style: GlassTextStyles.labelSmall.copyWith(
                color: GlassColors.textMuted,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final ZenithThemeColors theme;
  final bool isIncognito;
  final SettingsController settings;
  const _Header({
    required this.theme,
    required this.isIncognito,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isIncognito ? theme.tertiary : theme.secondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: isIncognito
                  ? [theme.tertiary, theme.primary]
                  : [theme.primary, theme.secondary],
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            isIncognito ? LucideIcons.eyeOff : LucideIcons.globe,
            size: 21,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isIncognito ? 'PRIVATE' : 'COLIBRY',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: accent,
                  letterSpacing: 2.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                isIncognito ? 'Private browsing' : 'Browser',
                style: GlassTextStyles.titleLarge.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
        ),
        _EngineBadge(gecko: settings.geckoEnabled, accent: accent),
      ],
    );
  }
}

class _EngineBadge extends StatelessWidget {
  final bool gecko;
  final Color accent;
  const _EngineBadge({required this.gecko, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.30), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.zap, size: 11, color: accent),
          const SizedBox(width: 5),
          Text(
            gecko ? 'GECKO' : 'GRANITE',
            style: GlassTextStyles.labelSmall.copyWith(
              color: accent,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPill extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ZenithThemeColors theme;
  final bool isIncognito;
  final VoidCallback onSubmit;

  const _SearchPill({
    required this.controller,
    required this.focusNode,
    required this.theme,
    required this.isIncognito,
    required this.onSubmit,
  });

  @override
  State<_SearchPill> createState() => _SearchPillState();
}

class _SearchPillState extends State<_SearchPill> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final accent = widget.isIncognito ? t.tertiary : t.secondary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: 54,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(
          color: _focused
              ? accent.withValues(alpha: 0.70)
              : GlassColors.glassBorder,
          width: _focused ? 1.3 : 0.6,
        ),
        boxShadow: [
          if (_focused)
            BoxShadow(
              color: accent.withValues(alpha: 0.20),
              blurRadius: 22,
              spreadRadius: 1,
              offset: const Offset(0, 5),
            ),
        ],
      ),
      padding: const EdgeInsets.only(left: 18, right: 6),
      child: Row(
        children: [
          Icon(
            LucideIcons.search,
            size: 18,
            color: _focused ? accent : GlassColors.textMuted,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              enableSuggestions: !widget.isIncognito,
              style: GlassTextStyles.bodyLarge.copyWith(
                color: GlassColors.textPrimary,
                fontSize: 15,
              ),
              cursorColor: accent,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search or enter website',
                hintStyle: GlassTextStyles.bodyLarge.copyWith(
                  color: GlassColors.textMuted,
                  fontSize: 15,
                ),
              ),
              onSubmitted: (_) => widget.onSubmit(),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (widget.controller.text.isNotEmpty)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.x, size: 15),
              color: GlassColors.textMuted,
              onPressed: () {
                widget.controller.clear();
                widget.focusNode.requestFocus();
                setState(() {});
              },
            )
          else
            Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                widget.isIncognito ? LucideIcons.eyeOff : LucideIcons.lock,
                size: 15,
                color: GlassColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _PrivateNotice extends StatelessWidget {
  const _PrivateNotice();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.tertiary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.tertiary.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.eyeOff, size: 18, color: theme.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This private tab stays out of history. Websites and your network provider may still see your activity.',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyCard extends StatelessWidget {
  final SettingsController settings;
  final ZenithThemeColors theme;
  const _PrivacyCard({required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    final protectedCount = [
      settings.blockTrackers,
      settings.httpsOnly,
      settings.blockCookies3p,
      settings.sendDoNotTrack,
    ].where((enabled) => enabled).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.primary.withValues(alpha: 0.16),
            theme.secondary.withValues(alpha: 0.07),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.secondary.withValues(alpha: 0.22),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.secondary.withValues(alpha: 0.16),
              border: Border.all(
                color: theme.secondary.withValues(alpha: 0.35),
              ),
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enhanced Tracking Protection',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$protectedCount of 4 protections on · Gecko engine',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            LucideIcons.check,
            size: 17,
            color: protectedCount == 4 ? theme.secondary : GlassColors.textMuted,
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Row(
      children: [
        Text(
          title.toUpperCase(),
          style: GlassTextStyles.labelSmall.copyWith(
            color: theme.primary,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        Text(
          '$count',
          style: GlassTextStyles.labelSmall.copyWith(
            color: GlassColors.textMuted,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _FavouritesGrid extends StatelessWidget {
  final List<String> sites;
  final bool isWide;
  final ValueChanged<String> onPick;
  const _FavouritesGrid({
    required this.sites,
    required this.isWide,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final palette = [theme.secondary, theme.primary, theme.tertiary];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sites.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 6 : 4,
        mainAxisSpacing: 14,
        crossAxisSpacing: 10,
        childAspectRatio: 0.86,
      ),
      itemBuilder: (_, i) {
        final url = sites[i];
        final host = _hostOf(url);
        final color = palette[i % palette.length];
        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onPick(url),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.28),
                      color.withValues(alpha: 0.10),
                    ],
                  ),
                  border: Border.all(
                    color: color.withValues(alpha: 0.30),
                    width: 0.7,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  host.isNotEmpty ? host[0].toUpperCase() : '?',
                  style: GlassTextStyles.titleMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupedCard extends StatelessWidget {
  final List<Widget> children;
  const _GroupedCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: GlassColors.glassBorder, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 46),
                child: Container(
                  height: 0.5,
                  color: GlassColors.glassBorder,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _GroupedRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _GroupedRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 16, color: theme.secondary),
            const SizedBox(width: 14),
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
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.chevronRight,
              size: 14,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
String _hostOf(String url) {
  try {
    final uri = Uri.parse(url);
    if (uri.host.isNotEmpty) return uri.host;
  } catch (_) {}
  return url;
}